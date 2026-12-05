import json
import subprocess
from pathlib import Path

import pandas as pd

from . import config
from .http import download

FC27_COLUMNS = {
    "attacking_finishing": "finishing", "power_long_shots": "long_shots", "power_shot_power": "shot_power",
    "attacking_short_passing": "short_passing", "skill_long_passing": "long_passing", "attacking_crossing": "crossing",
    "skill_curve": "curve", "skill_dribbling": "dribbling", "movement_agility": "agility", "movement_balance": "balance",
    "skill_ball_control": "ball_control", "attacking_heading_accuracy": "heading", "power_jumping": "jumping",
    "defending_standing_tackle": "standing_tackle", "defending_sliding_tackle": "sliding_tackle",
    "defending_awareness": "awareness", "defending_marking_awareness": "awareness",
    "mentality_positioning": "positioning", "mentality_interceptions": "interceptions", "movement_reactions": "reactions",
    "mentality_vision": "vision", "mentality_composure": "composure", "movement_acceleration": "acceleration",
    "movement_sprint_speed": "sprint_speed", "power_strength": "strength", "power_stamina": "stamina",
    "goalkeeping_reflexes": "gk_reflexes", "goalkeeping_handling": "gk_handling", "goalkeeping_diving": "gk_diving",
    "goalkeeping_positioning": "gk_positioning", "goalkeeping_kicking": "gk_kicking",
}


def kaggle_download(name: str) -> Path:
    spec = config.EA_DATASETS[name]
    target_dir = config.CACHE_DIR / "kaggle" / spec["ref"].replace("/", "__")
    target = target_dir / spec["file"]
    if not target.exists():
        target_dir.mkdir(parents=True, exist_ok=True)
        subprocess.run(["kaggle", "datasets", "download", spec["ref"], "-p", str(target_dir), "--unzip", "-q"], check=True)
    return target


def transfermarkt_download() -> dict[str, Path]:
    return {
        name: download(config.TRANSFERMARKT_URL.format(name=name), config.CACHE_DIR / "transfermarkt" / f"{name}.csv.gz")
        for name in config.TRANSFERMARKT_FILES
    }


def load_ea(name: str) -> pd.DataFrame:
    raw = pd.read_csv(kaggle_download(name), low_memory=False)
    if name == "fc27":
        raw = raw[raw["gender"] == "Men's Football"]
        df = pd.DataFrame({
            "ea_id": raw["player_id"].astype(int),
            "name": raw["common_name"].fillna(raw["first_name"].fillna("") + " " + raw["last_name"].fillna("")).str.strip(),
            "full_name": (raw["first_name"].fillna("") + " " + raw["last_name"].fillna("")).str.strip(),
            "birth_date": raw["birthdate"],
            "nationality": raw["nationality"],
            "club": raw["club"],
            "league": raw["league"],
            "overall": raw["overall_rating"],
            "foot": raw["preferred_foot"],
            "ea_positions": (raw["position"].fillna("") + " " + raw["alternate_positions"].fillna("")).str.split(),
        })
    else:
        df = pd.DataFrame({
            "ea_id": raw["player_id"].astype(int),
            "name": raw["short_name"],
            "full_name": raw["long_name"],
            "birth_date": raw["dob"],
            "nationality": raw["nationality_name"],
            "club": raw["club_name"],
            "league": raw["league_name"],
            "overall": raw["overall"],
            "foot": raw["preferred_foot"],
            "ea_positions": raw["player_positions"].fillna("").str.replace(",", " ").str.split(),
        })
    for source, target in FC27_COLUMNS.items():
        if source in raw.columns:
            df[target] = raw[source].values
    df["positions"] = df["ea_positions"].apply(_map_positions)
    df["flank"] = df["ea_positions"].apply(_map_flank)
    return df.reset_index(drop=True)


def _map_flank(ea_positions: list[str]) -> str | None:
    sides = {config.EA_FLANK_MAP[p.strip()] for p in ea_positions if p.strip() in config.EA_FLANK_MAP}
    if not sides:
        return None
    return "B" if len(sides) == 2 else sides.pop()


def fallback_flank(player_id: str, foot: str | None) -> str:
    bucket = sum(player_id.encode()) % 100
    if bucket < 35:
        return "B"
    return "L" if foot == "l" else "R"


def _map_positions(ea_positions: list[str]) -> list[str]:
    result = []
    for position in ea_positions:
        mapped = config.EA_POSITION_MAP.get(position.strip())
        if mapped and mapped not in result:
            result.append(mapped)
    return result or ["CM"]


def load_transfermarkt() -> dict[str, pd.DataFrame]:
    paths = transfermarkt_download()
    frames = {name: pd.read_csv(path, low_memory=False) for name, path in paths.items()}
    players = frames["players"]
    players["birth_date"] = players["date_of_birth"].astype(str).str[:10]
    players["contract_until"] = players["contract_expiration_date"].astype(str).str[:10].where(players["contract_expiration_date"].notna())
    return frames


def load_json(name: str):
    return json.loads((config.DATA_DIR / name).read_text(encoding="utf-8"))
