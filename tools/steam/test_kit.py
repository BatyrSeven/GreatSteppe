"""Exercise the local kit checker with damaged copies. Leaves the originals untouched."""
import argparse
from copy import deepcopy
from pathlib import Path
from tempfile import TemporaryDirectory

from kit import check_build, check_samples, check_media, Package, ROOT, read, write_json


def rejects(label, check, message):
    try:
        check()
    except ValueError as failure:
        if message not in str(failure):
            raise
        print("Rejected", label, "-", message)
        return
    raise AssertionError("Accepted " + label)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    for argument in ("package", "comparison", "media", "review", "playthrough"):
        parser.add_argument(argument, type=Path)
    args = parser.parse_args()
    game = Package(args.package)
    binary = check_build(game, args.comparison)
    items, _ = check_samples(game, binary, args.review, args.playthrough)
    with TemporaryDirectory(dir=ROOT / "builds") as temp:
        scratch = Path(temp)
        comparison = read(args.comparison)
        comparison["repeat"]["exe_sha256"] = "F"*64
        file = scratch / "changed-comparison.json"
        write_json(file, comparison)
        rejects("wrong second EXE", lambda: check_build(game, file), "Unconfirmed build exe_sha256")
        for i, case in enumerate(("lost reply", "wrong decision", "missed ending", "changed save")):
            play = read(args.playthrough)
            rows = {r["event"]: r for r in play["timeline"]}
            if case == "lost reply":
                rows["05-election-turn-25"]["campaign"] = "F"*64
                expected = "05-election"
            elif case == "wrong decision":
                rows["06-union-loaded"]["campaign"] = items["07-trade"]["campaign"]
                expected = "06-union"
            elif case == "missed ending":
                del rows["07-trade-turn-14"]["victory"]
                expected = "Unexpected ending in 07-trade"
            else:
                rows["08-family-checked"]["original"] = items["01-duel"]["sha256"]
                expected = "08-family"
            file = scratch / f"run-{i}.json"
            write_json(file, play)
            rejects(case, lambda: check_samples(game, binary, args.review, file), expected)
        original = read(args.media / "media.json")
        for i, case in enumerate(("draft AVI", "mixed campaigns", "mixed game", "mixed gallery")):
            folder = scratch / str(i)
            folder.mkdir()
            media = deepcopy(original)
            if case == "draft AVI":
                media["takes"]["parade"]["format"] = "avi"
                expected = "Bad master parade"
            elif case == "mixed campaigns":
                media["takes"]["inheritance"]["record_sha256"] = items["02-caravan"]["sha256"]
                expected = "inheritance save"
            elif case == "mixed game":
                media["game"] = "F"*64
                expected = "Media from a different build"
            else:
                media["screens"].reverse()
                expected = "screens/01-yurts.png"
            write_json(folder / "media.json", media)
            rejects(case, lambda: check_media(game, binary, items, folder, "ffmpeg"), expected)


if __name__ == "__main__":
    run()
