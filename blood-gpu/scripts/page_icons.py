#!/usr/bin/env python3
"""Draws the small tiles beside the pages of Miso Code's settings: apps/code/page_icons/shapes.c.

    python3 scripts/page_icons.py

Everything is on a grid of 20, a unit for each point that a tile has in the list. Each tile is a rounded square with a
light edge, and what it shows on top.
"""
from math import atan2, cos, degrees, hypot, pi, radians, sin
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


def inside(x, y) -> bool:
    """Whether a point is in a tile. The formula is the one of `corner_edge` in the shaders."""
    reach = 5.2 * 1.528665
    a, b = (max(0.0, (abs(v - 10) - 10 + reach) / reach) for v in (x, y))
    slope = min(a, b) / max(a, b, 1e-9)
    bulge = (((-0.926054 * slope + 3.15601) * slope - 3.64122) * slope + 1.26803) * slope + 0.268531
    return hypot(a, b) < 1 / (1 - slope * slope * min(1, hypot(a, b)) * bulge)


def blob(x, y, r, wobble, turn, points=36) -> str:
    """A drop with a wavy outline around a point of the tile. What would be outside of the tile is cut off."""
    at = []
    for i in range(points):
        angle = 2 * pi * i / points
        far = r * (1 + wobble * sin(2 * angle + turn) + 0.7 * wobble * sin(3 * angle + 1.7 * turn))
        if not inside(x + far * cos(angle), y + far * sin(angle)):
            near = 0.0
            for _ in range(20):
                middle = (near + far) / 2
                if inside(x + middle * cos(angle), y + middle * sin(angle)):
                    near = middle
                else:
                    far = middle
        at.append((x + far * cos(angle), y + far * sin(angle)))
    # Curves from the middle of one side to that of the next, each around the point between them.
    middles = [((a + c) / 2, (b + e) / 2) for (a, b), (c, e) in zip(at, at[1:] + at[:1])]
    out = f"M{middles[-1][0]:.3f} {middles[-1][1]:.3f}"
    return out + "".join(f"Q{a:.3f} {b:.3f} {c:.3f} {e:.3f}" for (a, b), (c, e) in zip(at, middles)) + "Z"


def palette():
    """A painter's palette on large drops of paint, each with a glow in its middle and a shadow on what is under it."""
    out = [layer(smooth(0, 0, 20, 20, 5.2), Fade((3, 0), (17, 20), [(0, 0x5A2BFF), (1, 0xB51BFF)]))]
    drops = [
        # Middle, radius, waves; the fade from one point to another; the glow.
        ((2.6, 3.2, 8.4, 0.14, 0.3), Fade((0, 0), (9, 10), [(0, 0x25EAFF), (1, 0x2A7BFF)]), 0x5CFBFF),
        ((17.4, 17, 9.2, 0.13, 1.2), Fade((9, 9), (20, 20), [(0, 0xFF1F8F), (1, 0xFF6A2B)]), None),
        ((18.6, 18.4, 5.8, 0.16, 2.4), Fade((13, 13), (20, 20), [(0, 0xFFA01F), (1, 0xFFE43A)]), 0xFFF07A),
        ((16.4, 2.4, 4.7, 0.18, 1.7), Fade((13, 0), (20, 7), [(0, 0xFF7AE0), (1, 0xFF2E93)]), 0xFF9AEC),
        ((2.7, 17.1, 4.3, 0.18, 0.2), Fade((0, 13), (7, 20), [(0, 0x2BF5C0), (1, 0x12B5FF)]), 0x7CFFE0),
    ]
    for (x, y, r, wobble, turn), ink, glow in drops:
        out.append(layer(blob(x, y + 0.35, r + 0.25, wobble, turn), 0x1A0060, cover=14))
        out.append(layer(blob(x, y, r, wobble, turn), ink))
        # Fades are straight, so the glow is many thin layers on top of each other.
        out += [layer(blob(x, y, r * (0.92 - 0.8 * i / 15), wobble, turn), glow, cover=9) for i in range(16) if glow]
    out.append(layer(smooth(0, 0, 20, 20, 5.2) + smooth(0.5, 0.5, 19, 19, 4.7), 0xFFFFFF, cover=28, holes=True))
    plate = ("M10 4.664C6.688 4.664 4.112 7.056 4.112 10.092C4.112 13.128 6.688 15.428 9.724 15.428"
             "C10.736 15.428 11.288 14.784 11.288 14.048C11.288 13.312 10.736 12.944 10.736 12.3"
             "C10.736 11.564 11.288 11.196 12.024 11.196H13.588C15.06 11.196 15.98 10.276 15.98 8.988"
             "C15.98 6.412 13.312 4.664 10 4.664Z")
    shadow = [(kind, [v + 0.65 * (i % 2) for i, v in enumerate(at)]) for kind, at in path(plate)]
    out += [[shadow, 24, False, None, 0x2A0070], layer(plate, down(0xFFFFFF, 0xF1F1FA, top=4, bottom=16))]
    paints = ((6.6, 9.91, 0x1FB6FF), (8.07, 7.42, 0x7B4DFF), (10.92, 6.78, 0xFF2E93), (13.5, 8.34, 0xFF9A1F))
    return out + [layer(dot(x, y, 1.03), ink) for x, y, ink in paints]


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
    low, high, r, half = 8.5, 11.5, 1.5, 0.6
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
    return out + [layer(sign, down(0xFFFFFF, 0xF0F1F5, top=5, bottom=15))]


ICONS = {"appearance": palette, "editor": code, "files": page, "keys": command}

if __name__ == "__main__":
    text = table("// The tiles of the settings' pages. Made by scripts/page_icons.py. Don't edit it.\n",
                 [outline(f"page.{name}", (GRID, GRID), draw()) for name, draw in ICONS.items()],
                 "__attribute__((constructor)) static void add_shapes(void) "
                 "{ ui_add_outlines(shapes, sizeof shapes / sizeof shapes[0]); }\n")
    OUT.write_text(text.replace('"../ui/mac', '"../../../pkg/ui/mac'))
