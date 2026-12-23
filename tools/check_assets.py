"""Verify authored resources, provenance ledgers and the game's actual imports.

This check uses Python 3.10+ and the standard library. It checks consistency,
not legal ownership. Audit newly introduced formats before accepting them here.
"""
from argparse import ArgumentParser
from collections import Counter
from datetime import date
from hashlib import sha256
from pathlib import Path
import json
import re
import struct
import subprocess
import wave
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
QA = DOCS / "qa"
IMPORTED = {".glb": ".scn", ".png": ".ctex", ".svg": ".ctex",
            ".ogg": ".oggvorbisstr", ".wav": ".sample", ".ttf": ".fontdata"}
DIRECT = {".bin", ".json"}
CC0 = "a2010f343487d3f7618affe54f789f5487602331c0a8d03f49e9a7c547cf0499"


def require(valid, message):
    if not valid:
        raise ValueError(str(message))


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def digest(path):
    ctx = sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024*1024), b""):
            ctx.update(block)
    return ctx.hexdigest()


def same(path, checksum, size=None):
    require(path.is_file(), f"Missing {path}")
    require(size is None or size == path.stat().st_size, f"Length changed for {path}")
    require(digest(path) == checksum.lower(), f"SHA-256 differs for {path}")


def local(name):
    require(isinstance(name, str) and name and "\\" not in name and ":" not in name, name)
    path = (ROOT / name).resolve()
    require(path.is_relative_to(ROOT) and path.relative_to(ROOT).as_posix() == name, name)
    return path


def record(assets, name, checksum, purpose, size=None):
    path = local(name)
    require(name not in assets, f"Duplicate resource {name}")
    require(path.suffix in IMPORTED or path.suffix in DIRECT, f"Unknown data type {name}")
    same(path, checksum, size)
    assets[name] = {"sha256": checksum.lower(), "category": purpose}


def complete(info, fields, name):
    require(all(info.get(k) for k in fields.split()), f"Incomplete record for {name}")


def artwork(assets, counts):
    primary = read(DOCS / "campaign-assets.json")
    complete(primary, "creator rights ai_record audit_date", "campaign")
    for entry in primary["assets"]:
        name = entry["path"]
        complete(entry, "role source_commit source_date origin", name)
        path = local(name)
        record(assets, name, entry["sha256"], "campaign", entry["bytes"])
        if path.suffix == ".svg":
            for tag in ElementTree.parse(path).iter():
                kind = tag.tag.split("}")[-1]
                require(kind not in {"image", "style", "script", "text", "foreignObject"},
                        f"Review {kind} in {name}")
                for prop, value in tag.attrib.items():
                    require("href" not in prop and not re.search(r"url\((?!#)", value), name)
        else:
            require(path.suffix == ".json" and read(path), name)
    for entry in read(DOCS / "asset-manifest.json")["assets"]:
        name = entry["path"]
        record(assets, name, entry["sha256"], "workshop", entry["bytes"])
        source = entry["source"]
        complete(source, "kind creator created_at license attribution prompt_or_source_record", name)
        date.fromisoformat(source["created_at"])
        for tool in source["prompt_or_source_record"].split(", "):
            if tool.startswith("tools/"):
                require(local(tool).is_file(), f"Missing generator {tool}")
        if name.endswith(".ttf"):
            require("allow_system_fallback=false" in local(name+".import").read_text(encoding="utf8"),
                    f"System fallback enabled in {name}")
            if name == "valley/fonts/SteppeMarks.ttf":
                require(source["prompt_or_source_record"] == "tools/art/symbols.py", "Missing glyph source")
            else:
                complete(source, "accessed copyright license_file license_sha256 url_or_tool git_blob", name)
                date.fromisoformat(source["accessed"])
                require(source["license"] == "SIL Open Font License 1.1", name)
                family = Path(name).name.split("-")[0].lower().replace("_", "")
                require(family in {"ptserif", "ptsans"}, f"Unreviewed typeface {name}")
                require(source["license_file"] == f"docs/licenses/{family}-OFL.txt", name)
                same(local(source["license_file"]), source["license_sha256"])
                require(source["url_or_tool"].endswith("/ofl/"+family+"/"+Path(name).name), name)
                counts["licensed_fonts"] += 1
        if name.endswith(".glb"):
            with local(name).open("rb") as f:
                magic, version, total, length, kind = struct.unpack("<4sIII4s", f.read(20))
                require(magic == b"glTF" and version == 2 and total == entry["bytes"]
                        and kind == b"JSON" and 0 < length <= total - 20, name)
                scene = json.loads(f.read(length))
            require(scene.get("meshes") and not scene.get("images"), f"Embedded image or empty scene {name}")
            require(all("uri" not in b for b in scene["buffers"]), f"External buffer {name}")
            counts["animations"] += len(scene.get("animations", []))


