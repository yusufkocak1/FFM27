import argparse
import json
import math
from collections import Counter
from datetime import date, datetime, timezone
from difflib import SequenceMatcher

import numpy as np
import pandas as pd

from ffm import attributes, config, matching, sources, wiki
from ffm.text import normalize, slug


def season_year() -> int:
    return int(config.SEASON_START[:4])


def age_on_start(birth_date: str) -> float:
    born = date.fromisoformat(birth_date)
    return (date.fromisoformat(config.SEASON_START) - born).days / 365.25


class World:
    def __init__(self, ea_source: str):
        self.ea_source = ea_source
        self.rng = np.random.default_rng(config.RANDOM_SEED)
        self.fifa_codes = sources.load_json("fifa_codes.json")
        self.nationality_aliases = sources.load_json("nationality_aliases.json")
        self.leagues: list[dict] = []
        self.clubs: list[dict] = []
        self.players: list[dict] = []
        self.club_ids: set[str] = set()
        self.report: dict = {}

    def nationality(self, value) -> str | None:
        if value is None or (isinstance(value, float) and math.isnan(value)):
            return None
        value = str(value).strip()
        return self.nationality_aliases.get(value, value)

    def new_club_id(self, name: str) -> str:
        base = slug(name) or "club"
        candidate, n = base, 2
        while candidate in self.club_ids:
            candidate, n = f"{base}-{n}", n + 1
        self.club_ids.add(candidate)
        return candidate

    def load(self):
        print(f"Loading EA ({self.ea_source}), FC26 reference and Transfermarkt...")
        self.ea = sources.load_ea(self.ea_source)
        self.fc26 = sources.load_ea("fc26") if self.ea_source != "fc26" else self.ea
        tm = sources.load_transfermarkt()
        self.tm_players, self.tm_clubs = tm["players"], tm["clubs"].set_index("club_id")
        for frame in (self.ea, self.fc26):
            converted = attributes.convert(frame, frame["positions"].str[0] == "GK")
            for column in converted.columns:
                frame[column] = converted[column].values
        cache = config.CACHE_DIR / "wiki"
        league_pages = wiki.fetch_pages("en", list(config.LEAGUE_WIKI_PAGES.values()), cache, "league_seasons")
        self.wiki_tr1 = wiki.league_teams(league_pages[config.LEAGUE_WIKI_PAGES["tr1"]]["wikitext"])
        self.wiki_tr2 = wiki.league_teams(league_pages[config.TFF1_WIKI_PAGE]["wikitext"])
        pages = wiki.fetch_pages("en", [t["title"] for t in self.wiki_tr2], cache, "tr2_clubs")
        for team in self.wiki_tr2:
            page = pages.get(team["title"])
            team["squad"] = wiki.squad(page["wikitext"]) if page else []
            team["manager"] = wiki.infobox_manager(page["wikitext"]) if page else None
        self.wiki_managers = {}
        for league_id, title in config.LEAGUE_WIKI_PAGES.items():
            rows = wiki.personnel(league_pages[title]["wikitext"])
            if not rows and league_id != "tr2":
                club_titles = wiki.table_links(league_pages[title]["wikitext"], "Stadiums")
                club_pages = wiki.fetch_pages("en", club_titles, cache, f"{league_id}_clubs")
                rows = [{"team": t, "title": t, "manager": wiki.infobox_manager(club_pages[t]["wikitext"])} for t in club_titles if t in club_pages]
            self.wiki_managers[league_id] = [r for r in rows if r["manager"]]
        pool_pages = wiki.fetch_pages("en", list(config.OTHER_CLUBS_WIKI.values()), cache, "other_clubs_v2")
        rows = [
            {"team": ea_name, "title": title, "manager": wiki.infobox_manager(pool_pages[title]["wikitext"])}
            for ea_name, title in config.OTHER_CLUBS_WIKI.items() if title in pool_pages
        ]
        self.wiki_managers["other"] = [r for r in rows if r["manager"]]
        sim_titles = [l["wikiPage"] for l in config.SIMULATED_LEAGUES if l.get("wikiPage")]
        sim_pages = wiki.fetch_pages("en", sim_titles, cache, "simulated_league_seasons")
        missing = [t for t in sim_titles if t not in sim_pages]
        if missing:
            self.report["missingWikiLeaguePages"] = missing
        for league in config.SIMULATED_LEAGUES:
            page = sim_pages.get(league.get("wikiPage"))
            if not page:
                continue
            rows = wiki.personnel(page["wikitext"])
            if len([r for r in rows if r["manager"]]) < 0.8 * self.ea.loc[self.ea["league"] == league["eaLeague"], "club"].nunique():
                club_titles = wiki.table_links(page["wikitext"], "(?:Stadiums|Teams|Clubs|Stadia|Venues)")
                club_pages = wiki.fetch_pages("en", club_titles, cache, f"{league['id']}_clubs")
                rows += [{"team": t, "title": t, "manager": wiki.infobox_manager(club_pages[t]["wikitext"])} for t in club_titles if t in club_pages]
            self.wiki_managers[league["id"]] = [r for r in rows if r["manager"]]

    def match_transfermarkt(self):
        recent = self.tm_players[self.tm_players["last_season"] >= season_year() - 2]
        self.ea_tm = matching.by_birth_date(self.ea, recent)
        self.report["eaTransfermarktMatches"] = f"{len(self.ea_tm)}/{len(self.ea)}"

    def pool_clubs(self) -> dict[str, tuple[str, str]]:
        clubs = {}
        for ea_league, country in config.POOL_LEAGUES.items():
            frame = self.ea[self.ea["league"] == ea_league]
            for club, members in frame.groupby("club"):
                clubs[club] = (country or self.nationality(members["nationality"].mode().iloc[0]), ea_league)
        return clubs

    def club_meta_from_tm(self, player_indices: list[int]) -> dict:
        votes = Counter(self.tm_players.loc[self.ea_tm[i], "current_club_id"] for i in player_indices if i in self.ea_tm)
        for club_id, count in votes.most_common(1):
            if count >= 3 and club_id in self.tm_clubs.index:
                club = self.tm_clubs.loc[club_id]
                return {"stadium": club["stadium_name"], "capacity": int(club["stadium_seats"]) if pd.notna(club["stadium_seats"]) else None}
        return {}

    def wiki_team_for(self, name: str) -> dict | None:
        best, score = None, 0.0
        for team in self.wiki_tr1:
            for candidate in (team["name"], team["title"]):
                a, b = normalize(name), normalize(candidate)
                s = SequenceMatcher(None, a, b).ratio()
                if a.split()[0] == b.split()[0]:
                    s += 0.3
                if s > score:
                    best, score = team, s
        return best if score >= 0.75 else None

    def add_ea_league(self, league: dict, ea_clubs: dict[str, tuple[str, str]] | None = None):
        if ea_clubs is None:
            frame = self.ea[self.ea["league"] == league["eaLeague"]]
            clubs = {club: (league["country"], league["eaLeague"]) for club in frame["club"].unique()}
        else:
            clubs = ea_clubs
        club_ids = []
        for club_name, (country, ea_league) in clubs.items():
            members = self.ea[(self.ea["club"] == club_name) & (self.ea["league"] == ea_league)].index.tolist()
            if not members:
                print(f"  WARNING: no EA players for club {club_name!r}")
                continue
            display_name, meta = config.CLUB_DISPLAY_NAMES.get(club_name, club_name), self.club_meta_from_tm(members)
            if league["id"] == "tr1":
                team = self.wiki_team_for(club_name)
                if team:
                    display_name = team["name"]
                    meta = {"stadium": team["stadium"], "capacity": team["capacity"], "city": team["city"]}
            club_id = self.new_club_id(display_name)
            self.clubs.append({"id": club_id, "name": display_name, "eaName": club_name, "leagueId": league["id"], "country": country, **meta})
            club_ids.append(club_id)
            for index in members:
                self.players.append(self.ea_player(index, club_id, league))
        self.leagues.append(self.league_entry(league, club_ids))

    def league_entry(self, league: dict, club_ids: list[str]) -> dict:
        entry = {k: league[k] for k in ("id", "name", "country", "tier", "playable")}
        if league.get("pool"):
            entry["pool"] = True
        entry["clubIds"] = club_ids
        return entry

    def ea_player(self, index: int, club_id: str, league: dict) -> dict:
        row = self.ea.loc[index]
        goalkeeper = row["positions"][0] == "GK"
        player = {
            "id": f"ea{row['ea_id']}",
            "name": row["name"],
            "birthDate": row["birth_date"],
            "nationality": self.nationality(row["nationality"]),
            "clubId": club_id,
            "positions": row["positions"],
            "foot": str(row["foot"]).lower()[:1] if pd.notna(row["foot"]) else None,
            "attributes": attributes.attribute_dict(row, goalkeeper),
            "_league": league,
            "_overall": int(row["overall"]),
        }
        if row["flank"] is not None and not pd.isna(row["flank"]):
            player["flank"] = row["flank"]
        tm_index = self.ea_tm.get(index)
        if tm_index is not None:
            tm = self.tm_players.loc[tm_index]
            if pd.notna(tm["market_value_in_eur"]):
                player["value"] = int(tm["market_value_in_eur"])
            if pd.notna(tm["contract_until"]):
                player["contractUntil"] = tm["contract_until"]
        return player

    def add_tff1(self, league: dict):
        super_lig = [p for p in self.players if p["_league"]["id"] == "tr1"]
        club_levels = []
        for club in [c for c in self.clubs if c["leagueId"] == "tr1"]:
            ratings = sorted((attributes.best_rating(p["attributes"], p["positions"]) for p in super_lig if p["clubId"] == club["id"]), reverse=True)
            club_levels.append(float(np.mean(ratings[:16])))
        base_level = float(np.mean(sorted(club_levels)[:3])) - config.TFF1_LEVEL_BELOW_SUPER_LIG
        self.report["tff1BaseLevel"] = round(base_level, 2)
        generator = attributes.Generator(super_lig)

        names = {f"{t['title']}|{i}": p["name"] for t in self.wiki_tr2 for i, p in enumerate(t["squad"])}
        fc26_match = matching.by_unique_name(names, self.fc26, ["full_name", "name"])
        recent_tm = self.tm_players[self.tm_players["last_season"] >= season_year() - 3]
        tm_match = matching.by_unique_name(names, recent_tm, ["name"])
        stats = Counter()

        club_ids = []
        for team in self.wiki_tr2:
            club_id = self.new_club_id(team["name"])
            club_ids.append(club_id)
            self.clubs.append({"id": club_id, "name": team["name"], "leagueId": league["id"], "country": league["country"],
                               "stadium": team["stadium"], "capacity": team["capacity"], "city": team["city"]})
            club_level = base_level + self.rng.normal(0, 0.4)
            if not team["squad"]:
                print(f"  WARNING: empty squad for {team['name']}")
            for i, entry in enumerate(team["squad"]):
                key = f"{team['title']}|{i}"
                player = {"id": f"w-{club_id}-{slug(entry['name'])}", "name": entry["name"], "clubId": club_id, "_league": league}
                tm = self.tm_players.loc[tm_match[key]] if key in tm_match else None
                fc = self.fc26.loc[fc26_match[key]] if key in fc26_match else None
                if fc is not None and tm is not None and fc["birth_date"] != tm["birth_date"]:
                    fc = None
                nationality = self.fifa_codes.get(entry["nat"])
                if tm is not None and pd.notna(tm["country_of_citizenship"]):
                    nationality = nationality or self.nationality(tm["country_of_citizenship"])
                player["nationality"] = nationality or (self.nationality(fc["nationality"]) if fc is not None else None)

                if fc is not None:
                    positions = fc["positions"]
                elif tm is not None and tm["sub_position"] in config.TM_SUB_POSITION_MAP:
                    positions = [config.TM_SUB_POSITION_MAP[tm["sub_position"]]]
                else:
                    split = config.WIKI_POSITION_SPLIT.get(entry["position"], config.WIKI_POSITION_SPLIT["MF"])
                    positions = [str(self.rng.choice(list(split), p=list(split.values())))]
                player["positions"] = positions
                flank = None
                if fc is not None and isinstance(fc["flank"], str):
                    flank = fc["flank"]
                elif tm is not None:
                    flank = config.TM_FLANK_MAP.get(tm["sub_position"])
                if flank:
                    player["flank"] = flank

                if fc is not None:
                    player["birthDate"] = fc["birth_date"]
                elif tm is not None and tm["birth_date"] != "nan":
                    player["birthDate"] = tm["birth_date"]
                else:
                    age = float(np.clip(self.rng.normal(25.5, 4.2), 18, 36))
                    born = date.fromisoformat(config.SEASON_START).toordinal() - int(age * 365.25)
                    player["birthDate"] = date.fromordinal(born).isoformat()

                if fc is not None:
                    player["attributes"] = attributes.attribute_dict(fc, positions[0] == "GK")
                    if fc["club"] != team["name"]:
                        player["attributes"] = {k: max(1, v - (1 if age_on_start(player["birthDate"]) > 31 else 0)) for k, v in player["attributes"].items()}
                    player["foot"] = str(fc["foot"]).lower()[:1]
                    stats["fc26"] += 1
                else:
                    age = age_on_start(player["birthDate"])
                    age_effect = -1.2 if age < 20 else -0.5 if age < 22 else -0.6 if age > 33 else 0.0
                    level = club_level + age_effect + self.rng.normal(0, config.GENERATED_PLAYER_SPREAD)
                    player["attributes"] = generator.generate(positions[0], level, self.rng)
                    player["foot"] = "l" if self.rng.random() < 0.22 else "r"
                    stats["generated"] += 1
                if tm is not None:
                    stats["transfermarkt"] += 1
                    if pd.notna(tm["market_value_in_eur"]) and tm["last_season"] >= season_year() - 1:
                        player["value"] = int(tm["market_value_in_eur"])
                    if pd.notna(tm["contract_until"]):
                        player["contractUntil"] = tm["contract_until"]
                self.players.append(player)
        self.report["tff1Players"] = dict(stats, total=sum(len(t["squad"]) for t in self.wiki_tr2))
        self.leagues.append(self.league_entry(league, club_ids))

    def fill_squads(self, minimum: int = 22, minimum_goalkeepers: int = 2):
        generator = attributes.Generator([p for p in self.players if "_overall" in p])
        added = Counter()
        for club in self.clubs:
            squad = [p for p in self.players if p["clubId"] == club["id"]]
            league = next(l for l in config.all_leagues() if l["id"] == club["leagueId"])
            ratings = sorted((attributes.best_rating(p["attributes"], p["positions"]) for p in squad), reverse=True)
            level = float(np.mean(ratings[11:])) - 0.8 if len(ratings) > 11 else float(np.mean(ratings)) - 1.5
            goalkeepers = sum(1 for p in squad if p["positions"][0] == "GK")
            needed = max(0, minimum - len(squad))
            positions = ["GK"] * max(0, minimum_goalkeepers - goalkeepers)
            cycle = ["CB", "CM", "FB", "ST", "W", "DM", "AM"]
            while len(positions) < max(needed, len(positions)):
                positions.append(cycle[len(positions) % len(cycle)])
            for n, position in enumerate(positions):
                age = float(self.rng.uniform(17, 20))
                born = date.fromisoformat(config.SEASON_START).toordinal() - int(age * 365.25)
                self.players.append({
                    "id": f"y-{club['id']}-{n + 1}",
                    "name": f"{club['name']} Genç {n + 1}",
                    "birthDate": date.fromordinal(born).isoformat(),
                    "nationality": club["country"],
                    "clubId": club["id"],
                    "positions": [position],
                    "foot": "l" if self.rng.random() < 0.22 else "r",
                    "attributes": generator.generate(position, level + self.rng.normal(0, 0.6), self.rng),
                    "youth": True,
                    "_league": league,
                })
                added[club["id"]] += 1
        self.report["youthPlayersAdded"] = dict(added)

    def assign_flanks(self):
        assigned = 0
        for player in self.players:
            if player.get("flank") or not config.FLANK_POSITIONS.intersection(player["positions"]):
                continue
            player["flank"] = sources.fallback_flank(player["id"], player.get("foot"))
            assigned += 1
        self.report["flanksGenerated"] = assigned

    def fit_value_model(self):
        rows = [(p, attributes.best_rating(p["attributes"], p["positions"])) for p in self.players]
        league_ids = [l["id"] for l in config.all_leagues()]
        def features(player, rating):
            age = age_on_start(player["birthDate"])
            league_id = player["_league"]["id"]
            league_id = "tr1" if league_id == "tr2" else league_id
            return [1.0, rating, rating ** 2, age, age ** 2] + [1.0 if league_id == l else 0.0 for l in league_ids[1:]]
        training = [(features(p, r), math.log10(p["value"])) for p, r in rows if p.get("value", 0) > 0 and "_overall" in p]
        x = np.array([f for f, _ in training])
        y = np.array([v for _, v in training])
        coefficients, *_ = np.linalg.lstsq(x, y, rcond=None)
        residual = float(np.std(y - x @ coefficients))
        self.report["valueModel"] = {"samples": len(training), "residualLog10": round(residual, 3)}
        filled = 0
        for player, rating in rows:
            if not player.get("value"):
                estimate = 10 ** float(np.array(features(player, rating)) @ coefficients)
                if player["_league"]["id"] == "tr2":
                    estimate *= 0.6
                player["value"] = int(estimate)
                filled += 1
            player["value"] = round_money(max(player["value"], 25_000))
        self.report["estimatedValues"] = filled

    def assign_managers(self):
        assigned = {}
        for league in self.leagues:
            clubs = [c for c in self.clubs if c["id"] in set(league["clubIds"])]
            if league["id"] == "tr2":
                for club in clubs:
                    team = next(t for t in self.wiki_tr2 if t["name"] == club["name"])
                    assigned[club["id"]] = team.get("manager")
            else:
                assigned.update(match_managers(clubs, self.wiki_managers.get(league["id"], [])))
        overrides = sources.load_json("overrides.json").get("managers", {})
        names = Counter()
        for club in self.clubs:
            manager = overrides.get(club["id"]) or assigned.get(club["id"])
            if manager and normalize(manager["name"]) in {"tbc", "tba", "vacant", "tbd"}:
                manager = None
            if manager:
                nationality = manager.get("nationality") or (self.fifa_codes.get(manager["nat"]) if manager.get("nat") else None)
                club["manager"] = {k: v for k, v in {"name": manager["name"], "nationality": nationality}.items() if v}
                names[manager["name"]] += 1
        self.report["clubsWithoutManager"] = [c["id"] for c in self.clubs if "manager" not in c]
        self.report["managersAtSeveralClubs"] = {n: [c["id"] for c in self.clubs if c.get("manager", {}).get("name") == n] for n, k in names.items() if k > 1}

    def assign_facilities_and_staff(self):
        for club in self.clubs:
            strength = (club["reputation"] - 1) / 19
            club["facilities"] = {
                key: int(np.clip(round(1 + (config.FACILITY_MAX_LEVEL - 1) * strength + self.rng.normal(0, 0.45)), 1, config.FACILITY_MAX_LEVEL))
                for key in config.FACILITIES
            }
            club["staff"] = {role: int(round(low + (high - low) * strength)) for role, (low, high) in config.STAFF_ROLES.items()}

    def finalize_contracts_and_wages(self):
        minimum = f"{season_year() + 1}-05-31"
        for player in self.players:
            contract = player.get("contractUntil")
            if not contract or contract < minimum:
                player["contractUntil"] = f"{season_year() + int(self.rng.integers(1, 5))}-06-30"
            rating = attributes.best_rating(player["attributes"], player["positions"])
            floor = player["_league"]["wageFloor"] * float(np.clip(rating / 12, 0.5, 1.6))
            player["wage"] = round_money(max(floor, player["value"] * 0.0025), step=100)

    def club_reputation(self):
        totals = Counter()
        for player in self.players:
            totals[player["clubId"]] += player["value"]
        logs = {k: math.log10(v) for k, v in totals.items()}
        low, high = min(logs.values()), max(logs.values())
        for club in self.clubs:
            club.setdefault("reputation", 0)
            club["reputation"] = int(round(1 + 19 * (logs.get(club["id"], low) - low) / (high - low)))
            club["squadValue"] = int(totals[club["id"]])

    def apply_overrides(self):
        overrides = sources.load_json("overrides.json")
        players = {p["id"]: p for p in self.players}
        clubs = {c["id"]: c for c in self.clubs}
        for player_id, changes in overrides.get("players", {}).items():
            if player_id in players:
                for key, value in changes.items():
                    if key == "attributes":
                        players[player_id]["attributes"].update(value)
                    else:
                        players[player_id][key] = value
            else:
                print(f"  WARNING: override for unknown player {player_id}")
        for club_id, changes in overrides.get("clubs", {}).items():
            if club_id in clubs:
                for key, value in changes.items():
                    if isinstance(value, dict) and isinstance(clubs[club_id].get(key), dict):
                        clubs[club_id][key].update(value)
                    else:
                        clubs[club_id][key] = value
            else:
                print(f"  WARNING: override for unknown club {club_id}")
        removed = set(overrides.get("removePlayers", []))
        self.players = [p for p in self.players if p["id"] not in removed]
        for player in overrides.get("addPlayers", []):
            self.players.append({**player, "_league": next(l for l in config.all_leagues() if l["id"] == clubs[player["clubId"]]["leagueId"])})

    def validate(self):
        ids = Counter(p["id"] for p in self.players)
        duplicates = [k for k, v in ids.items() if v > 1]
        for duplicate in duplicates:
            for n, player in enumerate(p for p in self.players if p["id"] == duplicate):
                if n:
                    player["id"] = f"{duplicate}-{n + 1}"
        self.report["duplicateIdsRenamed"] = len(duplicates)
        club_ids = {c["id"] for c in self.clubs}
        assert all(p["clubId"] in club_ids for p in self.players)
        for player in self.players:
            keys = config.GOALKEEPER_ATTRIBUTES if player["positions"][0] == "GK" else config.OUTFIELD_ATTRIBUTES
            assert set(player["attributes"]) == set(keys), player["id"]
            assert all(1 <= v <= 20 for v in player["attributes"].values()), player["id"]
        squads = Counter(p["clubId"] for p in self.players)
        goalkeepers = Counter(p["clubId"] for p in self.players if p["positions"][0] == "GK")
        thin = {c: n for c, n in squads.items() if n < 18}
        no_keeper = [c["id"] for c in self.clubs if goalkeepers[c["id"]] < 2]
        self.report["thinSquads"] = thin
        self.report["clubsWithUnder2Goalkeepers"] = no_keeper
        with_overall = [(p["_overall"], attributes.best_rating(p["attributes"], p["positions"])) for p in self.players if "_overall" in p]
        self.report["ratingVsEaOverallCorrelation"] = round(float(np.corrcoef(np.array(with_overall).T)[0, 1]), 3)

    def league_summary(self):
        summary = {}
        for league in self.leagues:
            members = [p for p in self.players if p["clubId"] in set(league["clubIds"])]
            ratings = [attributes.best_rating(p["attributes"], p["positions"]) for p in members]
            summary[league["id"]] = {"clubs": len(league["clubIds"]), "players": len(members), "meanRating": round(float(np.mean(ratings)), 2)}
        self.report["leagues"] = summary

    def to_json(self) -> dict:
        keys = ["id", "name", "birthDate", "nationality", "clubId", "positions", "foot", "flank", "value", "wage", "contractUntil", "youth", "attributes"]
        return {
            "version": 1,
            "season": config.SEASON,
            "seasonStart": config.SEASON_START,
            "generatedAt": datetime.now(timezone.utc).replace(microsecond=0).isoformat(),
            "sources": {"ea": config.EA_DATASETS[self.ea_source]["ref"], "transfermarkt": config.TRANSFERMARKT_URL.format(name="*"), "wikipedia": config.TFF1_WIKI_PAGE},
            "attributeKeys": {"outfield": config.OUTFIELD_ATTRIBUTES, "goalkeeper": config.GOALKEEPER_ATTRIBUTES},
            "positionWeights": config.POSITION_WEIGHTS,
            "leagues": self.leagues,
            "facilityKeys": config.FACILITIES,
            "facilityMaxLevel": config.FACILITY_MAX_LEVEL,
            "staffRoles": {role: {"min": low, "max": high} for role, (low, high) in config.STAFF_ROLES.items()},
            "clubs": [{k: v for k, v in c.items() if v is not None and k != "eaName"} for c in self.clubs],
            "players": [{k: p[k] for k in keys if p.get(k) is not None} for p in self.players],
        }


