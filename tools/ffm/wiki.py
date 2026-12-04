import re
from pathlib import Path

from .http import get_json

API = "https://{lang}.wikipedia.org/w/api.php"


def _query_pages(lang: str, titles: list[str], cache_dir: Path, tag: str) -> dict[str, dict]:
    params = {
        "action": "query",
        "prop": "revisions|langlinks",
        "rvprop": "content",
        "rvslots": "main",
        "lllang": "tr" if lang == "en" else "en",
        "redirects": 1,
        "format": "json",
        "formatversion": 2,
        "titles": "|".join(titles),
    }
    data = get_json(API.format(lang=lang), params, cache_dir / f"{lang}_{tag}.json")
    query = data["query"]
    aliases = {t: t for t in titles}
    for key in ("normalized", "redirects"):
        for item in query.get(key, []):
            for original, value in list(aliases.items()):
                if value == item["from"]:
                    aliases[original] = item["to"]
    by_title = {}
    for page in query["pages"]:
        if "revisions" not in page:
            continue
        by_title[page["title"]] = {
            "title": page["title"],
            "wikitext": page["revisions"][0]["slots"]["main"]["content"],
            "langlinks": {l["lang"]: l["title"] for l in page.get("langlinks", [])},
        }
    return {original: by_title[resolved] for original, resolved in aliases.items() if resolved in by_title}


def fetch_page(lang: str, title: str, cache_dir: Path, tag: str) -> dict | None:
    return _query_pages(lang, [title], cache_dir, tag).get(title)


def fetch_pages(lang: str, titles: list[str], cache_dir: Path, tag: str) -> dict[str, dict]:
    result = {}
    for start in range(0, len(titles), 40):
        chunk = titles[start:start + 40]
        result.update(_query_pages(lang, chunk, cache_dir, f"{tag}_{start}"))
    return result


_LINK = re.compile(r"\[\[([^\]|]+)(?:\|([^\]]+))?\]\]")


def link_target(cell: str) -> tuple[str, str] | None:
    match = _LINK.search(cell)
    if not match:
        return None
    target = match.group(1).strip()
    label = re.sub(r"\{\{nowrap\|(.*?)\}\}", r"\1", (match.group(2) or target)).strip()
    return target, label


def league_teams(wikitext: str) -> list[dict]:
    start = wikitext.find("! Team")
    end = wikitext.find("|}", start)
    table = wikitext[start:end]
    teams = []
    for row in table.split("|-")[1:]:
        cells = [c.strip() for c in re.split(r"\n\s*\|", "\n" + row.strip()) if c.strip()]
        if len(cells) < 5:
            continue
        team = link_target(cells[0])
        if not team:
            continue
        stadium_cell = cells[3]
        stadium = link_target(stadium_cell)
        capacity = re.search(r"(\d[\d,.]*)", re.sub(r"align=\"?\w+\"?\s*\|", "", cells[4]))
        teams.append({
            "title": team[0],
            "name": team[1],
            "city": (link_target(cells[1]) or (cells[1], cells[1]))[1],
            "stadium": stadium[1] if stadium else stadium_cell,
            "capacity": int(re.sub(r"[,.]", "", capacity.group(1))) if capacity else None,
        })
    return teams


_TEMPLATE = re.compile(r"\{\{\s*(?:fs player|football squad player|fs oyuncu|futbol kadro oyuncusu)\s*\|(.*?)\}\}(?!\})", re.I | re.S)


def _template_args(body: str) -> dict[str, str]:
    depth, parts, current = 0, [], ""
    for ch in body:
        if ch in "[{":
            depth += 1
        elif ch in "]}":
            depth -= 1
        if ch == "|" and depth == 0:
            parts.append(current)
            current = ""
        else:
            current += ch
    parts.append(current)
    args = {}
    for part in parts:
        if "=" in part:
            key, value = part.split("=", 1)
            args[key.strip().lower()] = value.strip()
    return args


def _clean_name(raw: str) -> str:
    raw = re.sub(r"<ref.*?(</ref>|/>)", "", raw, flags=re.S)
    raw = re.sub(r"\{\{(?:sortname)\|([^|}]+)\|([^|}]+)[^}]*\}\}", r"\1 \2", raw, flags=re.I)
    link = link_target(raw)
    name = link[1] if link else raw
    name = re.sub(r"\(.*?\)|'''|''|\{\{.*?\}\}", "", name)
    return re.sub(r"\s+", " ", name).strip()


def squad(wikitext: str) -> list[dict]:
    heading = re.search(r"^==+\s*(current squad|first[- ]team squad|squad|players|kadro|güncel kadro|a takım kadrosu)\s*==+\s*$", wikitext, re.I | re.M)
    if not heading:
        return []
    rest = wikitext[heading.end():]
    stop = re.search(r"^==+[^=\n]*(loan|kiral|reserve|youth|u-?19|u-?21|staff|teknik|former|eski)[^=\n]*==+\s*$|^==[^=]", rest, re.I | re.M)
    section = rest[:stop.start()] if stop else rest
    players = []
    for match in _TEMPLATE.finditer(section):
        args = _template_args(match.group(1))
        name = _clean_name(args.get("name") or args.get("isim") or args.get("ad") or "")
        if not name:
            continue
        players.append({
            "name": name,
            "number": args.get("no") or args.get("numara"),
            "position": (args.get("pos") or args.get("poz") or args.get("mevki") or "").upper(),
            "nat": (args.get("nat") or args.get("uyruk") or args.get("ülke") or "").upper(),
        })
    return players
