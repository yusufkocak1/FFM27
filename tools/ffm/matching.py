from difflib import SequenceMatcher

import pandas as pd

from .text import normalize, tokens


def _name_score(a: str, b: str) -> float:
    ta, tb = tokens(a), tokens(b)
    if not ta or not tb:
        return 0.0
    overlap = len(ta & tb) / min(len(ta), len(tb))
    return max(overlap, SequenceMatcher(None, normalize(a), normalize(b)).ratio())


def by_birth_date(people: pd.DataFrame, reference: pd.DataFrame, threshold: float = 0.6) -> dict[int, int]:
    index = {}
    for ref_index, row in reference.iterrows():
        index.setdefault(row["birth_date"], []).append(ref_index)
    matches = {}
    for idx, row in people.iterrows():
        best, best_score = None, threshold
        for ref_index in index.get(row["birth_date"], []):
            ref = reference.loc[ref_index]
            score = max(_name_score(row["name"], ref["name"]), _name_score(row["full_name"], ref["name"]))
            if score > best_score:
                best, best_score = ref_index, score
        if best is not None:
            matches[idx] = best
    return matches


def by_unique_name(names: dict[str, str], reference: pd.DataFrame, columns: list[str]) -> dict[str, int]:
    lookup: dict[str, set[int]] = {}
    for column in columns:
        for ref_index, value in reference[column].dropna().items():
            lookup.setdefault(normalize(value), set()).add(ref_index)
    result = {}
    for key, name in names.items():
        candidates = lookup.get(normalize(name), set())
        if len(candidates) == 1:
            result[key] = next(iter(candidates))
    return result