_GENERIC_TOKENS = {"kv", "ksv", "krc", "kaa", "kvc", "rsc", "vv", "royal", "royale", "fc", "cf", "sc", "ac", "afc", "fk", "sk", "sv", "rc", "cd", "ud", "sd", "rcd", "ssc", "as", "us", "vfl", "vfb", "tsg", "bsc", "club", "de", "futbol", "football", "calcio", "kulubu", "1893", "1909", "1907", "04", "05", "09"}


def _club_key(name: str) -> str:
    return " ".join(t for t in normalize(name).split() if t not in _GENERIC_TOKENS)


def _club_similarity(names: set[str], candidates: tuple[str, str]) -> float:
    best = 0.0
    for name in names:
        for candidate in candidates:
            a, b = _club_key(name), _club_key(candidate)
            if not a or not b:
                continue
            score = SequenceMatcher(None, a, b).ratio()
            if a == b:
                score = 1.0
            elif a in b or b in a:
                score = max(score, 0.7 + 0.25 * min(len(a), len(b)) / max(len(a), len(b)))
            best = max(best, score)
    return best


def match_managers(clubs: list[dict], rows: list[dict]) -> dict[str, dict]:
    pairs = []
    for club in clubs:
        ea_name = club.get("eaName", club["name"])
        names = {club["name"], ea_name, config.CLUB_NAME_ALIASES.get(ea_name, ea_name)}
        for index, row in enumerate(rows):
            pairs.append((_club_similarity(names, (row["team"], row["title"])), club["id"], index))
    result, used = {}, set()
    for score, club_id, index in sorted(pairs, reverse=True):
        if score < 0.7:
            break
        if club_id in result or index in used:
            continue
        result[club_id] = rows[index]["manager"]
        used.add(index)
    return result