def rights(masters):
    field = read(DOCS / "recordings.json")
    notes = read(DOCS / "instruments.json")
    same(DOCS / field["local_license"], CC0)
    for key, row in field["recordings"].items():
        complete(row, "url media author date_obtained license terms credit sha256", key)
        require(row["license"] == "CC0-1.0" and row["media"].startswith("https://bigsoundbank.com/"), key)
        date.fromisoformat(row["date_obtained"])
        if masters:
            same(ROOT/"builds"/"sources"/Path(row["media"]).name, row["sha256"], row["size"])
    for name, row in notes["collections"].items():
        complete(row, "repo commit author license author_url rights credit date_obtained", name)
        require(row["license"] == "CC0-1.0" and name in {"VSCO-2-CE", "VCSL"}, name)
        date.fromisoformat(row["date_obtained"])
        same(DOCS/"licenses"/(name+"-CC0.txt"), row["sha256_license"])
    for key, row in notes["items"].items():
        bank = notes["collections"][row["bank"]]
        require(row["media"].startswith("https://raw.githubusercontent.com/" +
                bank["repo"] + "/" + bank["commit"] + "/"), f"Unpinned note {key}")
        if masters:
            same(ROOT/"builds"/"samples"/(key+".wav"), row["sha256"], row["size"])
    return set(field["recordings"]), set(notes["items"])


def sound(assets, counts, masters):
    field, notes = rights(masters)
    used, played = set(), set()
    for reel in ("footfalls", "life", "signals"):
        table = read(QA / ("v700-"+reel+"-bank.json"))
        name = table["file"]
        index = name.removesuffix(".wav") + ".json"
        record(assets, name, table["sha256"], "reel")
        record(assets, index, table["index_sha256"], "reel")
        data = read(local(index))
        require(set(data["groups"]) == set(table["recordings_per_cue"]), name)
        for ids in table["recordings_per_cue"].values():
            used.update(ids)
        takes = [n for lengths in data["groups"].values() for n in lengths]
        require(min(takes) > 0 and len(takes) == table["takes"], name)
        with wave.open(str(local(name)), "rb") as wav:
            require(sum(takes) == data["frames"] == wav.getnframes(), name)
            require(wav.getframerate() == data["rate"] == 48000 and wav.getnchannels() == 1
                    and wav.getsampwidth() == 2 and wav.getcomptype() == "NONE", name)
            pcm = sha256(wav.readframes(data["frames"])).hexdigest()
            require(pcm == table["pcm_sha256"], f"Decoded PCM differs for {name}")
        counts["takes"] += len(takes)
    for name, row in read(QA / "v700-ambience.json")["assets"].items():
        record(assets, "valley/audio/"+name, row["sha256"], "atmosphere", row["bytes"])
        used.update(row["recordings"])
    for song in sorted((QA/"music").glob("*.json")):
        row = read(song)
        record(assets, "valley/audio/"+song.stem+".ogg", row["sha256"], "score", row["bytes"])
        played.update(row["recordings"])
        require(row["notes"] == sum(row["articulations"].values()), song)
        counts["music_frames"] += row["frames"]
    require(used <= field and played <= notes, f"Unknown audio sources {used-field}, {played-notes}")
    counts.update(recordings_used=len(used), notes_used=len(played),
                  field_library=len(field), instrument_library=len(notes))
    counts["masters_checked"] = masters


def tracked_sources():
    listing = subprocess.check_output(["git", "ls-files", "-z", "--", "valley", "ui", "art",
                                       "project.godot", "default_bus_layout.tres"], cwd=ROOT)
    return set(listing.decode("utf8").rstrip("\0").split("\0"))


def inventory(assets, counts, tracked):
    for name in assets:
        require(name in tracked, f"Asset outside Git {name}")
        if Path(name).suffix in IMPORTED:
            require(name+".import" in tracked, f"No versioned import settings for {name}")
    material = {name for name in tracked if Path(name).suffix in set(IMPORTED) | DIRECT}
    require(not material - set(assets), f"Assets without provenance {sorted(material - set(assets))}")
    counts["source_files"] = len(assets)
    counts["types"] = dict(Counter(Path(k).suffix for k in assets))
    counts["groups"] = dict(Counter(row["category"] for row in assets.values()))


