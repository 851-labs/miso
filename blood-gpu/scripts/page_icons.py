#!/usr/bin/env python3
"""Draws the small tiles beside the pages of Miso Code's settings: apps/code/page_icons/shapes.c.

    python3 scripts/page_icons.py

Everything is on a grid of 20, a unit for each point that a tile has in the list. Each tile is a rounded square with a
light edge, and what it shows on top.
"""
from math import atan2, cos, degrees, radians, sin
from pathlib import Path

from outlines import Fade, outline, path, table

OUT = Path(__file__).resolve().parent.parent / "apps/code/page_icons/shapes.c"
GRID = 20


def box(x, y, w, h, r) -> str:
    """A rounded rectangle, clockwise. Shapes that overlap in one layer all have to turn the same way."""
    return (f"M{x + r} {y}H{x + w - r}A{r} {r} 0 0 1 {x + w} {y + r}V{y + h - r}A{r} {r} 0 0 1 {x + w - r} {y + h}"
            f"H{x + r}A{r} {r} 0 0 1 {x} {y + h - r}V{y + r}A{r} {r} 0 0 1 {x + r} {y}Z")


def smooth(x, y, w, h, r) -> str:
    """The same with the corners of macOS, which begin a radius and a half away. The numbers are SwiftUI's."""
    bend = [(1.08849, 0), (0.86841, 0), (0.63149, 0.07491), (0.37282, 0.16906), (0.16906, 0.37282), (0.07491, 0.63149),
            (0, 0.86841), (0, 1.08849), (0, 1.52866)]
    out = ""
    # Each corner with the way back along the side before it, and on along the one after it.
    for cx, cy, back, on in ((x + w, y, (-1, 0), (0, 1)), (x + w, y + h, (0, -1), (-1, 0)),
                             (x, y + h, (1, 0), (0, -1)), (x, y, (0, 1), (1, 0))):
        def at(a, b):
            return f"{cx + r * (a * back[0] + b * on[0]):.4f} {cy + r * (a * back[1] + b * on[1]):.4f}"
        out += ("L" if out else "M") + at(1.52866, 0)
        for i in range(0, 9, 3):
            out += "C" + " ".join(at(*p) for p in bend[i:i + 3])
    return out + "Z"


def dot(x, y, r) -> str:
    return f"M{x - r} {y}A{r} {r} 0 0 1 {x + r} {y}A{r} {r} 0 0 1 {x - r} {y}Z"


def down(*inks, top=0.5, bottom=19.5) -> Fade:
    return Fade((0, top), (0, bottom), [(i / (len(inks) - 1), ink) for i, ink in enumerate(inks)])


def layer(shape: str, ink, cover=100, holes=False):
    return [path(shape), cover, holes, None, ink]


def tile(edge: Fade, ground: Fade):
    return [layer(smooth(0, 0, 20, 20, 5.2), edge), layer(smooth(0.5, 0.5, 19, 19, 4.7), ground)]


def palette():
    """A painter's palette, whose paints are holes to the rainbow under it."""
    rainbow = [0x18D2F5, 0x2F8CFF, 0x8B5CFF, 0xF04FB4, 0xFF7A45, 0xFFC933]
    lighter = [0x7BE6FB, 0x86BBFF, 0xBDA0FF, 0xF89AD4, 0xFFB08F, 0xFFE08A]
    across = [Fade((1, 2), (19, 18), [(i / 5, ink) for i, ink in enumerate(inks)]) for inks in (lighter, rainbow)]
    plate = ("M10 4.2C6.4 4.2 3.6 6.8 3.6 10.1C3.6 13.4 6.4 15.9 9.7 15.9C10.8 15.9 11.4 15.2 11.4 14.4"
             "C11.4 13.6 10.8 13.2 10.8 12.5C10.8 11.7 11.4 11.3 12.2 11.3H13.9C15.5 11.3 16.5 10.3 16.5 8.9"
             "C16.5 6.1 13.6 4.2 10 4.2Z")
    paints = "".join(dot(*at) for at in ((6.3, 9.9, 1.05), (7.9, 7.2, 1.05), (11, 6.5, 1.05), (13.8, 8.2, 1.05)))
    return tile(*across) + [layer(plate + paints, down(0xFFFFFF, 0xF1F1FA, top=4, bottom=16), holes=True)]


