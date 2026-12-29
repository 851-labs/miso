#!/usr/bin/env python3
"""Turns the harness symbol sets into the outlines the Metal client embeds.

Run it after a change to Harness.xcassets: python3 scripts/harness-marks.py

Every set holds three drawings, Ultralight, Regular and Black, whose points lie on straight lines. So the
Regular drawing and the way to Black say everything, for any weight. A path with an opacity is a layer in a
lighter tone. A gradient called Regular-S-colors, in the units of that drawing, has the colors of its maker.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SETS = ROOT / "blood-gpu/pkg/brand/artwork/Harness.xcassets"
BRAND = ROOT / "blood-gpu/pkg/brand"
OUT = BRAND / "marks.c"
WIDTHS = BRAND / "widths.blood"
# From the top to the bottom of a mark's box: 96 units around the middle of a capital letter, which AppKit centers.
TOP, HEIGHT = -83.23, 96
HEAD = """// The marks of the harnesses, as symbols that the engine draws. licenses.txt says where the artwork comes from.
// Made by scripts/harness-marks.py from artwork/Harness.xcassets. Don't edit it.
#include "../ui/mac/ui_outlines.h"

static const UiOutline marks[] = {
"""
TAIL = """};

__attribute__((constructor)) static void add_marks(void) { ui_add_outlines(marks, sizeof marks / sizeof marks[0]); }
"""
# How far a drawing may be off the straight line, in units of a hundredth of a point.
TOLERANCE = 0.002


def drawing(svg: str, weight: str) -> tuple[str, list[float], float, list[int]]:
    """The commands, the coordinates, the width between the margins, and how much each layer covers in percent."""
    group = re.search(rf'<g id="{weight}-S" transform="matrix\(1 0 0 1 ([\d.]+) 696\)">(.*?)</g>', svg, re.S)
    left, right = (float(re.search(rf'id="{side}-margin-{weight}-S" x1="([\d.]+)"', svg)[1]) for side in ("left", "right"))
    assert group and float(group[1]) == left, weight
    paths = re.findall(r"<path [^>]*>", group[2])
    covers = [round(100 * float((re.search(r' opacity="([^"]*)"', p) or [0, "1"])[1])) for p in paths]
    toned = any(cover != 100 for cover in covers)
    path = ("|" if toned else "").join(re.search(r' d="([^"]*)"', p)[1] for p in paths)
    commands = "".join(re.findall(r"[A-Za-z|]", path))
    assert set(commands) <= set("MLCZ|"), commands
    return commands, [float(n) for n in re.findall(r"-?[\d.]+", path)], right - left, covers if toned else []


def fade(svg: str) -> str:
    """The gradient of a mark that has one, as the last fields of its outline."""
    found = re.search(r'<linearGradient id="Regular-S-colors"([^>]*)>(.*?)</linearGradient>', svg, re.S)
    if not found:
        return ""
    x1, y1, x2, y2 = (number(float(re.search(rf' {name}="([^"]*)"', found[1])[1])) for name in ("x1", "y1", "x2", "y2"))
    stops = re.findall(r'<stop offset="([^"]*)" stop-color="#(\w{6})"/>', found[2])
    inks = ", ".join(f"{{ {float(at)}f, 0x{ink} }}" for at, ink in stops)
    return (f"\n      (const UiOutlineFade[]){{ {{ 0, {len(stops)}, {{ {x1}, {y1} }}, {{ {x2}, {y2} }},\n"
            f"          {{ {inks} }} }}, {{ 0 }} }}, NULL")


def number(value: float) -> str:
    return f"{value:.3f}".rstrip("0").rstrip(".").replace("-0.", "-.").removeprefix("0") or "0"


def main() -> None:
    marks, widths = [], []
    for folder in sorted(SETS.glob("*.symbolset")):
        svg = next(folder.glob("*.svg")).read_text()
        light, regular, black = (drawing(svg, weight) for weight in ("Ultralight", "Regular", "Black"))
        assert light[0] == regular[0] == black[0], f"{folder.name}: the drawings don't match"
        assert light[3] == regular[3] == black[3], f"{folder.name}: the tones don't match"
        off = max(abs((a + c) / 2 - b) for a, b, c in zip(light[1], regular[1], black[1]))
        assert off < TOLERANCE, f"{folder.name}: Regular is {off} off the middle"
        points = ",".join(number(b) for b in regular[1])
        steps = ",".join(number(c - b) for b, c in zip(regular[1], black[1]))
        layers = f", (const uint8_t[]){{ {', '.join(map(str, regular[3]))} }}" if regular[3] else ""
        colors = fade(svg)
        if colors:
            layers = (layers or ", NULL") + ", NULL," + colors
        width, step = number(regular[2]), number(black[2] - regular[2])
        widths.append(f'        "{folder.stem}" => ({regular[2]:.1f}, {black[2] - regular[2]:.3f})\n')
        marks.append(f'    {{ "{folder.stem}", {{ 0, {TOP}, {width}, {HEIGHT} }}, {step}, false, "{regular[0]}",\n'
                     f"      (const float[]){{ {points} }},\n      (const float[]){{ {steps} }}{layers} }},\n")
    OUT.write_text(HEAD + "".join(marks) + TAIL)
    WIDTHS.write_text("/// Made by scripts/harness-marks.py. Don't edit it.\nnamespace brand\n\n"
                      "/// How wide a mark is at Regular with its margins, in hundredths of a point size, and how much Black adds.\n"
                      "fn harness_width(resource: str) -> (f32, f32) {\n    match resource {\n"
                      + "".join(widths) + "        _ => (0.0, 0.0)\n    }\n}\n")
    print(f"{len(marks)} marks, {OUT.stat().st_size // 1024} KB")


main()
