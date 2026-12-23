"""Rehearse a local handoff. Never authenticates, prepares a depot or uploads."""
import argparse
from hashlib import sha256
from pathlib import Path
import shutil
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo

import assemble
from storefront import ROOT, STORE, inventory
from reviewer import CASES, NOTES, check_scene, state
from check_assets import digest, read, require, same
from delivery import Package, tree, write_json

TRAILER = "GreatSteppe-gameplay-ru.mp4"
# Each scene starts with a real save also verified in a separate Windows session.
TAKES = {
    "parade": "01-duel", "crossing": "01-duel", "fight": "01-duel",
    "merchants": "04-markets", "pact": "03-clans", "frost": "02-caravan",
    "inheritance": "05-election", "title": None,
}


def check_build(game, comparison):
    pack = game.fingerprint()
    report = read(comparison)
    require(len(game.meta["native_reports"]) >= 3, "Missing native startup, win or migration tests")
    for k in ("version", "commit", "engine"):
        require(report[k] == game.meta[k], "Wrong build for "+k)
    require(report["identical"] is True and report["reference"] == pack and
            not any(report[k] for k in ("unequal", "changes", "distribution")), "Different builds")
    for key in ("archive_sha256", "exe_sha256", "archive_bytes", "resources_sha256", "pack_files"):
        require(report["repeat"][key] == pack[key], "Unconfirmed build "+key)
    return pack["exe_sha256"]


def check_samples(game, binary, folder, playthrough):
    review = read(folder / "review.json")
    native = read(playthrough)
    items = review["samples"]
    require(review["sha256"] == binary == native["sha256"] and review["commit"] == game.meta["commit"]
            and review["version"] == game.version and items.keys() == CASES.keys(), "Wrong saves or run")
    require({"isolated-manual-slot", "preserve-manual", "load-and-compare-except-view", "election",
             "oath-victory", "trade-victory", "continue-both"} <= set(native["checks"]), "Missing replay")
    events = {row["event"]: row for row in native["timeline"]}
    require(len(events) == len(native["timeline"]), "Duplicate replay entry")
    same(NOTES, review["instructions"])
    note = folder / NOTES.name
    same(note, review["instructions"])
    files = {NOTES.name: note}
    for name, (_, season, seed) in CASES.items():
        sample = items[name]
        file = name + "/campaign-1.json"
        source = folder / file
        require(not source.parent.is_symlink(), name)
        same(source, sample["sha256"])
        data, token = state(source, season, seed)
        check_scene(name, data)
        require(sample["campaign"] == token and sample["season"] == season and sample["seed"] == seed, name)
        checked = events[name+"-checked"]
        exit_row = events[name+"-exit"]
        require(checked["original"] == sample["sha256"] and checked["season"] == season + len(sample.get("following", [])) and
                exit_row["code"] == 0 and "Shutdown complete window" in exit_row["output"], name)
        if name != "05-election":
            loaded = events[name+"-loaded"]
            require(loaded["campaign"] == token and loaded["season"] == season and
                    loaded["process"] == exit_row["process"], name)
        count = {"05-election": 5, "06-union": 2, "07-trade": 2}.get(name, 0)
        following = sample.get("following", [])
        require(len(following) == count, name)
        for i, expected in enumerate(following, 1):
            row = events[name+"-turn-"+str(season+i)]
            require(row["campaign"] == expected and row["season"] == season+i and
                    row["process"] == exit_row["process"], name)
            win = (2 if name == "07-trade" else 1) if i == count-1 else 0
            require(row.get("victory", 0) == win, "Unexpected ending in "+name)
        files[file] = source
    return items, files


