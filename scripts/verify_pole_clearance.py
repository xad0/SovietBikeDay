"""Check that no generated power pole stands on a road or inside its carved bed.

Re-runs the placement rules of src/server/World/PowerLines.luau against the road centrelines in
src/shared/World/RoadNetworkData.luau, reading POLE_OFFSET, KEEP_CLEAR, SPACING and ROADS from the
Luau file so the two cannot drift apart. Exit code 1 means a pole is too close to a road.

Roads are drawn `width` wide and cut into the terrain 4 studs wider on each side (RoadGenerator),
so a pole must be at least CARVE studs from the nearest road edge.
"""

from pathlib import Path
import math
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
CARVE = 4.0
CELL = 32


def read_roads():
    text = (ROOT / "src/shared/World/RoadNetworkData.luau").read_text(encoding="utf-8")
    roads = {}
    for match in re.finditer(r'\["(R\d+)"\] = \{(.*?)\n    \},', text, re.S):
        body = match.group(2)
        width = float(re.search(r"width = ([\d.]+)", body).group(1))
        points = [tuple(map(float, p)) for p in re.findall(r"Vector3\.new\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)", body)]
        roads[match.group(1)] = (width, points)
    return roads


def read_settings():
    text = (ROOT / "src/server/World/PowerLines.luau").read_text(encoding="utf-8")
    number = lambda name: float(re.search(rf"local {name} = ([\d.]+)", text).group(1))
    listed = re.search(r"local ROADS = \{([^}]*)\}", text).group(1)
    return number("SPACING"), number("POLE_OFFSET"), number("KEEP_CLEAR"), re.findall(r'"(R\d+)"', listed)


def catmull(p0, p1, p2, p3, t):
    return tuple(
        0.5 * (2 * p1[i] + (-p0[i] + p2[i]) * t + (2 * p0[i] - 5 * p1[i] + 4 * p2[i] - p3[i]) * t * t
               + (-p0[i] + 3 * p1[i] - 3 * p2[i] + p3[i]) * t ** 3)
        for i in range(3)
    )


def tangent(p0, p1, p2, p3, t):
    v = tuple(
        0.5 * ((-p0[i] + p2[i]) + 2 * (2 * p0[i] - 5 * p1[i] + 4 * p2[i] - p3[i]) * t
               + 3 * (-p0[i] + 3 * p1[i] - 3 * p2[i] + p3[i]) * t * t)
        for i in range(3)
    )
    length = math.sqrt(sum(c * c for c in v))
    return tuple(c / length for c in v) if length > 1e-4 else tuple(p2[i] - p1[i] for i in range(3))


def evaluate(points, segment, t):
    count = len(points)
    p1, p2 = points[segment - 1], points[segment]
    p0 = points[segment - 2] if segment > 1 else tuple(2 * p1[i] - p2[i] for i in range(3))
    p3 = points[segment + 1] if segment + 2 <= count else tuple(2 * p2[i] - p1[i] for i in range(3))
    return catmull(p0, p1, p2, p3, t), tangent(p0, p1, p2, p3, t)


def main() -> int:
    roads = read_roads()
    spacing, offset, keep_clear, listed = read_settings()

    cells = {}
    dense = {}
    for rid, (width, points) in roads.items():
        dense[rid] = []
        for segment in range(1, len(points)):
            steps = math.ceil(math.dist(points[segment - 1], points[segment]) / 4)
            for step in range(steps + 1):
                p = evaluate(points, segment, step / steps)[0]
                cells.setdefault((math.floor(p[0] / CELL), math.floor(p[2] / CELL)), []).append((p[0], p[2], width / 2 + keep_clear))
            for step in range(201):
                dense[rid].append(evaluate(points, segment, step / 200)[0])

    def clear(x, z):
        cx, cz = math.floor(x / CELL), math.floor(z / CELL)
        for i in range(cx - 1, cx + 2):
            for j in range(cz - 1, cz + 2):
                for sx, sz, limit in cells.get((i, j), []):
                    if (sx - x) ** 2 + (sz - z) ** 2 < limit ** 2:
                        return False
        return True

    def edge_gap(x, z):
        best = (1e9, "")
        for rid, samples in dense.items():
            gap = min(math.hypot(x - p[0], z - p[2]) for p in samples) - roads[rid][0] / 2
            best = min(best, (gap, rid))
        return best

    poles = []
    for rid in listed:
        width, points = roads[rid]
        travelled, last = spacing, None
        for segment in range(1, len(points)):
            steps = math.ceil(math.dist(points[segment - 1], points[segment]) / 6)
            for step in range(steps):
                p, t = evaluate(points, segment, step / steps)
                if last:
                    travelled += math.dist(p, last)
                last = p
                if travelled < spacing:
                    continue
                flat = math.hypot(t[0], t[2])
                ax, az = -t[2] / flat, t[0] / flat
                x, z = p[0] + ax * (width / 2 + offset), p[2] + az * (width / 2 + offset)
                if not clear(x, z):
                    continue
                travelled = 0
                poles.append((rid, x, z))

    gaps = sorted((edge_gap(x, z)[0], rid, round(x), round(z)) for rid, x, z in poles)
    inside = [g for g in gaps if g[0] < CARVE]
    print(f"{len(poles)} poles on {len(listed)} roads; POLE_OFFSET={offset:g}, KEEP_CLEAR={keep_clear:g}")
    print(f"closest pole to any road edge: {gaps[0][0]:.1f} studs (pole of {gaps[0][1]} at {gaps[0][2]}, {gaps[0][3]})")
    if inside:
        print(f"FAIL: {len(inside)} poles inside the carved road bed (under {CARVE:g} studs from an edge)")
        for gap, rid, x, z in inside[:10]:
            print(f"  {gap:.1f} studs, pole of {rid} at ({x}, {z})")
        return 1
    print("OK: every pole stands clear of the roads and their carved beds")
    return 0


if __name__ == "__main__":
    sys.exit(main())
