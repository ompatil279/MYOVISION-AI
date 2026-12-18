"""Fetch a fixed PDDL UI-PRMD subset. Verify every file against the pinned Git tree."""

import json
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha1
from pathlib import Path
from urllib.request import urlopen

REV = "475c66aba07731adbe1c90a15462fd30be564593"
REPO = "jkaethee/UI-PRMD_Exercise_Model"
MOVES = {1: "Deep squat", 4: "Side lunge", 5: "Sit to stand", 7: "Shoulder abduction"}
EPISODES = 5


def paths():
    for e in range(1, EPISODES + 1):
        for s in range(1, 11):
            for m in MOVES:
                yield f"Segmented Movements/Vicon/Positions/m{m:02}_s{s:02}_e{e:02}_positions.txt"


def verify(data, digest):
    if sha1(f"blob {len(data)}\0".encode() + data).hexdigest() != digest:
        raise ValueError("Unexpected Git blob")


def main(root):
    root.mkdir(exist_ok=True, parents=True)
    manifest = root / "tree.json"
    if not manifest.exists():
        manifest.write_bytes(
            urlopen(
                f"https://api.github.com/repos/{REPO}/git/trees/{REV}?recursive=1",
                timeout=90,
            ).read()
        )
    tree = json.loads(manifest.read_bytes())
    if tree["sha"] != REV or tree["truncated"]:
        raise ValueError("Incomplete manifest")
    hashes = {e["path"]: e["sha"] for e in tree["tree"]}

    def get(path):
        dest = root / Path(path).name
        if dest.exists():
            verify(dest.read_bytes(), hashes[path])
            return
        url = f"https://raw.githubusercontent.com/{REPO}/{REV}/" + path.replace(
            " ", "%20"
        )
        for attempt in range(3):
            try:
                data = urlopen(url, timeout=45).read()
                verify(data, hashes[path])
                dest.write_bytes(data)
                return
            except OSError:
                if attempt == 2:
                    raise
                time.sleep(2**attempt)

    with ThreadPoolExecutor(10) as pool:
        list(pool.map(get, paths()))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
