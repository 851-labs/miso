"""Draws Pierre's folder on its way from closed to open, for scripts/icons.py.

His set has only the two ends. In between the flap leans over from one to the other, point by point, and the back
grows out from under it with the same gap all along. The ends stay his own drawings.
"""
import math

from outlines import outline

# How many steps the way has, with the open folder as the last. Each moves an edge by less than a quarter of a pixel
# on a Retina display. `STEPS` in pkg/pierre_icons/pierre_icons.blood is the same number.
STEPS = 16


def mix(a, b, t: float) -> list[float]:
    return [x + (y - x) * t for x, y in zip(a, b)]


def halves(p, q, r, s, t: float = 0.5):
    """The two parts of a curve that is cut at `t`, each without its first point."""
    a, b, c = mix(p, q, t), mix(q, r, t), mix(r, s, t)
    d, e = mix(a, b, t), mix(b, c, t)
    m = mix(d, e, t)
    return a + d + m, e + c + list(s)


def shut_flap(front):
    """The closed flap with a corner at each end of its upper edge, as the open one has, but without a radius."""
    assert "".join(c for c, _ in front) == "MCLCLLZ"
    low, right, bottom, left, top, end = (p for _, p in front[:6])
    first, second = halves(bottom, left[:2], left[2:4], left[4:])
    return [("M", end), ("C", end * 3), ("C", end * 3), ("L", low), ("C", right), ("L", bottom),
            ("C", first), ("C", second), ("L", top), ("C", top * 3), ("Z", [])]


def rim(flap) -> list[tuple[str, list[float]]]:
    """The edge of the back along the flap, one unit away from it, as far as the left side of the grid."""
    foot, top, corner = flap[7][1][4:], flap[8][1], flap[9][1]
    long = math.dist(foot, top)
    along = [(b - a) / long for a, b in zip(foot, top)]
    round_off = 4 / 3 * math.tan(math.acos(along[0]) / 4)
    start = [corner[4], corner[5] - 1]
    end = [top[0] + along[1], top[1] - along[0]]
    reach = math.dist(top, corner[:2]) + round_off
    second = [end[0] + along[0] * reach, end[1] + along[1] * reach]
    first = [start[0] - math.dist(corner[2:4], corner[4:]) - round_off, start[1]]
    if end[0] >= 0:
        return [("L", start), ("C", first + second + end), ("L", [0, end[1] - along[1] / along[0] * end[0]])]
    # The corner itself reaches the side.
    near, far = 0.0, 1.0
    for _ in range(40):
        at = (near + far) / 2
        near, far = (at, far) if halves(start, first, second, end, at)[0][4] > 0 else (near, at)
    return [("L", start), ("C", halves(start, first, second, end, near)[0])]


def steps(name: str, box, shut, wide) -> list[str]:
    """The drawings between the layers of the closed folder and those of the open one: "NAME.1", "NAME.2" and so on."""
    # As the table has them.
    (front, back), (to, behind) = ([[(c, [round(n, 3) for n in p]) for c, p in part[0]] for part in one]
                                   for one in (shut, wide))
    flap = shut_flap(front)
    assert [c for c, _ in flap] == [c for c, _ in to]
    # Both backs are the same but for the edge along the flap.
    assert back[:6] == behind[:6] and back[-3:] == behind[-3:] and len(back) == 10 and len(behind) == 12
    out = []
    for i in range(1, STEPS):
        now = [(c, mix(a, b, i / STEPS)) for (c, a), (_, b) in zip(flap, to)]
        drawn = [now, back[:6] + rim(now) + back[-3:]]
        out.append(outline(f"{name}.{i}", box, [[d, *part[1:3]] for d, part in zip(drawn, shut)]))
    return out
