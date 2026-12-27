#!/usr/bin/env python3
"""Puts the theme files of themes/ into the apps: writes pkg/kit/built_in.blood.

    python3 scripts/themes.py            write it
    python3 scripts/themes.py --check    say whether it is up to date
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "pkg/kit/built_in.blood"
ORDER = ["aqua", "aero", "metro", "christmas", "horror"]


def with_art(folder, lines):
    """The pointers of a built-in theme are SVG files, which go along as text."""
    out, inside = [], False
    for line in lines:
        line = line.strip()
        inside = line == "[cursors]" if line.startswith("[") else inside
        words = line.split()
        if inside and len(words) == 4 and words[3].endswith(".svg"):
            art = " ".join((folder / words[3]).read_text().split()).replace("> <", "><")
            line = " ".join([*words[:3], art])
        out.append(line)
    return out


def built():
    folders = {p.parent.name for p in (ROOT / "themes").glob("*/theme.conf")}
    names = [n for n in ORDER if n in folders] + sorted(folders - set(ORDER))
    out = "/// The themes of themes/ as text. Made by scripts/themes.py. Don't edit it.\nnamespace kit\n\n"
    out += f"const BUILT_IN: [(str, str); {len(names)}] = [\n"
    for name in names:
        lines = (ROOT / "themes" / name / "theme.conf").read_text().splitlines()
        kept = "\n".join(with_art(ROOT / "themes" / name, lines))
        title = next(line[5:] for line in lines if line.startswith("name "))
        body = kept.replace("\\", "\\\\").replace('"', '\\"').replace("$", "\\$").replace("\n", "\\n")
        out += f'    ("{title}", "{body}")\n'
    return out + "]\n"


if "--check" in sys.argv:
    if OUT.read_text() != built():
        sys.exit("pkg/kit/built_in.blood is old: run python3 scripts/themes.py")
else:
    OUT.write_text(built())
