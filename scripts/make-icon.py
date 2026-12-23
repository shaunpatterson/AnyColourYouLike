#!/usr/bin/env python3
"""Draws the layers of App/AppIcon.icon. Run after changing a shape: python3 scripts/make-icon.py

Every stroke is written as a filled outline, which Icon Composer needs for its glass effects.
"""
import json
import math
import pathlib
import subprocess

ICON = pathlib.Path(__file__).resolve().parent.parent / "App" / "AppIcon.icon"
SIZE = 1024
APEX, LEFT, RIGHT = (462, 236), (180, 724), (744, 724)
PICTURE = ICON.parent.parent / "Sources" / "AnyColourUI" / "Resources" / "AboutIcon.png"
ICTOOL = "/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
INKS = {
    "red": (1.00, 0.27, 0.23), "orange": (1.00, 0.62, 0.04), "yellow": (1.00, 0.84, 0.04),
    "green": (0.19, 0.82, 0.35), "blue": (0.04, 0.52, 1.00), "purple": (0.75, 0.35, 0.95),
}


def bezier(points, steps=60):
    """Points along joined cubic curves: a start, then three points per curve."""
    path = [points[0]]
    for i in range(0, len(points) - 1, 3):
        a, b, c, d = points[i : i + 4]
        for step in range(1, steps + 1):
            t, u = step / steps, 1 - step / steps
            path.append(tuple(
                u**3 * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t**3 * d[k] for k in (0, 1)))
    return path


def ribbon(path, start, end):
    """The outline of a stroke whose width grows from start to end, with round ends."""
    left, right = [], []
    for i, (x, y) in enumerate(path):
        (ax, ay), (bx, by) = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
        length = math.hypot(bx - ax, by - ay)
        nx, ny = -(by - ay) / length, (bx - ax) / length
        half = (start + (end - start) * i / (len(path) - 1)) / 2
        left.append((x + nx * half, y + ny * half))
        right.append((x - nx * half, y - ny * half))
    outline = f"M{left[0][0]:.1f} {left[0][1]:.1f}" + "".join(f"L{x:.1f} {y:.1f}" for x, y in left[1:])
    outline += f"A{end / 2} {end / 2} 0 0 0 {right[-1][0]:.1f} {right[-1][1]:.1f}"
    outline += "".join(f"L{x:.1f} {y:.1f}" for x, y in reversed(right[:-1]))
    return outline + f"A{start / 2} {start / 2} 0 0 0 {left[0][0]:.1f} {left[0][1]:.1f}Z"


def rounded(corners, radius):
    """A triangle with rounded corners."""
    parts = []
    for i, corner in enumerate(corners):
        before, after = corners[i - 1], corners[(i + 1) % 3]

        def toward(other):
            length = math.dist(corner, other)
            return tuple(corner[k] + (other[k] - corner[k]) * radius / length for k in (0, 1))

        a, b = toward(before), toward(after)
        parts.append(f"{'L' if parts else 'M'}{a[0]:.1f} {a[1]:.1f}Q{corner[0]} {corner[1]} {b[0]:.1f} {b[1]:.1f}")
    return "".join(parts) + "Z"


def inset(corners, distance):
    """The triangle moved in by the same distance on every side."""
    sides = [math.dist(corners[1], corners[2]), math.dist(corners[0], corners[2]), math.dist(corners[0], corners[1])]
    total = sum(sides)
    centre = [sum(s * c[k] for s, c in zip(sides, corners)) / total for k in (0, 1)]
    (ax, ay), (bx, by), (cx, cy) = corners
    radius = abs((bx - ax) * (cy - ay) - (cx - ax) * (by - ay)) / total
    return [tuple(centre[k] + (c[k] - centre[k]) * (1 - distance / radius) for k in (0, 1)) for c in corners]


def save(name, path, colour=(1, 1, 1), rule="nonzero"):
    rgb = "#" + "".join(f"{round(c * 255):02x}" for c in colour)
    (ICON / "Assets" / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {SIZE} {SIZE}">'
        f'<path fill="{rgb}" fill-rule="{rule}" d="{path}"/></svg>\n')


def layer(name, glass=True, opacity=1.0, tinted=None):
    result = {"image-name": f"{name}.svg", "name": name, "glass": glass, "opacity": opacity}
    if tinted:
        # Tinting goes by brightness, which would all but hide the red and purple bands.
        result["fill-specializations"] = [
            {"appearance": "tinted", "value": {"solid": f"extended-gray:{tinted:.2f},1.00000"}}]
    return result


def group(name, layers, translucency):
    return {
        "name": name, "layers": layers, "specular": True, "shadow": {"kind": "neutral", "opacity": 0.4},
        "translucency": {"enabled": translucency > 0, "value": translucency},
    }


def main():
    (ICON / "Assets").mkdir(parents=True, exist_ok=True)
    for index, (name, colour) in enumerate(INKS.items()):
        y, far = 428 + index * 25, 262 + index * 84
        x = APEX[0] + (y - APEX[1]) * (RIGHT[0] - APEX[0]) / (RIGHT[1] - APEX[1]) - 24
        # Wavy, as drawn by hand, and wide enough at the edge that the bands almost touch.
        save(name, ribbon(bezier([
            (x, y), (x + 90, y - 8 + index * 6), (x + 130, far - 34), (830, far - 6),
            (900, far + 16), (980, far + 10), (1090, far - 40)]), 27, 80), colour)
    save("line", ribbon(bezier([(-60, 640), (60, 560), (170, 610), (330, 496)]), 40, 30))
    save("glass", rounded([APEX, RIGHT, LEFT], 54))
    save("edge", rounded([APEX, RIGHT, LEFT], 54) + rounded(inset([APEX, RIGHT, LEFT], 38), 22), rule="evenodd")
    save("beam", "M352 492L604 418L672 566Z")
    (ICON / "icon.json").write_text(json.dumps({
        "fill": {"linear-gradient": ["srgb:0.13,0.13,0.17,1.0", "srgb:0.02,0.02,0.03,1.0"]},
        # Front to back.
        "groups": [
            group("Prism", [layer("edge")], 0),
            group("Light", [layer("line"), layer("beam", glass=False, opacity=0.35)], 0),
            group("Glass", [layer("glass", opacity=0.16)], 0.5),
            group("Ink", [layer(name, tinted=0.8) for name in INKS], 0),
        ],
        "supported-platforms": {"squares": "shared"},
    }, indent=2) + "\n")
    # The About page and the Mac Dock show the finished icon.
    PICTURE.parent.mkdir(exist_ok=True)
    subprocess.run([
        ICTOOL, ICON, "--export-image", "--output-file", PICTURE, "--platform", "macOS", "--rendition", "Default",
        "--width", "512", "--height", "512", "--scale", "1"], check=True, stdout=subprocess.DEVNULL)


if __name__ == "__main__":
    main()