def round_money(value: float, step: int | None = None) -> int:
    if step is None:
        step = 10 ** max(0, int(math.log10(max(value, 1))) - 1)
    return int(round(value / step) * step)


def main():
    parser = argparse.ArgumentParser(description="Build assets/data/world.json")
    parser.add_argument("--ea-source", choices=list(config.EA_DATASETS), default=config.EA_SOURCE)
    parser.add_argument("--output", default=str(config.OUTPUT_FILE))
    args = parser.parse_args()

    world = World(args.ea_source)
    world.load()
    world.match_transfermarkt()
    for league in config.LEAGUES:
        print(f"Building {league['name']}...")
        if league["source"] == "ea":
            world.add_ea_league(league)
        else:
            world.add_tff1(league)
    for league in config.SIMULATED_LEAGUES:
        print(f"Building {league['name']}...")
        world.add_ea_league(league)
    world.add_ea_league(config.OTHER_CLUBS_LEAGUE, world.pool_clubs())
    world.fill_squads()
    world.assign_flanks()
    world.fit_value_model()
    world.finalize_contracts_and_wages()
    world.club_reputation()
    world.assign_managers()
    world.assign_facilities_and_staff()
    world.apply_overrides()
    world.club_reputation()
    world.validate()
    world.league_summary()

    output = config.REPO_DIR / args.output if not args.output.startswith("/") else args.output
    from pathlib import Path
    output = Path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(world.to_json(), ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(json.dumps(world.report, ensure_ascii=False, indent=2))
    print(f"Wrote {output} ({output.stat().st_size / 1e6:.1f} MB, {len(world.players)} players, {len(world.clubs)} clubs)")


if __name__ == "__main__":
    main()
