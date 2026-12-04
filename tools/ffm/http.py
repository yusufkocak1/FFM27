import json
import time
from pathlib import Path

import requests

USER_AGENT = "FFM27-data-tool/0.1 (personal, non-commercial)"


def get_json(url: str, params: dict, cache_file: Path, max_attempts: int = 8) -> dict:
    if cache_file.exists():
        return json.loads(cache_file.read_text(encoding="utf-8"))
    for attempt in range(max_attempts):
        response = requests.get(url, params=params, headers={"User-Agent": USER_AGENT}, timeout=60)
        if response.status_code == 429 or response.status_code >= 500:
            wait = int(response.headers.get("retry-after", 0) or 0) or 15 * (attempt + 1)
            print(f"  {response.status_code} from {url}, waiting {wait}s")
            time.sleep(wait + 2)
            continue
        response.raise_for_status()
        data = response.json()
        cache_file.parent.mkdir(parents=True, exist_ok=True)
        cache_file.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")
        return data
    raise RuntimeError(f"Gave up on {url} after {max_attempts} attempts")


def download(url: str, target: Path) -> Path:
    if target.exists():
        return target
    target.parent.mkdir(parents=True, exist_ok=True)
    with requests.get(url, headers={"User-Agent": USER_AGENT}, stream=True, timeout=120) as response:
        response.raise_for_status()
        tmp = target.with_suffix(target.suffix + ".part")
        with tmp.open("wb") as f:
            for chunk in response.iter_content(1 << 20):
                f.write(chunk)
        tmp.rename(target)
    return target
