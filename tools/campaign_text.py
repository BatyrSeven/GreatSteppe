"""Export or check source strings for the Russian Great Steppe campaign.

No changes to the game, the active locale, player data, or the user's PO files.
A PO can be partial. Missing or fuzzy strings keep their Russian fallback.
"""
from __future__ import annotations

import argparse
import ast
from collections import defaultdict
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "docs/localization/GreatSteppe.pot"
CYRILLIC = re.compile(r"[\u0400-\u052f]")
# A # inside a quoted string is text. Skip only actual GDScript comments.
LEX = re.compile(r"""("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|#[^\n]*""")
FORMAT = re.compile(r"%[-+0]*\d*(?:\.\d+)?[diuoxXfFeEgGscv%]|\{[a-zA-Z][a-zA-Z_0-9]*\}")
KEY = re.compile(r"(?<!\w)(?:F[1-9]\d?|Esc|Tab|Shift|Space|Enter|WASD|Пробел|[A-Z])(?!\w)")
STORY = "valley/petitions.ru.json"
Key = tuple[str, str]
Catalog = dict[Key, set[str]]


def gather() -> Catalog:
    entries: Catalog = defaultdict(set)
    scripts = sorted((ROOT / "valley").rglob("*.gd"))
    scripts += [ROOT / f"ui/{name}.gd" for name in ("kit", "icons", "sounds")]
    for path in scripts + [ROOT / "project.godot", *sorted((ROOT / "valley").glob("*.tscn"))]:
        name = path.relative_to(ROOT).as_posix()
        for number, row in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
            if not CYRILLIC.search(row):
                continue
            for match in LEX.finditer(row):
                literal = match[1]
                if literal and CYRILLIC.search(literal):
                    text = ast.literal_eval(literal)
                    entries["", text].add(f"{name}:{number}")

    def walk(value, source: str, address: str) -> None:
        if isinstance(value, dict):
            for key, item in value.items():
                walk(item, source, f"{address}.{key}" if address else key)
        elif isinstance(value, list):
            for i, item in enumerate(value):
                walk(item, source, f"{address}.{i}")
        elif isinstance(value, str) and CYRILLIC.search(value):
            context = f"story.{address}" if source == STORY else ""
            entries[context, value].add(f"{source}:{address}")

    for name in ("valley/sites.json", "valley/regions.json", STORY):
        walk(json.loads((ROOT / name).read_text(encoding="utf8")), name, "")
    return entries


def quote(text: str) -> str:
    return json.dumps(text, ensure_ascii=False)


def template(entries: Catalog) -> str:
    header = [
        "# Great Steppe. Generated from Russian by tools/campaign_text.py --write.",
        "# See README.md for binding, formatting and story context.",
        'msgid ""', 'msgstr ""',
        '"Project-Id-Version: Great Steppe\\n"',
        '"Content-Type: text/plain; charset=UTF-8\\n"',
        '"Content-Transfer-Encoding: 8bit\\n"',
        '"X-Source-Language: ru\\n"', "",
    ]
    for (context, russian), locations in sorted(entries.items()):
        if not context and (FORMAT.search(russian) or russian != russian.strip()):
            header.append("#. Check runtime formatting or composition before enabling a translation.")
        if KEY.search(russian):
            header.append("#. Preserve key names. Current bindings are substituted at run time.")
        if "{site}" in russian:
            header.append("#. {site} is the uninflected place or clan name.")
        header.append("#: " + " ".join(sorted(locations)))
        if context:
            header.append("msgctxt " + quote(context))
        header.extend(("msgid " + quote(russian), 'msgstr ""', ""))
    return "\n".join(header)


def read_po(text: str):
    """Read the singular subset generated here. Reject unsupported directives."""
    item, field, fuzzy = {}, "", False
    for number, line in enumerate(text.splitlines() + [""], 1):
        line = line.strip()
        if not line:
            if item:
                if not item.keys() >= {"msgid", "msgstr"}:
                    raise ValueError(f"line {number} incomplete entry")
                if item["msgid"]:
                    yield (item.get("msgctxt", ""), item["msgid"]), item["msgstr"], fuzzy
            item, field, fuzzy = {}, "", False
        elif line.startswith("#"):
            fuzzy |= line.startswith("#,") and "fuzzy" in line
        elif line.startswith('"') and field:
            item[field] += json.loads(line)
        else:
            field, _, token = line.partition(" ")
            if field not in ("msgctxt", "msgid", "msgstr") or field in item:
                raise ValueError(f"line {number} unsupported field or missing separator")
            if not token.lstrip().startswith('"'):
                raise ValueError(f"line {number} expected a PO string")
            item[field] = json.loads(token)


def lint(entries: Catalog, data: str) -> tuple[int, int]:
    seen, used = set(), 0
    for pair, translated, fuzzy in read_po(data):
        if pair in seen or pair not in entries:
            raise ValueError(f"duplicate or unknown {pair!r}")
        seen.add(pair)
        if not translated or fuzzy:
            continue
        source = pair[1]
        if not translated.strip() or "\ufffd" in translated:
            raise ValueError(f"empty or damaged text {pair!r}")
        if FORMAT.findall(source) != FORMAT.findall(translated):
            raise ValueError(f"changed placeholders {pair!r}")
        source_keys = KEY.findall(source)
        target_keys = [key for key in KEY.findall(translated) if key not in {"A", "I"} or key in source_keys]
        if sorted(source_keys) != sorted(target_keys):
            raise ValueError(f"changed key names {pair!r}")
        used += 1
    return len(seen), used


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="refresh GreatSteppe.pot")
    parser.add_argument("--po", type=Path, help="check a singular PO against the current Russian text")
    args = parser.parse_args()
    entries = gather()
    body = template(entries)
    if not entries or lint(entries, body) != (len(entries), 0):
        raise ValueError("POT round trip failed")
    if args.write:
        TEMPLATE.parent.mkdir(exist_ok=True)
        TEMPLATE.write_text(body, encoding="utf8", newline="\n")
    if not TEMPLATE.exists() or TEMPLATE.read_text(encoding="utf8") != body:
        raise ValueError("stale translation catalog. Run tools/campaign_text.py --write")
    stories = sum(1 for key, _ in entries if key)
    print(f"Catalog {len(entries)} Russian messages including {stories} story entries")
    if args.po:
        total, ready = lint(entries, args.po.read_text(encoding="utf-8-sig"))
        print(f"{total} entries supplied, {ready} translated without fuzzy flag")


if __name__ == "__main__":
    try:
        main()
    except (OSError, SyntaxError, ValueError) as error:
        sys.exit(str(error))
