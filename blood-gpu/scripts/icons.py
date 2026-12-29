#!/usr/bin/env python3
"""Turns SVG icons into the outlines that pkg/pierre_icons and pkg/material_icons embed.

Run it after a change to the lists below: python3 scripts/icons.py FOLDER

FOLDER holds the packages of PACKAGES in outlines.py as npm publishes them. Fetch them into a folder outside of the
repository; without them this says from where. They are only read, in memory: nothing is unpacked, installed or run.
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import folder_steps
import material_icons
from outlines import camel, outline, package, path, table, wrapped

ROOT = Path(__file__).resolve().parents[1]
FILES = ROOT / "pkg/pierre_icons"
# Drawings that are taken from the older version. 0.0.13 drew the whale of Docker anew, without its containers.
OLDER = ["docker"]

# What Pierre's set lacks. The drop and the M are ours, in its style and its colors; the lock is from its other set.
RED, CYAN, GRAY = ("#d52c36", "#ff6762"), ("#1ca1c7", "#68cdf2"), ("#84848A", "#adadb1")
SQUIRCLE = "M8 1C2.24 1 1 2.24 1 8s1.24 7 7 7 7-1.24 7-7-1.24-7-7-7"
OWN = {
    "blood": (RED, [(
        "M7.6 1.2a.5.5 0 0 1 .8 0C9.6 2.7 13 7 13 10a5 5 0 0 1-10 0C3 7 6.4 2.7 7.6 1.2Z"
        "M5 10a.5.5 0 0 1 1 0A2 2 0 0 0 8 12a.5.5 0 0 1 0 1A3 3 0 0 1 5 10Z", 100, True)]),
    "metal": (CYAN, [(SQUIRCLE, 20, False), ("M4 11.5V4.5H5.6L8 8.4 10.4 4.5H12V11.5H10.5V7L8.5 10.2H7.5L5.5 7V11.5Z", 100, False)]),
}
# Names and endings that come before Pierre's own.
OWN_NAMES = {
    "file-text-duo": "license licence copying notice authors contributors changelog license.txt license.md license-mit "
    "license-apache",
    "lock": "go.sum package.resolved",
    "bash-duo": "b configure gradlew mvnw makefile justfile pre-commit pre-push commit-msg .profile .envrc .bash_logout "
    ".bash_aliases .zlogin",
    "git": ".git-blame-ignore-revs .gitconfig",
}
OWN_ENDINGS = {
    "blood": "blood", "metal": "metal metal.inc metallib", "lock": "lock",
    "file-text-duo": "toml plist xml entitlements xcconfig strings pdf properties", "image-duo": "heic heif",
    "lang-c": "inc", "file-zip-duo": "dmg zst",
}

# In how many steps a gradient fades, each a layer. More can't be told apart at the size of an icon.
FADE_STEPS = 16


def faded(shape, gradient) -> list[tuple[list[tuple[str, list[float]]], int]]:
    """The layers, each with how much it covers in percent, that make up a shape with a gradient. An outline has none.

    Each layer reaches from the start of the fade to one step less far than the one before. They lie over one another
    instead of side by side, which would show a seam at every step.
    """
    x1, y1, x2, y2 = (float(gradient.get(k)) for k in ("x1", "y1", "x2", "y2"))
    stops = [(float(s.get("offset", 0)), s.get("stop-color"), float(s.get("stop-opacity", 1))) for s in gradient]
    assert [s[::2] for s in stops] == [(0, 1), (1, 0)] and stops[0][1] == stops[1][1], stops
    assert gradient.get("gradientUnits") == "userSpaceOnUse"
    along = (x2 - x1) ** 2 + (y2 - y1) ** 2
    corners = []
    for command, p in shape:
        if command == "C":
            x, y = corners[-1]
            for i in range(1, 9):
                t, u = i / 8, 1 - i / 8
                corners.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d
                                     for a, b, c, d in ((x, p[0], p[2], p[4]), (y, p[1], p[3], p[5]))))
        elif command != "Z":
            assert command == "L" or not corners, "one closed path"
            corners.append(tuple(p))

    def far(p) -> float:
        return ((p[0] - x1) * (x2 - x1) + (p[1] - y1) * (y2 - y1)) / along

    out, shows = [], 1.0
    for step in range(FADE_STEPS, 0, -1):
        end, cut = step / FADE_STEPS, []
        for p, q in zip(corners, corners[1:] + corners[:1]):
            a, b = far(p) - end, far(q) - end
            if a <= 0:
                cut.append(p)
            if a * b < 0:
                cut.append((p[0] + (q[0] - p[0]) * a / (a - b), p[1] + (q[1] - p[1]) * a / (a - b)))
        # What is still missing in the middle of this step, after the layers that reach farther.
        cover = round((1 - (end - 0.5 / FADE_STEPS) / shows) * 100)
        shows *= 1 - cover / 100
        out.append(([("M" if i == 0 else "L", list(p)) for i, p in enumerate(cut)] + [("Z", [])], cover))
    return out


def layers(svg: str):
    """The box of an icon, and of each layer: its path, how much it covers, its fill rule, its color and its class."""
    root = ET.fromstring(svg)
    left, top, w, h = map(float, root.get("viewBox").split())
    assert (left, top) == (0, 0)
    out = []

    def walk(node, cover):
        tag = node.tag.split("}")[-1]
        if tag in ("defs", "style", "clipPath"):
            return
        assert tag in ("svg", "g", "path", "circle") and not node.get("transform") and not node.get("stroke"), tag
        cover *= float(node.get("opacity", 1))
        if tag == "circle":
            x, y, r = (float(node.get(k)) for k in ("cx", "cy", "r"))
            d = f"M{x - r} {y}A{r} {r} 0 0 1 {x + r} {y}A{r} {r} 0 0 1 {x - r} {y}Z"
        else:
            d = node.get("d")
        if tag in ("path", "circle"):
            fill = node.get("fill")
            if fill.startswith("url("):
                assert cover == 1
                gradient = next(n for n in root.iter() if n.get("id") == fill[5:-1])
                out.extend([shape, part, False, None, None] for shape, part in faded(path(d), gradient))
            else:
                out.append([path(d), round(cover * 100), node.get("fill-rule") == "evenodd", fill, node.get("class")])
        for child in node:
            walk(child, cover)

    walk(root, 1.0)
    return (w, h), out


def slug(icon: str) -> str:
    return re.sub(r"^lang-|-duo$|-2$", "", re.sub(r"-duo$", "", icon))


def shades(light: str, dark: str) -> str:
    return f"kit.Shades {{ light: 0x{light[1:].lower()}, dark: 0x{dark[1:].lower()} }}"


def files(pierre: dict[str, str], other: dict[str, str]) -> None:
    theme = json.loads(pierre["icons/theme-complete.json"])
    # The two that Pierre doesn't list by a file: those of folders come with it.
    icons = [i for i in theme["iconDefinitions"] if not i.endswith("_light")]
    entries, facts, drawn = [], {}, {}
    for icon in icons:
        dark, light = (pierre["icons/" + theme["iconDefinitions"][i]["iconPath"][2:]] for i in (icon, icon + "_light"))
        box, parts = layers(dark)
        _, pale = layers(light)
        name = slug(icon)
        entries.append(outline(f"pierre.{name}", box, parts))
        ink = [next(p[3] for p in reversed(one) if p[3]) for one in (pale, parts)]
        under = [re.search(r"\.bg\{fill:(#\w+)\}", svg) for svg in (light, dark)]
        if under[0]:
            back, front = ([p for p in parts if (p[4] == "bg") == b] for b in (True, False))
            assert parts == back + front, icon
            entries += [outline(f"pierre.{name}.back", box, back), outline(f"pierre.{name}.front", box, front)]
        facts[icon] = (name, ink, [m[1] for m in under] if under[0] else None)
        drawn[name] = parts
    entries += folder_steps.steps("pierre.folder", box, drawn["folder"], drawn["folder-open"])
    for icon, (ink, parts) in OWN.items():
        entries.append(outline(f"pierre.{icon}", (16, 16), [[path(d), cover, holes] for d, cover, holes in parts]))
        facts[icon] = (icon, ink, None)
    box, parts = layers(other["svg/IconLock.svg"])
    entries.append(outline("pierre.lock", box, parts))
    facts["lock"] = ("lock", GRAY, None)

    names, endings = {}, {}
    for icon, words in OWN_NAMES.items():
        names |= {w: icon for w in words.split()}
    for icon, words in OWN_ENDINGS.items():
        endings |= {w: icon for w in words.split()}
    # No file of ours differs from another only by its capitals.
    for mine, theirs in ((names, theme["fileNames"]), (endings, theme["fileExtensions"])):
        for word, icon in theirs.items():
            mine.setdefault(word.lower(), icon)
    lookups = []
    for title, what, words in (("by_name", "a whole name", names), ("by_ending", "what follows a dot", endings)):
        by_icon: dict[str, list[str]] = {}
        for word, icon in words.items():
            by_icon.setdefault(icon, []).append(f'"{word}"')
        rows = []
        for icon, found in by_icon.items():
            lines, end = ["        " + found[0]], f" => .Some(.{camel(facts[icon][0])})\n"
            for word in found[1:]:
                if len(lines[-1]) + len(word) + len(end) > 116:
                    # A line of a pattern starts with its bar.
                    lines.append("       ")
                lines[-1] += " | " + word
            rows.append("\n".join(lines) + end)
        lookups.append(f"/// The icon for {what}, in lowercase.\nfn {title}(low: str) -> Option<Icon> {{\n    match low {{\n"
                       + "".join(rows) + "        _ => .None\n    }\n}\n")
    cases = wrapped([camel(f[0]) for f in facts.values()], "    ", ", ")
    rows = "".join(
        f'        .{camel(name)} => Facts {{'
        + (f'\n            name: "{name}", ink: {shades(*ink)}\n            under: .Some({shades(*under)})\n        }}\n'
           if under else f' name: "{name}", ink: {shades(*ink)} }}\n')
        for name, ink, under in facts.values())
    (FILES / "shapes.c").write_text(table(
        "// Icons for files and folders, as symbols that the engine draws. Made by scripts/icons.py from Pierre's\n"
        "// vscode-icons 0.0.14, Docker's from 0.0.12, with three more. Don't edit it. THIRD_PARTY_NOTICES.md has the license.\n", entries,
        "__attribute__((constructor)) static void add_shapes(void) "
        "{ ui_add_outlines(shapes, sizeof shapes / sizeof shapes[0]); }\n"))
    (FILES / "catalog.blood").write_text(
        "/// Made by scripts/icons.py from Pierre's vscode-icons 0.0.14. Don't edit it.\nnamespace pierre_icons\n\n"
        f"@derive(Copy, Eq, Show, std.Variants)\npub enum Icon {{\n{cases}\n}}\n\n"
        "/// What an icon is called, its color, and that of its other layer if it has two.\n"
        "struct Facts { name: str, ink: kit.Shades, under: Option<kit.Shades> = .None }\n"
        f"fn Icon.facts(i: Icon) -> Facts {{\n    match i {{\n{rows}    }}\n}}\n\n" + "\n".join(lookups))
    print(f"{len(facts)} of Pierre's icons, {(FILES / 'shapes.c').stat().st_size // 1024} KB")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    folder = Path(sys.argv[1])
    ours, older, other = (package(folder, name) for name in (
        "vscode-icons-0.0.14.tgz", "vscode-icons-0.0.12.tgz", "icons-0.9.0.tgz"))
    for icon in OLDER:
        for look in ("", "-light", "-color", "-color-light"):
            svg = f"icons/{icon}{look}.svg"
            assert svg in ours
            ours[svg] = older[svg]
    files(ours, other)
    material_icons.write(package(folder, "material-icon-theme-5.27.0.tgz"))


if __name__ == "__main__":
    main()
