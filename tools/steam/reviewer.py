"""Prepare only optional Steam review saves. Does not access the player's profile."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent))
from delivery import Package, write_json
from check_assets import require, read, digest, same

# Stable labels also used in the plain-text instructions. Review copies are
# regular game files. No editing gold, starting positions, story flags or dates.
CASES = {
    "01-duel": ("sortie", 0, 1465),
    "02-caravan": ("oath", 2, 1223),
    "03-clans": ("oath", 4, 1223),
    "04-markets": ("trade", 9, 0),
    "05-election": ("oath", 20, 1223),
    "06-union": ("oath", 23, 1223),
    "07-trade": ("trade", 13, 0),
    "08-family": ("last-family", 128, 192),
}
NOTES = ROOT / "docs" / "steam" / "REVIEW.en.txt"


def state(path, number, seed):
    require(0 < path.stat().st_size <= 8388608, path)
    document = read(path)
    require(set(document) == {"version", "time", "body", "check"}, path)
    body = document["body"]
    text = f"{document['version']}/{document['time']}/{body}"
    require(hashlib.sha256(text.encode()).hexdigest() == document["check"], path)
    data = json.loads(body)
    require(data["map"] == "shu" and data["core"]["season"] == number and
            data["petitions"]["seed"] == seed and not data["view"]["advice"], path)
    require(not re.search(r"(?:https?://|[A-Za-z]:[\\/]|AppData|\\Users\\)", body, re.I), path)
    # Exclude only camera, overlays and first-year advice, like native_valley.ps1.
    token = '"view":'
    require(body.count(token) == 1, "Expected one view")
    start = body.index(token) + len(token)
    _, end = json.JSONDecoder().raw_decode(body, start)
    canonical = body[:start] + "{}" + body[end:]
    return data, hashlib.sha256(canonical.encode()).hexdigest().upper()


def check_scene(name, data):
    seats = data["lands"]["seats"]
    town = data["centres"]
    goal = data["ambitions"]
    if name == "01-duel":
        require(len(data["core"]["forces"]) == 2 and not data["core"]["war"], name)
    elif name == "02-caravan":
        require(data["petitions"]["current"]["id"] == "axle", name)
    elif name == "03-clans":
        require(seats["~28"]["standing"] == 43 and not seats["~28"]["attached"], name)
    elif name in ("04-markets", "07-trade"):
        require(goal["chosen"] == 2 and goal["streak"] == (3 if name == "04-markets" else 7)
                and town["owned"] and town["level"] >= 6, name)
    elif name == "05-election":
        require(data["court"]["pending"] and 2 in data["court"]["candidates"], name)
    elif name == "06-union":
        require(goal["chosen"] == 1 and all(seats["~"+str(k)]["attached"] and
                seats["~"+str(k)]["loyalty"] >= 55 for k in (27, 28, 29)), name)
    elif name == "08-family":
        require(town["population"]["~9"] == 1 and town["livestock"]["~9"] == 0, name)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("package", "victories", "defeat", "sortie", "output"):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    folder = args.output.resolve()
    require(folder.parent == ROOT / "builds" and not folder.exists(), "Choose a fresh builds subfolder")
    game = Package(args.package)
    binary = game.fingerprint()["exe_sha256"]
    source = {"oath": args.victories, "trade": args.victories, "last-family": args.defeat}
    sortie = read(args.sortie / "campaigns.json")
    require(sortie["sha256"] == binary, "Wrong opening save package")
    notes = NOTES.read_text(encoding="utf-8")
    files = {"REVIEW.en.txt": digest(NOTES)}
    checks = {}
    for key, directory in source.items():
        report = read(directory / "verified.json")
        require(report["sha256"] == binary, f"Wrong binary for {key}")
        events = {s["event"]: s for s in report["timeline"]}
        require(events[key+"-exit"]["code"] == 0, f"Unverified exit for {key}")
        checks[key] = events
    with TemporaryDirectory(dir=folder.parent) as temporary:
        stage = Path(temporary) / "kit"
        stage.mkdir()
        (stage / "REVIEW.en.txt").write_bytes(NOTES.read_bytes())
        items = {}
        for name, (key, number, seed) in CASES.items():
            require(notes.count(name) == 1, f"Missing or duplicate {name} in instructions")
            if key == "sortie":
                path = args.sortie / "start-1465/quick.json"
                sha = sortie["files"]["start-1465/quick.json"]
            else:
                label = f"{key}-{number}"
                path = source[key] / (label+".json")
                sha = checks[key][label]["hash"]
            same(path, sha)
            save, world = state(path, number, seed)
            check_scene(name, save)
            slot = stage / name / "campaign-1.json"
            slot.parent.mkdir()
            slot.write_bytes(path.read_bytes())
            files[slot.relative_to(stage).as_posix()] = sha
            item = {"sha256": sha, "season": number, "seed": seed, "campaign": world}
            if key != "sortie":
                require(world == checks[key][label]["campaign"], name)
            if name in ("05-election", "06-union", "07-trade"):
                item["following"] = [checks[key][f"{key}-{turn}"]["campaign"]
                                     for turn in range(number+1, (26 if key == "oath" else 16))]
            items[name] = item
        write_json(stage / "review.json", {"version": game.version, "commit": game.meta["commit"],
                   "sha256": binary, "samples": items, "instructions": files["REVIEW.en.txt"]})
        files["review.json"] = digest(stage / "review.json")
        require({p.relative_to(stage).as_posix() for p in stage.rglob("*") if p.is_file()} == files.keys(), "Review kit inventory")
        for rel, expected in files.items():
            same(stage / rel, expected)
        stage.rename(folder)
    print(f"Verified {len(items)} unmodified saves for {binary} in {folder}")


if __name__ == "__main__":
    run()
