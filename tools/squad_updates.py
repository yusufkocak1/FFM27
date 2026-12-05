"""Moves existing players to the club Wikipedia lists them at. Writes tools/data/overrides.json ("players" -> clubId)."""
import argparse
import json
import re
from collections import defaultdict

from build_world import _club_similarity
from ffm import config, sources, wiki
from ffm.text import normalize

PAGE_FIXES = {"pt1": "2026–27 Primeira Liga", "kr1": "2026 K League 1"}
CODES = sources.load_json("fifa_codes.json")

HEADINGS = "(?:Stadiums|Teams|Clubs|Stadia|Venues|Locations|Participating clubs|Personnel)"


def club_titles(wikitext: str) -> list[str]:
    for heading in (HEADINGS, "Teams and locations", "Clubs and locations", "Stadiums and locations", "Location and stadiums", "Locations", "Stadiums", "Personnel and kits", "Personnel and sponsoring", "Teams"):
        titles = wiki.table_links(wikitext, heading)
        if len(titles) >= 8:
            return titles
    return []


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--world", default=str(config.OUTPUT_FILE))
    parser.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    world = json.load(open(args.world))
    cache = config.CACHE_DIR / "wiki"
    leagues = {l["id"]: l for l in world["leagues"]}
    clubs = {c["id"]: c for c in world["clubs"]}
    pages = {**config.LEAGUE_WIKI_PAGES, **{l["id"]: l["wikiPage"] for l in config.SIMULATED_LEAGUES if l.get("wikiPage")}}
    league_pages = wiki.fetch_pages("en", sorted(set(pages.values())), cache, "squad_league_pages")

    by_name = defaultdict(list)
    for p in world["players"]:
        by_name[normalize(p["name"])].append(p)
    token_index = defaultdict(list)
    for p in world["players"]:
        for t in set(normalize(p["name"]).split()):
            token_index[t].append(p)

    def find(name: str, club_id: str, nat: str = ""):
        key = normalize(name)
        hits = by_name.get(key, [])
        if not hits:
            toks = set(key.split())
            if len(toks) >= 2:
                hits = [p for p in token_index.get(max(toks, key=len), []) if toks <= set(normalize(p["name"]).split())]
        if len(hits) > 1:
            same = [p for p in hits if p["clubId"] == club_id]
            hits = same or hits
        if len(hits) != 1:
            return None
        country = CODES.get(nat)
        if country and hits[0]["nationality"] and country != hits[0]["nationality"]:
            return None
        return hits[0]

    moves, stats = {}, defaultdict(int)
    for league_id, title in pages.items():
        page = league_pages.get(title)
        if not page or league_id not in leagues:
            stats["noLeaguePage"] += 1
            print(f"  {league_id}: no league page")
            continue
        titles = club_titles(page["wikitext"])
        club_pages = wiki.fetch_pages("en", titles, cache, f"squad_{league_id}")
        ours = [clubs[c] for c in leagues[league_id]["clubIds"]]
        pairs = sorted(
            ((_club_similarity({c["name"], c.get("eaName", c["name"])}, (t, t)), c["id"], t) for c in ours for t in titles if t in club_pages),
            reverse=True,
        )
        mapping, used = {}, set()
        for score, cid, t in pairs:
            if score < 0.7 or cid in mapping or t in used:
                continue
            mapping[cid] = t
            used.add(t)
        print(f"  {league_id}: {len(mapping)}/{len(ours)} clubs mapped, {len(titles)} pages")
        for cid, t in mapping.items():
            squad = wiki.squad(club_pages[t]["wikitext"])
            stats["squadPlayers"] += len(squad)
            for entry in squad:
                player = find(entry["name"], cid, entry["nat"])
                if not player:
                    stats["unmatched"] += 1
                    continue
                stats["matched"] += 1
                if player["clubId"] != cid:
                    moves[player["id"]] = {"clubId": cid, "_from": player["clubId"], "_name": player["name"]}
    positions = {p["id"]: p for p in world["players"]}
    before, before_keepers = defaultdict(int), defaultdict(int)
    for p in world["players"]:
        before[p["clubId"]] += 1
        before_keepers[p["clubId"]] += p["positions"][0] == "GK"
    for _ in range(5):
        count, keepers = defaultdict(int), defaultdict(int)
        for p in world["players"]:
            club = moves.get(p["id"], {}).get("clubId", p["clubId"])
            count[club] += 1
            keepers[club] += p["positions"][0] == "GK"
        short = {c for c in clubs if (count[c] < 18 <= before[c]) or (keepers[c] < 2 <= before_keepers[c])}
        blocked = [pid for pid, m in moves.items() if m["_from"] in short]
        if not blocked:
            break
        for pid in blocked:
            del moves[pid]
        stats["cancelledForThinSquads"] += len(blocked)
    print(dict(stats), "moves:", len(moves))
    for pid, m in list(moves.items())[:400]:
        print(f"    {m['_name']}: {m['_from']} -> {m['clubId']}")
    if args.apply:
        path = config.DATA_DIR / "overrides.json"
        overrides = json.load(open(path))
        for pid, m in moves.items():
            overrides.setdefault("players", {}).setdefault(pid, {})["clubId"] = m["clubId"]
        json.dump(overrides, open(path, "w"), ensure_ascii=False, indent=2)


if __name__ == "__main__":
    main()