def check_media(game, binary, items, folder, ffmpeg):
    media = read(folder / "media.json")
    require(media["game"] == binary and media["commit"] == game.meta["commit"] and
            media["version"] == game.version, "Media from a different build")
    same(Path(assemble.__file__), media["assembly"])
    same(assemble.MUSIC, media["music"]["music_sha256"])
    require(media["music"]["start_seconds"] == assemble.ENTRY, "Changed music cue")
    takes = media["takes"]
    require(takes.keys() == TAKES.keys(), "Incomplete shoot")
    director = assemble.sha(assemble.DIRECTOR)
    for key, label in TAKES.items():
        t = takes[key]
        require(t["name"] == key and t["format"] == "png" and t["package"] == binary and
                t["director"] == director and t["version"] == game.version and
                t["commit"] == game.meta["commit"] and game.meta["engine"] in t["engine"] and
                (t["width"], t["height"], t["fps"]) == (1920, 1080, assemble.FPS), "Bad master "+key)
        require(t["record_sha256"] == (items[label]["sha256"] if label else ""), key+" save")
    require(len(media["shots"]) == len(assemble.CUTS), "Wrong edit")
    cursor = 0
    for shot, (name, anchor, _, length) in zip(media["shots"], assemble.CUTS):
        require((shot["take"], shot["anchor"], shot["out"], shot["frames"]) ==
                (name, anchor, cursor, length) and 0 <= shot["start"] <= takes[name]["frames"]-length, anchor)
        cursor += length
    frames = media["screens"]
    require(len(frames) == len(assemble.SCREENS), "Incomplete gallery")
    files = {}
    for i, (photo, (name, tag)) in enumerate(zip(frames, assemble.SCREENS), 1):
        rel = f"screens/{i:02d}-{tag}.png"
        require(photo["path"] == rel and photo["take"] == name and photo["label"] == tag and
                0 < photo["frame"] <= takes[name]["frames"] and
                assemble.picture(folder / rel) == photo["sha256"], rel)
        files[rel] = folder / rel
    poster = folder / "poster.png"
    require(assemble.picture(poster) == media["poster"]["sha256"] and
            media["poster"]["frame_index"] == assemble.POSTER, poster)
    movie = folder / TRAILER
    same(movie, media["movie"]["sha256"], media["movie"]["bytes"])
    verified = assemble.verify_media(ffmpeg, movie, cursor)
    for key in ("sha256", "width", "height", "fps", "frames", "bytes"):
        require(verified[key] == media["movie"][key], TRAILER+" "+key)
    files["trailer/"+TRAILER] = movie
    files["trailer/poster.png"] = poster
    return files


def archive(destination, files):
    table = {}
    with ZipFile(destination, "x") as result:
        for path, file in sorted(files.items()):
            require(file.is_file() and not file.is_symlink(), file)
            row = ZipInfo(path, date_time=(2000, 1, 1, 0, 0, 0))
            row.create_system = 0
            row.external_attr = 32
            table[path] = dict(sha256=digest(file), bytes=file.stat().st_size)
            with file.open("rb") as src, result.open(row, "w") as dst:
                shutil.copyfileobj(src, dst, 1048576)
    with ZipFile(destination) as check:
        require(check.namelist() == sorted(files), "Archive listing changed")
        for path, info in table.items():
            require(check.getinfo(path).file_size == info["bytes"], path)
            hashed = sha256()
            with check.open(path) as s:
                for block in iter(lambda: s.read(1048576), b""):
                    hashed.update(block)
            require(hashed.hexdigest() == info["sha256"], path)
    return dict(sha256=digest(destination), bytes=destination.stat().st_size, files=table)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    for argument in ("package", "comparison", "media", "review", "playthrough", "output"):
        parser.add_argument(argument, type=Path)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()
    target = args.output.resolve()
    require(target.parent == ROOT / "builds" and not target.exists(), "Choose a new builds subfolder")
    game = Package(args.package)
    binary = check_build(game, args.comparison)
    items, private = check_samples(game, binary, args.review, args.playthrough)
    page = check_media(game, binary, items, args.media, args.ffmpeg)
    assets = inventory()
    forms = {}
    for name in assets["graphics"]:
        page["graphics/"+name] = STORE / "graphics" / name
    for name in assets["copy"]:
        if name.startswith(("content.", "disclosure.")):
            forms[name] = STORE / "copy" / name
        else:
            page["copy/"+name] = STORE / "copy" / name
    proof = dict(version=game.version, commit=game.meta["commit"], game=binary,
                 comparison=digest(args.comparison), media=digest(args.media / "media.json"),
                 review=digest(args.review / "review.json"), playthrough=digest(args.playthrough))
    with TemporaryDirectory(dir=target.parent) as scratch:
        folder = Path(scratch) / "checked"
        folder.mkdir()
        receipts = {}
        for name, files in (("store", page), ("private-review", private), ("survey-drafts", forms)):
            filename = f"GreatSteppe-{game.version}-{name}.zip"
            receipts[filename] = archive(folder / filename, files)
            print(filename, len(files), "verified files")
        write_json(folder / "kit.json", dict(**proof, archives=receipts))
        tree(folder, {name: r["sha256"] for name, r in receipts.items()} |
             {"kit.json": digest(folder / "kit.json")})
        require(not target.exists(), target)
        folder.rename(target)
    print("Verified", target)


if __name__ == "__main__":
    run()