def code():
    """A few lines of code with the caret, on a dark ground."""
    out = tile(down(0x6B7080, 0x2B2D36), down(0x3C404D, 0x16171C))
    for x, y, w, ink in ((3.8, 4.5, 4.4, 0xFF6BA9), (9.4, 4.5, 3.4, 0xF2F3F8), (6.2, 9, 5.6, 0x5CC8FF),
                         (3.8, 13.5, 3.2, 0xFF6BA9), (8.2, 13.5, 4.8, 0x7BE08A)):
        out.append(layer(box(x, y, w, 2, 1), ink))
    return out + [layer(box(13.4, 7.6, 1.4, 4.8, 0.7), 0xFFFFFF)]


def page():
    """A page with a folded corner, and another one behind it."""
    out = tile(down(0x9BD8FF, 0x2E86F5), down(0x4DB8FF, 0x0A66EB))
    out.append(layer(box(4.4, 3.4, 8.6, 11.4, 1.5), 0xFFFFFF, cover=45))
    sheet = "M8 5.3H12.2L15.8 8.9V15.2A1.5 1.5 0 0 1 14.3 16.7H8A1.5 1.5 0 0 1 6.5 15.2V6.8A1.5 1.5 0 0 1 8 5.3Z"
    out.append(layer(sheet, down(0xFFFFFF, 0xE6F1FF, top=5, bottom=17)))
    out.append(layer("M12.2 5.3L15.8 8.9H13.2A1 1 0 0 1 12.2 7.9Z", 0x9CCBFF))
    return out + [layer(box(8.3, y, w, 1.1, 0.55), 0x5AA9FA) for y, w in ((10.6, 5.6), (13, 3.8))]


def command():
    """The sign on the Command key: a square whose sides go on into a loop at each corner."""
    out = tile(down(0xC3C7D0, 0x6D717C), down(0x9A9FAB, 0x5B5F6A))
    low, high, r, half = 8, 12, 2, 0.7
    sign = "".join(box(at - half, low - r, 2 * half, high - low + 2 * r, 0) for at in (low, high))
    sign += "".join(box(low - r, at - half, high - low + 2 * r, 2 * half, 0) for at in (low, high))
    # Three quarters of a ring, from one side around the corner to the other. The open quarter is towards the middle.
    for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        x, y = (low if sx < 0 else high) + sx * r, (low if sy < 0 else high) + sy * r
        inward = degrees(atan2(-sy, -sx))
        (ax, ay), (bx, by) = [(cos(radians(inward + a)), sin(radians(inward + a))) for a in (45, 315)]
        far, near = r + half, r - half
        sign += (f"M{x + far * ax:.4f} {y + far * ay:.4f}A{far} {far} 0 1 1 {x + far * bx:.4f} {y + far * by:.4f}"
                 f"L{x + near * bx:.4f} {y + near * by:.4f}A{near} {near} 0 1 0 {x + near * ax:.4f} {y + near * ay:.4f}Z")
    return out + [layer(sign, 0xFFFFFF)]


ICONS = {"appearance": palette, "editor": code, "files": page, "keys": command}

if __name__ == "__main__":
    text = table("// The tiles of the settings' pages. Made by scripts/page_icons.py. Don't edit it.\n",
                 [outline(f"page.{name}", (GRID, GRID), draw()) for name, draw in ICONS.items()],
                 "__attribute__((constructor)) static void add_shapes(void) "
                 "{ ui_add_outlines(shapes, sizeof shapes / sizeof shapes[0]); }\n")
    OUT.write_text(text.replace('"../ui/mac', '"../../../pkg/ui/mac'))
