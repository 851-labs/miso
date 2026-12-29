#!/usr/bin/env python3
"""Draws the small tiles beside the pages of the settings: pkg/settings/page_icons/shapes.c.

    python3 scripts/page_icons.py

Everything is on a grid of 20, a unit for each point that a tile has in the list. Each tile is a rounded square with a
light edge, and what it shows on top.
"""
from math import atan2, cos, degrees, exp, radians, sin, tau
from pathlib import Path

from outlines import Fade, Mesh, outline, path, table

OUT = Path(__file__).resolve().parent.parent / "pkg/settings/page_icons/shapes.c"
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


def tile(edge, ground):
    return [layer(smooth(0, 0, 20, 20, 5.2), edge), layer(smooth(0.5, 0.5, 19, 19, 4.7), ground)]


def times(matrix, v):
    return [sum(a * b for a, b in zip(row, v)) for row in matrix]


# Oklab, in which a mix of two colors is as vivid as they are: https://bottosson.github.io/posts/oklab/
TO_CONES = ((0.4122214708, 0.5363325363, 0.0514459929), (0.2119034982, 0.6806995451, 0.1073969566),
            (0.0883024619, 0.2817188376, 0.6299787005))
TO_LAB = ((0.2104542553, 0.7936177850, -0.0040720468), (1.9779984951, -2.4285922050, 0.4505937099),
          (0.0259040371, 0.7827717662, -0.8086757660))
FROM_LAB = ((1, 0.3963377774, 0.2158037573), (1, -0.1055613458, -0.0638541728), (1, -0.0894841775, -1.2914855480))
FROM_CONES = ((4.0767416621, -3.3077115913, 0.2309699292), (-1.2684380046, 2.6097574011, -0.3413193965),
              (-0.0041960863, -0.7034186147, 1.7076147010))
TO_P3 = ((0.8224621, 0.1775380, 0), (0.0331941, 0.9668058, 0), (0.0170827, 0.0723974, 0.9105199))


def lab(ink: int):
    parts = [(ink >> shift & 255) / 255 for shift in (16, 8, 0)]
    light = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in parts]
    return times(TO_LAB, [c ** (1 / 3) for c in times(TO_CONES, light)])


def vivid(color, pale) -> int:
    """The most colorful ink of Display P3 with a lightness and hue, up to 1.6 times the color it has. `pale` is how
    much is white."""
    def light(much):
        cones = [c ** 3 for c in times(FROM_LAB, (color[0], color[1] * much, color[2] * much))]
        return times(TO_P3, times(FROM_CONES, cones))
    low, high = 0.0, 1.6
    for _ in range(18):
        middle = (low + high) / 2
        if all(-1e-4 <= c <= 1.0001 for c in light(middle)):
            low = middle
        else:
            high = middle
    out = 0
    for c in light(low):
        c = min(1, max(0, c))
        c = 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
        out = out << 8 | round(255 * (c + (1 - c) * pale))
    return out


def glow(pale=lambda y: 0, side=42) -> Mesh:
    """In Display P3, as every mesh is. Violet, magenta and hot pink that flow into orange. Each color is strong
    around its place, x and y from 0 to 1."""
    places = ((0, 0.05, 0.38, 0xFF1FA8), (0.6, 0, 0.34, 0xFF5A2A), (1, 0.1, 0.32, 0xFFC61A), (1, 0.75, 0.36, 0xFF2A6A),
              (0.55, 1, 0.34, 0xA814FF), (0, 0.9, 0.38, 0x4A22FF))

    def ink(x, y):
        # Two waves bend the ground, so that nothing in it is straight.
        u = x + 0.07 * sin(tau * (0.9 * y + 0.35)) + 0.035 * sin(tau * (0.7 * x + 1.1 * y + 0.7))
        v = y + 0.07 * sin(tau * (0.8 * x + 0.65)) + 0.035 * cos(tau * (0.8 * y - x + 0.35))
        parts = [(exp(-((u - px) ** 2 + (v - py) ** 2) / reach ** 2) + 1e-7, lab(c)) for px, py, reach, c in places]
        whole = sum(much for much, _ in parts)
        return vivid([sum(much * c[i] for much, c in parts) / whole for i in range(3)], pale(y))
    at = [(i - 0.5) / (side - 2) for i in range(side)]
    return Mesh([[ink(x, y) for x in at] for y in at])


def palette():
    """A painter's palette on a glow of colors, which its holes show too."""
    plate = ("M10 4.664C6.688 4.664 4.112 7.056 4.112 10.092C4.112 13.128 6.688 15.428 9.724 15.428"
             "C10.736 15.428 11.288 14.784 11.288 14.048C11.288 13.312 10.736 12.944 10.736 12.3"
             "C10.736 11.564 11.288 11.196 12.024 11.196H13.588C15.06 11.196 15.98 10.276 15.98 8.988"
             "C15.98 6.412 13.312 4.664 10 4.664Z")
    holes = "".join(dot(x, y, 0.97) for x, y in ((6.6, 9.91), (8.07, 7.42), (10.92, 6.78), (13.5, 8.34)))
    edge = glow(pale=lambda y: 0.38 - 0.32 * min(1, max(0, y)))
    return tile(edge, glow()) + [layer(plate + holes, down(0xFFFFFF, 0xF1F1FA, top=4, bottom=16), holes=True)]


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


def bubble():
    """What somebody says, with three dots for what is still to come."""
    out = tile(down(0x9DF0A8, 0x1FAE4B), down(0x5FE07A, 0x12A344))
    # The tail is under the left end, and turns the same way as the rest.
    tail = "M5.6 11.6H9.4C9 14 7.2 15.9 4.9 16.3C5.6 15.2 5.9 13.6 5.6 11.6Z"
    out.append(layer(box(3.6, 4.4, 12.8, 9.4, 4.4) + tail, down(0xFFFFFF, 0xEAFBEF, top=4, bottom=16)))
    return out + [layer(dot(x, 9.1, 0.95), 0x2DB957) for x in (7, 10, 13)]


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


def arrow():
    """An arrow that comes down into a tray."""
    out = tile(down(0xFFD08A, 0xF07A16), down(0xFFB14A, 0xEE6A0A))
    head = "M10 12.9L6.1 9A0.85 0.85 0 0 1 6.7 7.55H9V4.6A0.7 0.7 0 0 1 9.7 3.9H10.3A0.7 0.7 0 0 1 11 4.6V7.55H13.3"
    head += "A0.85 0.85 0 0 1 13.9 9Z"
    return out + [layer(head, down(0xFFFFFF, 0xFFF1E0, top=4, bottom=13)), layer(box(5.2, 14.3, 9.6, 1.5, 0.75), 0xFFFFFF)]


ICONS = {"appearance": palette, "chats": bubble, "editor": code, "files": page, "keys": command, "updates": arrow}

if __name__ == "__main__":
    text = table("// The tiles of the settings' pages. Made by scripts/page_icons.py. Don't edit it.\n",
                 [outline(f"page.{name}", (GRID, GRID), draw()) for name, draw in ICONS.items()],
                 "UI_OUTLINES(shapes);\n")
    OUT.write_text(text.replace('"../ui/mac', '"../../ui/mac'))
