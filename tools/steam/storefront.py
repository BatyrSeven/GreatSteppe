"""Assemble store text and approved artwork into a checked inventory."""
from pathlib import Path
import re
import sys
import unicodedata

ROOT = Path(__file__).resolve().parents[2]
STORE = ROOT / "docs" / "steam"
sys.path.insert(0, str(ROOT / "tools"))
from check_assets import digest, read, require
from delivery import tree, write_json

FIELDS = ("short", "about", "content", "disclosure")


def inventory():
    copy = STORE / "copy"
    files = {f"{key}.{lang}.txt" for key in FIELDS for lang in ("ru", "en")}
    require({p.name for p in copy.iterdir()} == files, "Missing or unexpected store copy")
    result = {}
    for name in sorted(files):
        path = copy / name
        require(path.is_file() and not path.is_symlink(), path)
        key, lang, _ = name.split(".")
        text = path.read_text(encoding="utf-8").strip()
        require(text and unicodedata.normalize("NFC", text) == text, name)
        require(all(ch == "\n" or unicodedata.category(ch) not in ("Cc", "Cf", "Cs") for ch in text), name)
        require(not re.search(r"(?i)https?://|www\.|<[^>]*>|TODO|FIXME|\bTBD\b|\$\{|%APPDATA%", text), name)
        if lang == "ru":
            require(re.search("[а-яА-ЯёЁ]", text), name)
        else:
            require(not re.search("[а-яА-ЯёЁ]", text), name)
        if key == "about":
            require(len(re.findall(r"(?m)^\[h2\][^\[\]\n]+\[/h2\]$", text)) == 4, name)
            require("1465" in text, name)
            text = text.replace("[h2]", "").replace("[/h2]", "")
        if key == "short":
            # A house limit for readability in both languages.
            require(len(text) <= 250 and "\n" not in text, name)
        if key in ("about", "short") and lang == "en":
            require("Russian" in text, name)
        if key == "disclosure":
            require("OpenAI" in text and "Codex" in text, name)
        require("[" not in text and "]" not in text, name)
        result[name] = dict(characters=len(text), sha256=digest(path))
    graphics = read(ROOT / "docs/qa/v920-graphics.json")["files"]
    require(len(graphics) == 10, "Expected ten verified graphics")
    tree(STORE / "graphics", {key: row["sha256"] for key, row in graphics.items()})
    return dict(copy=result, graphics=graphics)


if __name__ == "__main__":
    report = inventory()
    if len(sys.argv) == 2:
        write_json(Path(sys.argv[1]), report)
    for field, stats in report["copy"].items():
        print(field, stats["characters"])
    print("Verified", len(report["graphics"]), "artwork files")