def check_pack(pack, assets, counts, tracked, scenes=None):
    staged = {}
    if scenes is not None:
        for item in scenes:
            source = item["source"]
            require(source not in staged and item["nodes"] > 0 and
                    re.fullmatch(r"[0-9a-f]{64}", item["text"]), f"Invalid scene receipt {source}")
            staged[source] = item
    # Include the import stubs, their targets, the script bytecode, raw data
    # and the few engine bootstrap files. Require an exact inventory.
    allowed = {"project.binary", ".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg"}
    exported = {"default_bus_layout.tres": ".res", "valley/valley.tscn": ".scn", "valley/first_light.tscn": ".scn"}

    def redirect(name, suffix):
        stub = name+suffix
        require(stub in pack, f"Missing redirect {stub}")
        targets = pack[stub].get("targets")
        require(targets and len(targets) == 1, f"Ambiguous redirect {stub}")
        target = targets[0]
        require(target in pack and target not in allowed, f"Invalid target for {stub}")
        allowed.update((stub, target))
        return target

    for name, row in assets.items():
        path = Path(name)
        if path.suffix == ".svg" and name.startswith("art/"):
            # The archived 2D campaign retains these originals. No redirects
            # or payloads from that game belong in the current export.
            counts["legacy_sources_excluded"] += 1
            continue
        if path.suffix in IMPORTED:
            target = redirect(name, ".import")
            require(target.startswith(".godot/imported/"+path.name+"-") and
                    target.endswith(IMPORTED[path.suffix]), f"Incorrect import {target}")
            imported = local(target)
            if scenes is not None and path.suffix == ".glb":
                scene = staged.pop("res://"+name, None)
                require(scene and scene["name"] == imported.name and
                        scene["after"] == pack[target]["sha256"].lower(), f"Scene differs {name}")
                same(imported, scene["before"])
                imported = local("builds/valley-import/"+scene["name"])
                counts["scenes_checked"] += 1
                counts["nodes_checked"] += scene["nodes"]
            same(imported, pack[target]["sha256"], pack[target]["bytes"])
            row["import_sha256"] = pack[target]["sha256"]
            counts["imports_checked"] += 1
        if path.suffix in DIRECT or name in {"valley/art/seal.png", "valley/art/opening.png"}:
            require(name in pack and pack[name]["sha256"] == row["sha256"], f"Raw data differs {name}")
            allowed.add(name)
    require(not staged, f"Unclaimed scene receipts {sorted(staged)}")
    for name in sorted(tracked):
        if name in exported:
            dest = redirect(name, ".remap")
            require(dest.startswith(".godot/exported/") and dest.endswith("-"+Path(name).stem+exported[name]), dest)
        elif name.startswith("valley/") and name.endswith((".gdshader", ".gdshaderinc")):
            require(name in pack and digest(local(name)) == pack[name]["sha256"], f"Shader differs {name}")
            allowed.add(name)
        elif name.endswith(".gd") and (name.startswith("valley/") or name in
                                       {"ui/sounds.gd", "ui/icons.gd", "ui/kit.gd"}):
            require(redirect(name, ".remap") == name+"c", f"Wrong script {name}")
    require(set(pack) == allowed,
            f"Unexpected resources {sorted(set(pack)-allowed)}. Missing {sorted(allowed-set(pack))}")
    counts["pack_files"] = len(pack)
    counts["pack_bytes"] = sum(entry["bytes"] for entry in pack.values())
    counts["pack_types"] = dict(Counter(Path(k).suffix for k in pack))


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--masters", action="store_true", help="Verify the original downloaded samples as well")
    parser.add_argument("--pack", type=Path, help="JSON inventory made by tools/payload.gd on the export")
    parser.add_argument("--scenes", type=Path, help="Independent receipts from tools/stage_scenes.gd")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    assets = {}
    counts = Counter()
    from terrain_limits import validate
    validate(ROOT)
    artwork(assets, counts)
    sound(assets, counts, args.masters)
    tracked = tracked_sources()
    inventory(assets, counts, tracked)
    if args.pack:
        check_pack(read(args.pack), assets, counts, tracked, read(args.scenes) if args.scenes else None)
    report = {"summary":dict(counts), "resources":assets}
    if args.report:
        args.report.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n",
                               encoding="utf8", newline="\n")
    print(json.dumps(dict(counts), sort_keys=True))
    print("Checked asset provenance and content consistency")


if __name__ == "__main__":
    main()
