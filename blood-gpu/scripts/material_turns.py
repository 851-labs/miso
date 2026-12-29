#!/usr/bin/env python3
"""Draws the folders of Material Icon Theme on their way from closed to open. icons.py runs it, and it runs alone too.

The set has only the two ends, which stay its own drawings. The open one is a single path around the back and the
flap. The closed one is brought into the same form here, with the gap between both still shut: along the upper and
the left edge of the flap. From there each point goes straight to its place in the open drawing. A sign goes along
where the open drawing has it somewhere else, which few do.
"""
import math
import re
from pathlib import Path

from outlines import number

FILES = Path(__file__).resolve().parents[1] / "pkg/material_icons"
# How many steps the way has, with the open folder as the last. `STEPS` in material_icons.blood is the same number.
STEPS = 16
LENGTH = {"M": 2, "L": 2, "C": 6, "Z": 0}
ENTRY = re.compile(r'\{ "material\.(folder[^"]*)", \{ 0, 0, 32, 32 \}, 0, false, "([^"]*)",\s*\(const float\[\]\)\{ '
                   r'([^}]*) \}, NULL, \(const uint8_t\[\]\)\{ ([^}]*) \},\s*\(const uint32_t\[\]\)\{ ([^}]*) \}'
                   r'(?:,\s*\(const UiOutlineFade\[\]\)\{ (.*) \})? \}')


def drawings(table: str) -> dict[str, tuple[list, list[str], list[str], str]]:
    """Of each folder in shapes.c: its layers, how much each covers, their colors and what fades."""
    out = {}
    for name, commands, points, covers, inks, fades in ENTRY.findall(table):
        numbers = iter(float(n) for n in points.split(","))
        layers = [[(c, [next(numbers) for _ in range(LENGTH[c])]) for c in part] for part in commands.split("|")]
        assert next(numbers, None) is None, name
        out[name] = layers, covers.split(","), inks.split(","), fades
    assert len(out) == table.count('"material.folder')
    return out


def commands(shape) -> str:
    return "".join(c for c, _ in shape)


def body(shut, wide, corner=None):
    """The closed folder with the commands of the open one, and the open one, which gets a corner without a radius: its
    own at the lower right, or `corner`."""
    assert (commands(shut), commands(wide)) == ("MLCLCLCLCLCLC", "MLCLLLCLCLCLCLCLLCC")
    foot, inner, end, corner = wide[3][1], wide[4][1], shut[9][1], corner or wide[15][1]
    return ([("M", end), ("L", inner), ("C", inner * 3), ("L", foot), ("L", inner), ("L", end), *shut[10:], *shut[1:9],
             ("L", end), ("C", end * 3), ("C", end * 3)],
            [*wide[:15], ("L", corner), ("C", corner * 3), *wide[16:]])


def body_of_windows(shut, wide):
    """The same for the one folder that is drawn in another way: its open drawing goes around the other way."""
    assert (commands(shut), commands(wide)) == ("MLCCLCLCLCLZ", "MLCLCCLLLCLLLLLC")

    def at(i: int):
        return shut[i][1][-2:]

    def back(i: int):
        p = shut[i][1]
        return "C", p[2:4] + p[:2] + at(i - 1)

    foot, inner, end = wide[11][1], wide[10][1], at(8)
    return ([("M", at(6)), ("L", at(5)), back(5), ("L", at(3)), back(3), back(2), ("L", at(0)), ("L", at(10)),
             ("L", at(9)), back(9), ("L", inner), ("L", foot), ("L", inner), ("L", end), ("L", at(7)), back(7)], wide)


def box(layers) -> tuple[list[float], list[float]]:
    points = [p[i:i + 2] for shape in layers for _, p in shape for i in range(0, len(p), 2)]
    return [min(n) for n in zip(*points)], [max(n) for n in zip(*points)]


def sign(shut, wide):
    """The sign on the closed folder with the commands of the one on the open folder."""
    if [commands(s) for s in shut] == [commands(s) for s in wide]:
        far = max((math.dist(p[i:i + 2], q[i:i + 2]) for s, w in zip(shut, wide) for (_, p), (_, q) in zip(s, w)
                   for i in range(0, len(p), 2)), default=0)
        if far < 1:
            return shut
    # It is the same sign, but its points are at other places along its edge: so the open one, where the closed one is.
    (low, high), (from_low, from_high) = box(shut), box(wide)
    return [[(c, [low[i % 2] + (n - from_low[i % 2]) * (high[i % 2] - low[i % 2]) / (from_high[i % 2] - from_low[i % 2])
                  for i, n in enumerate(p)]) for c, p in s] for s in wide]


