import numpy as np
import pandas as pd

from . import config

OUTFIELD_FORMULAS = {
    "finishing": {"finishing": 1},
    "longShots": {"long_shots": 0.7, "shot_power": 0.3},
    "passing": {"short_passing": 0.6, "long_passing": 0.4},
    "crossing": {"crossing": 0.8, "curve": 0.2},
    "dribbling": {"dribbling": 0.6, "agility": 0.2, "balance": 0.2},
    "firstTouch": {"ball_control": 1},
    "heading": {"heading": 0.6, "jumping": 0.4},
    "tackling": {"standing_tackle": 0.6, "sliding_tackle": 0.4},
    "marking": {"awareness": 1},
    "positioning": {"positioning": 0.4, "interceptions": 0.3, "reactions": 0.3},
    "vision": {"vision": 1},
    "composure": {"composure": 1},
    "pace": {"acceleration": 0.5, "sprint_speed": 0.5},
    "physical": {"strength": 0.6, "stamina": 0.4},
}

GOALKEEPER_FORMULAS = {
    "reflexes": {"gk_reflexes": 1},
    "handling": {"gk_handling": 1},
    "oneOnOne": {"gk_diving": 0.6, "reactions": 0.4},
    "aerial": {"gk_handling": 0.4, "gk_positioning": 0.3, "jumping": 0.3},
    "positioning": {"gk_positioning": 1},
    "distribution": {"gk_kicking": 0.5, "short_passing": 0.5},
    "kicking": {"gk_kicking": 1},
    "leadership": {"composure": 0.5, "reactions": 0.5},
}


def to_scale(values):
    low, high = config.EA_SCALE_LOW, config.EA_SCALE_HIGH
    scaled = 1 + (np.asarray(values, dtype=float) - low) * 19 / (high - low)
    return np.clip(np.rint(scaled), 1, 20).astype(int)


def convert(raw: pd.DataFrame, goalkeeper: pd.Series) -> pd.DataFrame:
    result = {}
    for key, formula in OUTFIELD_FORMULAS.items():
        result["o_" + key] = to_scale(sum(raw[col] * w for col, w in formula.items()))
    for key, formula in GOALKEEPER_FORMULAS.items():
        result["g_" + key] = to_scale(sum(raw[col] * w for col, w in formula.items()))
    out = pd.DataFrame(result, index=raw.index)
    out["goalkeeper"] = goalkeeper.values
    return out


def attribute_dict(row, goalkeeper: bool) -> dict[str, int]:
    if goalkeeper:
        return {k: int(row["g_" + k]) for k in config.GOALKEEPER_ATTRIBUTES}
    return {k: int(row["o_" + k]) for k in config.OUTFIELD_ATTRIBUTES}


def position_rating(attributes: dict[str, int], position: str) -> float:
    weights = config.POSITION_WEIGHTS[position]
    if any(k not in attributes for k in weights):
        return 0.0
    return sum(attributes[k] * w for k, w in weights.items()) / sum(weights.values())


def best_rating(attributes: dict[str, int], positions: list[str]) -> float:
    return max(position_rating(attributes, p) for p in positions)


class Generator:
    def __init__(self, players: list[dict]):
        self.offsets = {}
        for position in config.POSITIONS:
            group = [p["attributes"] for p in players if p["positions"][0] == position]
            keys = config.GOALKEEPER_ATTRIBUTES if position == "GK" else config.OUTFIELD_ATTRIBUTES
            matrix = np.array([[a[k] for k in keys] for a in group], dtype=float)
            ratings = np.array([position_rating(a, position) for a in group])
            self.offsets[position] = dict(zip(keys, (matrix - ratings[:, None]).mean(axis=0)))

    def generate(self, position: str, level: float, rng: np.random.Generator) -> dict[str, int]:
        offsets = self.offsets[position]
        values = {k: level + off + rng.normal(0, config.GENERATED_ATTRIBUTE_SPREAD) for k, off in offsets.items()}
        drift = level - position_rating({k: v for k, v in values.items()}, position)
        return {k: int(np.clip(round(v + drift), 1, 20)) for k, v in values.items()}
