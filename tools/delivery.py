"""Check two Windows packages or prepare a local SteamPipe Preview input.

Read-only on the source packages. Does not run SteamCMD, authenticate or upload.
Requires Python 3.10+. Pass package-* directories, not the top-level builds/.
"""
import argparse
import json
import re
import shutil
from pathlib import Path
from zipfile import BadZipFile, ZipFile
from hashlib import sha256

from check_assets import digest, read, require, same

NOTICES = {"VALLEY.txt", "Godot-licenses.txt", "CREDITS.txt", "ptsans-OFL.txt", "ptserif-OFL.txt"}


def write_json(path, data):
    with path.open("x", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\n")


def tree(folder, expected):
    require({x.name for x in folder.iterdir()} == expected.keys(), f"Unexpected contents {folder}")
    for name, fingerprint in expected.items():
        file = folder / name
        require(not file.is_symlink(), f"Linked file {file}")
        same(file, fingerprint)


class Package:
    def __init__(self, folder):
        self.folder = folder.resolve(strict=True)
        manifest, = self.folder.glob("GreatSteppe-Valley-*-build.json")
        self.path = manifest
        meta = read(manifest)
        self.meta = meta
        self.version = meta["version"]
        require(re.fullmatch(r"\d+\.\d+(?:\.\d+)?", self.version), "Bad version")
        prefix = "GreatSteppe-Valley-"+self.version
        require(manifest.name == prefix+"-build.json", manifest.name)
        require(meta["dirty"] is False and re.fullmatch(r"[a-f0-9]{40}", meta["commit"]), "Unclean build")
        self.exe = prefix+".exe"
        files = meta["files"]
        require(files.keys() == NOTICES | {self.exe}, "Unexpected manifest files")
        self.install = self.folder / "unpacked"
        tree(self.install, files)
        same(self.folder / self.exe, files[self.exe])
        archive = self.folder / (prefix+"-Windows-x64.zip")
        same(archive, meta["archive_sha256"])
        self.size = archive.stat().st_size
        with ZipFile(archive, "r") as package:
            require(len(package.namelist()) == len(files) and set(package.namelist()) == files.keys(),
                    "Unexpected archive files")
            for name, fingerprint in files.items():
                expected_size = (self.install / name).stat().st_size
                require(package.getinfo(name).file_size == expected_size, f"Size differs {name}")
                ctx = sha256()
                with package.open(name) as stream:
                    for block in iter(lambda: stream.read(1024*1024), b""):
                        ctx.update(block)
                require(ctx.hexdigest() == fingerprint.lower(), f"Archived file changed {name}")
        for name, key in (("inventory", "inventory"), ("resources", "resources"), ("scenes", "import")):
            if key != "import" or "scenes_checked" in meta["assets"] or key+"_sha256" in meta:
                same(self.folder / (name+".json"), meta[key+"_sha256"])
        for i, expected in enumerate(meta["native_reports"]):
            report = self.folder / f"native-{i}.json"
            same(report, expected)
            require(read(report)["sha256"] == files[self.exe], "Different executable in native tests")
        audit = read(self.folder / "inventory.json")
        self.resources = read(self.folder / "resources.json")
        require(audit["game_sha256"] == files[self.exe] and
                audit["resources_sha256"] == meta["resources_sha256"] and
                audit["summary"] == meta["assets"] and len(self.resources) == meta["assets"]["pack_files"],
                "Inventory mismatch")
        require("Shu valley loaded V"+self.version+" " in meta["smoke"], "Missing EXE smoke check")
        checks = meta["tests"]
        half = len(checks)//2
        require(half >= 23 and checks[:half] == checks[half:] and all(
                re.fullmatch(r"(?:\w+: [1-9]\d* checks, 0 failed|Valley checks [1-9]\d*, failed 0)", row) for row in checks),
                "Incomplete tests")

    def fingerprint(self):
        return {"manifest_sha256": digest(self.path), "archive_sha256": self.meta["archive_sha256"],
                "archive_bytes": self.size, "exe_sha256": self.meta["files"][self.exe],
                "resources_sha256": self.meta["resources_sha256"], "pack_files": len(self.resources)}


def diff(before, after):
    return [{"file": path, "original": before.get(path), "worktree": after.get(path)}
            for path in sorted(before.keys() | after.keys()) if before.get(path) != after.get(path)]


def compare(a, b, output):
    require(not a.folder.samefile(b.folder) and not a.path.samefile(b.path), "Repeated package path")
    for key in ("commit", "engine", "version"):
        require(a.meta[key] == b.meta[key], "Different "+key)
    inputs = diff(a.resources, b.resources)
    files = diff(a.meta["files"], b.meta["files"])
    equal = (not inputs and not files and a.meta["archive_sha256"] == b.meta["archive_sha256"]
             and a.meta["resources_sha256"] == b.meta["resources_sha256"])
    report = {"version": a.version, "commit": a.meta["commit"], "engine": a.meta["engine"],
              "reference": a.fingerprint(), "repeat": b.fingerprint(),
              "unequal": len(inputs), "changes": inputs, "distribution": files, "identical": equal}
    write_json(output, report)
    print(f"{len(inputs)} changed resources, {len(files)} changed distribution files. Report {output}")
    require(equal, "Packages differ")


def vdf(files, version, app, depot):
    result = ['"AppBuild"', '{', f'    "AppID" "{app}"',
              f'    "Desc" "Great Steppe {version} Windows x64 preview"',
              '    "Preview" "1"', r'    "ContentRoot" "..\content"', r'    "BuildOutput" "..\output"',
              '    "Depots"', '    {', f'        "{depot}"', '        {']
    for name in sorted(files):
        result.extend(['            "FileMapping"', '            {',
                       f'                "LocalPath" "{name}"',
                       '                "DepotPath" "."',
                       '                "Recursive" "0"', '            }'])
    result.extend(['        }', '    }', '}'])
    return "\n".join(result)+"\n"


def prepare(build, target, app, depot):
    require(bool(app) == bool(depot), "Provide both IDs or neither")
    if app:
        for value in (app, depot):
            require(re.fullmatch("[1-9][0-9]{0,9}", value) and int(value) < 2**32, "Expected numeric ID")
    else:
        app, depot = "__APP_ID__", "__DEPOT_ID__"
    target.mkdir()
    content = target / "content"
    content.mkdir()
    (target / "output").mkdir()
    (target / "scripts").mkdir()
    # A stable launch path works across game updates. The executable contains
    # the pack, so renaming it leaves the payload and PE resources untouched.
    files = {}
    for source, fingerprint in build.meta["files"].items():
        name = "GreatSteppe.exe" if source == build.exe else source
        shutil.copyfile(build.install / source, content / name)
        files[name] = fingerprint
    tree(content, files)
    script = target / "scripts" / "windows-preview.vdf"
    with script.open("x", encoding="ascii", newline="\n") as f:
        f.write(vdf(files, build.version, app, depot))
    report = {"version": build.version, "commit": build.meta["commit"], "package": build.fingerprint(),
              "launch": "GreatSteppe.exe", "platform": "windows-x64", "files": files,
              "bytes": sum((content / name).stat().st_size for name in files),
              "mapping_sha256": digest(script), "placeholders": app == "__APP_ID__",
              "steamcmd_run": False}
    write_json(target / "manifest.json", report)
    verify(build, target)


def verify(build, target):
    receipt = read(target / "manifest.json")
    require(receipt["package"] == build.fingerprint() and receipt["commit"] == build.meta["commit"] and
            receipt["version"] == build.version, "Package mismatch")
    files = build.meta["files"].copy()
    files["GreatSteppe.exe"] = files.pop(build.exe)
    require(receipt["files"] == files and receipt["launch"] == "GreatSteppe.exe", "Wrong launch files")
    tree(target / "content", files)
    require(receipt["bytes"] == sum((target / "content" / name).stat().st_size for name in files),
            "Wrong depot size")
    script = target / "scripts" / "windows-preview.vdf"
    same(script, receipt["mapping_sha256"])
    layout = script.read_text(encoding="ascii")
    if receipt["placeholders"]:
        app, depot = "__APP_ID__", "__DEPOT_ID__"
    else:
        app, = re.findall(r'"AppID" "([1-9][0-9]{0,9})"', layout)
        depot, = re.findall(r'^        "([1-9][0-9]{0,9})"$', layout, flags=re.M)
    require(layout == vdf(files, build.version, app, depot), "File mapping differs from Preview")
    print(f"{len(files)} Windows files verified in {target}. Local check only. SteamCMD was not run.")
    if receipt["placeholders"]:
        print("Template only. AppID and DepotID have not been assigned here.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    check = commands.add_parser("compare")
    check.add_argument("first", type=Path)
    check.add_argument("second", type=Path)
    check.add_argument("output", type=Path)
    stage = commands.add_parser("stage")
    stage.add_argument("package", type=Path)
    stage.add_argument("target", type=Path, help="New directory. Nothing here should be in Git")
    stage.add_argument("--app")
    stage.add_argument("--depot")
    validation = commands.add_parser("verify")
    validation.add_argument("package", type=Path)
    validation.add_argument("target", type=Path)
    args = parser.parse_args()
    if args.action == "compare":
        compare(Package(args.first), Package(args.second), args.output)
    elif args.action == "stage":
        prepare(Package(args.package), args.target, args.app, args.depot)
    elif args.action == "verify":
        verify(Package(args.package), args.target)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, BadZipFile) as error:
        raise SystemExit(str(error)) from error