def numbers(layers) -> list[float]:
    return [n for shape in layers for _, p in shape for n in p]


def listed(points: list[float]) -> str:
    return ",".join(number(n) for n in points)


def moves(shut, wide) -> list[float]:
    assert [commands(s) for s in shut] == [commands(s) for s in wide]
    return [round(b - a, 3) + 0.0 for a, b in zip(numbers(shut), numbers(wide))]


def write() -> None:
    all_of = drawings((FILES / "shapes.c").read_text())
    # They have the same body but for rounding, other than two.
    plain = body(all_of["folder"][0][0], all_of["folder-open"][0][0])
    arrays, entries = [], []
    for name, (shut, _, closed_inks, closed_fades) in all_of.items():
        icon, light = name.removesuffix(".light"), ".light" if name.endswith(".light") else ""
        if icon.endswith("-open"):
            continue
        wide, covers, inks, fades = all_of[f"{icon}-open{light}"]
        # Those of the closed one are the same but for rounding.
        one, other = ([float(n) for n in re.findall(r"(?<![\w.])\d*\.?\d+(?!\w)", f)] for f in (fades, closed_fades))
        assert len(one) == len(other) and all(abs(a - b) < 0.01 for a, b in zip(one, other)), name
        own = icon in ("folder-windows", "folder-seeders")
        from_body, to_body = plain
        after = wide[1:]
        if icon == "folder-windows":
            from_body, to_body = body_of_windows(shut[0], wide[0])
        elif icon == "folder-seeders":
            # Its body has the leaf cut out, and stops at it when it is open. So the plain one goes under the closed
            # leaf, with its lower right corner behind it in the end.
            from_body, to_body = body(all_of["folder"][0][0], all_of["folder-open"][0][0], [24.1, 26])
            after, covers, inks = shut[1:3], covers[:3], closed_inks[:3]
        if icon == "folder-log":
            # Closed, it has the lines of its page once more under it, in the color of the folder.
            assert len(shut) == len(wide) + 1 and closed_inks[1] == inks[0]
            shut = [shut[0], *shut[2:]]
        before = after if icon == "folder-seeders" else sign(shut[1:], after)
        key = re.sub(r"\W", "_", name)
        points = listed(numbers(before))
        going = moves(before, after)
        body_at, body_by = (listed(numbers([from_body])), listed(moves([from_body], [to_body]))) if own else ("BODY", "BODY_BY")
        # What an array doesn't list is 0.
        by = f"{body_by},{listed(going)}" if any(going) else body_by
        count = len(numbers([from_body])) + len(going)
        arrays.append(f"static const float {key}_at[{count}] = {{ {body_at}{',' if points else ''}{points} }};\n"
                      f"static const float {key}_by[{count}] = {{ {by} }};\n"
                      f"static const uint8_t {key}_covers[] = {{ {','.join(covers)} }};\n"
                      f"static const uint32_t {key}_inks[] = {{ {','.join(inks)} }};\n"
                      + (f"static const UiOutlineFade {key}_fades[] = {{ {fades} }};\n" if fades else ""))
        drawn = "|".join(map(commands, [to_body, *after]))
        entries.append(f'    STEPS("material.{icon}", "{light}", "{drawn}", {key}, {f"{key}_fades" if fades else "NULL"}),\n')
    steps = ", \\\n    ".join(
        ", ".join(f"STEP(name, light, {i}, commands, key, fades)" for i in range(at, min(at + 2, STEPS)))
        for at in range(1, STEPS, 2))
    (FILES / "turns.c").write_text(
        "// The folders of shapes.c on their way from closed to open. Made by scripts/material_turns.py from shapes.c.\n"
        "// Don't edit it. THIRD_PARTY_NOTICES.md has the license.\n"
        '#include "../ui/mac/ui_outlines.h"\n\n'
        "// The body that all but two share: closed, and how far each point goes.\n"
        f"#define BODY {listed(numbers([plain[0]]))}\n#define BODY_BY {listed(moves([plain[0]], [plain[1]]))}\n\n"
        "#define STEP(name, light, n, commands, key, fades) \\\n"
        '    { name "." #n light, { 0, 0, 32, 32 }, 0, false, commands, key##_at, key##_by, key##_covers, key##_inks, \\\n'
        f"      fades, NULL, n / {STEPS}.0f }}\n"
        f"#define STEPS(name, light, commands, key, fades) \\\n    {steps}\n\n"
        + "".join(arrays) + "\nstatic const UiOutline turns[] = {\n" + "".join(entries) + "};\n\nUI_OUTLINES(turns);\n")
    print(f"{len(entries)} folders that open, {(FILES / 'turns.c').stat().st_size // 1024} KB")


if __name__ == "__main__":
    write()
