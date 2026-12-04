"""Check surveyed settlement building footprints against plots and road centerlines."""

from pathlib import Path
import math
import re
import struct
import sys
import zlib

ROOT = Path(__file__).resolve().parents[1]


def axes(yaw_degrees: float) -> tuple[tuple[float, float], tuple[float, float]]:
    yaw = math.radians(yaw_degrees)
    return (math.cos(yaw), -math.sin(yaw)), (math.sin(yaw), math.cos(yaw))


def overlaps(a_center, a_axes, a_half, b_center, b_axes, b_half) -> bool:
    delta = (b_center[0] - a_center[0], b_center[1] - a_center[1])
    for axis in (*a_axes, *b_axes):
        distance = abs(delta[0] * axis[0] + delta[1] * axis[1])
        radius_a = sum(a_half[i] * abs(a_axes[i][0] * axis[0] + a_axes[i][1] * axis[1]) for i in range(2))
        radius_b = sum(b_half[i] * abs(b_axes[i][0] * axis[0] + b_axes[i][1] * axis[1]) for i in range(2))
        if distance >= radius_a + radius_b:
            return False
    return True


def point_to_segment_distance(point, start, end) -> float:
    dx, dz = end[0] - start[0], end[1] - start[1]
    length_squared = dx * dx + dz * dz
    if length_squared == 0:
        return math.hypot(point[0] - start[0], point[1] - start[1])
    t = max(0.0, min(1.0, ((point[0] - start[0]) * dx + (point[1] - start[1]) * dz) / length_squared))
    return math.hypot(point[0] - (start[0] + t * dx), point[1] - (start[1] + t * dz))


def point_inside_plot(point, center, plot_axes, half_size) -> bool:
    delta = (point[0] - center[0], point[1] - center[1])
    return all(abs(delta[0] * axis[0] + delta[1] * axis[1]) <= half_size[index] for index, axis in enumerate(plot_axes))


def sample_road(points: list[tuple[float, float]], samples_per_segment: int = 8) -> list[tuple[float, float]]:
    sampled = []
    for index in range(len(points) - 1):
        p1, p2 = points[index], points[index + 1]
        p0 = points[index - 1] if index > 0 else (p1[0] * 2 - p2[0], p1[1] * 2 - p2[1])
        p3 = points[index + 2] if index + 2 < len(points) else (p2[0] * 2 - p1[0], p2[1] * 2 - p1[1])
        for sample in range(samples_per_segment):
            t = sample / samples_per_segment
            t2, t3 = t * t, t * t * t
            value = []
            for axis in range(2):
                value.append(0.5 * (
                    2 * p1[axis]
                    + (-p0[axis] + p2[axis]) * t
                    + (2 * p0[axis] - 5 * p1[axis] + 4 * p2[axis] - p3[axis]) * t2
                    + (-p0[axis] + 3 * p1[axis] - 3 * p2[axis] + p3[axis]) * t3
                ))
            sampled.append((value[0], value[1]))
    sampled.append(points[-1])
    return sampled


def read_heightmap(path: Path) -> tuple[int, int, list[bytes]]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("heightmap is not a PNG")
    width = height = bit_depth = color_type = 0
    compressed = bytearray()
    offset = 8
    while offset < len(data):
        length = struct.unpack(">I", data[offset:offset + 4])[0]
        kind = data[offset + 4:offset + 8]
        payload = data[offset + 8:offset + 8 + length]
        if kind == b"IHDR":
            width, height, bit_depth, color_type, _, _, _ = struct.unpack(">IIBBBBB", payload)
        elif kind == b"IDAT":
            compressed.extend(payload)
        elif kind == b"IEND":
            break
        offset += length + 12
    if bit_depth != 8 or color_type != 0:
        raise ValueError(f"expected 8-bit grayscale PNG, got depth {bit_depth}, type {color_type}")
    decoded = zlib.decompress(compressed)
    stride = width
    previous = bytearray(stride)
    rows = []
    offset = 0
    for _ in range(height):
        filter_type = decoded[offset]
        row = bytearray(decoded[offset + 1:offset + 1 + stride])
        offset += stride + 1
        for index in range(stride):
            left = row[index - 1] if index else 0
            above = previous[index]
            upper_left = previous[index - 1] if index else 0
            if filter_type == 1:
                row[index] = (row[index] + left) & 255
            elif filter_type == 2:
                row[index] = (row[index] + above) & 255
            elif filter_type == 3:
                row[index] = (row[index] + (left + above) // 2) & 255
            elif filter_type == 4:
                predictor = left + above - upper_left
                distances = (abs(predictor - left), abs(predictor - above), abs(predictor - upper_left))
                paeth = left if distances[0] <= distances[1] and distances[0] <= distances[2] else (
                    above if distances[1] <= distances[2] else upper_left
                )
                row[index] = (row[index] + paeth) & 255
            elif filter_type != 0:
                raise ValueError(f"unsupported PNG filter {filter_type}")
        rows.append(bytes(row))
        previous = row
    return width, height, rows


def run() -> int:
    catalog_text = (ROOT / "src/shared/Environment/BuildingCatalog.luau").read_text(encoding="utf-8")
    layout_text = (ROOT / "src/shared/Environment/SettlementLayout.luau").read_text(encoding="utf-8")
    roads_text = (ROOT / "src/shared/World/RoadNetworkData.luau").read_text(encoding="utf-8")
    spawn_text = (ROOT / "src/server/World/PlayerSpawnManager.luau").read_text(encoding="utf-8")

    sizes = {}
    for match in re.finditer(
        r"(?m)^\s{4}(\w+)\s*=\s*\{.*?boundingSize\s*=\s*Vector3\.new\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)",
        catalog_text, re.S,
    ):
        sizes[match.group(1)] = (float(match.group(2)), float(match.group(4)))

    plots = []
    for match in re.finditer(
        r'plotId\s*=\s*"([^"]+)".*?buildingKind\s*=\s*"([^"]+)".*?roadId\s*=\s*"([^"]+)".*?position\s*=\s*Vector3\.new\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\).*?rotationYDeg\s*=\s*([-\d.]+)',
        layout_text, re.S,
    ):
        plot_id, kind, road_id, x, _, z, yaw = match.groups()
        plots.append((plot_id, kind, road_id, (float(x), float(z)), float(yaw)))

    roads = []
    road_waypoints = {}
    road_pattern = re.compile(r'^\s{4}\["(R\d+)"\]\s*=\s*\{(.*?)(?=^\s{4}\["R\d+"\]\s*=|^\s{0,4}\},?\s*$)', re.M | re.S)
    for match in road_pattern.finditer(roads_text):
        road_id, body = match.groups()
        width_match = re.search(r"width\s*=\s*([-\d.]+)", body)
        points_body = re.search(r"points\s*=\s*\{(.*?)\n\s{8}\}", body, re.S)
        if not width_match or not points_body:
            continue
        points = [(float(x), float(z)) for x, _, z in re.findall(
            r"Vector3\.new\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)", points_body.group(1)
        )]
        road_waypoints[road_id] = points
        roads.append((road_id, float(width_match.group(1)), sample_road(points)))

    failures = []
    if len(plots) != 20:
        failures.append(f"expected 20 plots, parsed {len(plots)}")
    if len(roads) != 15:
        failures.append(f"expected 15 roads, parsed {len(roads)}")
    for plot in plots:
        if plot[1] not in sizes:
            failures.append(f"{plot[0]} references unknown size for {plot[1]}")

    roads_by_id = {road_id: (width, points) for road_id, width, points in roads}
    for plot_id, _, road_id, center, yaw in plots:
        if road_id not in roads_by_id:
            failures.append(f"{plot_id} references unknown road {road_id}")
            continue
        nearest = None
        nearest_distance = float("inf")
        for start, end in zip(roads_by_id[road_id][1], roads_by_id[road_id][1][1:]):
            dx, dz = end[0] - start[0], end[1] - start[1]
            length_squared = dx * dx + dz * dz
            t = max(0.0, min(1.0, ((center[0] - start[0]) * dx + (center[1] - start[1]) * dz) / length_squared))
            point = (start[0] + t * dx, start[1] + t * dz)
            distance = math.hypot(point[0] - center[0], point[1] - center[1])
            if distance < nearest_distance:
                nearest, nearest_distance = point, distance
        toward_road = (nearest[0] - center[0], nearest[1] - center[1])
        front = (-math.sin(math.radians(yaw)), -math.cos(math.radians(yaw)))
        dot = (front[0] * toward_road[0] + front[1] * toward_road[1]) / nearest_distance
        if dot < math.cos(math.radians(45)):
            failures.append(f"{plot_id} entrance faces away from assigned road {road_id} (alignment {dot:.2f})")

    for index, first in enumerate(plots):
        if first[1] not in sizes:
            continue
        first_axes = axes(first[4])
        first_half = (sizes[first[1]][0] / 2, sizes[first[1]][1] / 2)
        for second in plots[index + 1:]:
            if second[1] not in sizes:
                continue
            second_axes = axes(second[4])
            second_half = (sizes[second[1]][0] / 2, sizes[second[1]][1] / 2)
            if overlaps(first[3], first_axes, first_half, second[3], second_axes, second_half):
                failures.append(f"building footprints overlap: {first[0]} and {second[0]}")

        for road_id, road_width, points in roads:
            for start, end in zip(points, points[1:]):
                dx, dz = end[0] - start[0], end[1] - start[1]
                length = math.hypot(dx, dz)
                if length == 0:
                    continue
                direction = (dx / length, dz / length)
                road_axes = (direction, (-direction[1], direction[0]))
                center = ((start[0] + end[0]) / 2, (start[1] + end[1]) / 2)
                if overlaps(first[3], first_axes, first_half, center, road_axes, (length / 2, road_width / 2)):
                    failures.append(f"{first[0]} intersects {road_id} segment")
                    break

    height_width, height_height, height_rows = read_heightmap(ROOT / "assets/Reference/Pamiske_Map_v0.3/Pamiske_Heightmap_2560.png")
    max_foundation_relief = (0.0, "")
    for plot_id, kind, _, center, yaw in plots:
        if kind not in sizes:
            continue
        plot_axes = axes(yaw)
        half_x, half_z = sizes[kind][0] * 0.45, sizes[kind][1] * 0.45
        local_samples = ((0, 0), (-half_x, -half_z), (-half_x, half_z), (half_x, -half_z), (half_x, half_z))
        heights = []
        for local_x, local_z in local_samples:
            world_x = center[0] + plot_axes[0][0] * local_x + plot_axes[1][0] * local_z
            world_z = center[1] + plot_axes[0][1] * local_x + plot_axes[1][1] * local_z
            pixel_x = round((world_x + 5120) / 4)
            pixel_z = round((5120 - world_z) / 4)
            if not (0 <= pixel_x < height_width and 0 <= pixel_z < height_height):
                failures.append(f"{plot_id} foundation sample falls outside the imported heightmap")
                continue
            heights.append(60 + height_rows[pixel_z][pixel_x] / 255 * 144)
        relief = max(heights) - min(heights)
        if relief > max_foundation_relief[0]:
            max_foundation_relief = (relief, plot_id)
        if relief > 5:
            failures.append(f"{plot_id} footprint spans {relief:.1f} studs of heightmap relief; plot needs grading")

    road_id_match = re.search(r'local ROAD_ID = "(R\d+)"', spawn_text)
    waypoint_match = re.search(r"local ROAD_POINT_INDEX = (\d+)", spawn_text)
    offset_match = re.search(r"local SPAWN_OFFSET_STUDS = ([\d.]+)", spawn_text)
    vehicle_offset_match = re.search(r"local parkedPosition = position \+ roadside \* ([\d.]+)", spawn_text)
    if not all((road_id_match, waypoint_match, offset_match, vehicle_offset_match)):
        failures.append("could not parse surveyed player and vehicle spawn configuration")
    else:
        road_id = road_id_match.group(1)
        waypoints = road_waypoints.get(road_id, [])
        point_index = int(waypoint_match.group(1)) - 1
        if point_index + 1 >= len(waypoints):
            failures.append(f"spawn references missing road segment {road_id}[{point_index + 1}]")
        else:
            start, end = waypoints[point_index:point_index + 2]
            dx, dz = end[0] - start[0], end[1] - start[1]
            length = math.hypot(dx, dz)
            roadside = (-dz / length, dx / length)
            player_offset = float(offset_match.group(1))
            vehicle_offset = player_offset + float(vehicle_offset_match.group(1))
            player_position = (start[0] + roadside[0] * player_offset, start[1] + roadside[1] * player_offset)
            vehicle_position = (start[0] + roadside[0] * vehicle_offset, start[1] + roadside[1] * vehicle_offset)
            sampled_road = roads_by_id[road_id][1]
            road_width = roads_by_id[road_id][0]
            for label, position in (("player", player_position), ("vehicle", vehicle_position)):
                distance = min(point_to_segment_distance(position, a, b) for a, b in zip(sampled_road, sampled_road[1:]))
                if distance <= road_width / 2:
                    failures.append(f"{label} spawn overlaps the {road_id} paved carriageway ({distance:.1f} studs from centerline)")
                if distance > 64:
                    failures.append(f"{label} spawn is too far from {road_id} for roadside access ({distance:.1f} studs from centerline)")
                for plot_id, kind, _, center, yaw in plots:
                    if kind in sizes and point_inside_plot(position, center, axes(yaw), (sizes[kind][0] / 2, sizes[kind][1] / 2)):
                        failures.append(f"{label} spawn is inside building footprint {plot_id}")
            if "findGroundY(position)" not in spawn_text or "findGroundY(parkedPosition)" not in spawn_text:
                failures.append("player and vehicle spawn must each raycast their own terrain height")
            if "TerrainFallbackPlatform" in spawn_text or "groundY = surveyedGroundY" in spawn_text:
                failures.append("spawn can substitute a fixed-height platform for sampled walkable terrain")
            for label, position in (("player", player_position), ("vehicle", vehicle_position)):
                heights = []
                for sample_index in range(9):
                    t = sample_index / 8
                    sample_x = start[0] + (position[0] - start[0]) * t
                    sample_z = start[1] + (position[1] - start[1]) * t
                    pixel_x = round((sample_x + 5120) / 4)
                    pixel_z = round((5120 - sample_z) / 4)
                    if not (0 <= pixel_x < height_width and 0 <= pixel_z < height_height):
                        failures.append(f"{label} road-access path leaves the imported heightmap")
                        continue
                    heights.append(60 + height_rows[pixel_z][pixel_x] / 255 * 144)
                if len(heights) == 9:
                    relief = max(heights) - min(heights)
                    max_step_slope = max(abs(b - a) / (math.hypot(position[0] - start[0], position[1] - start[1]) / 8) for a, b in zip(heights, heights[1:]))
                    if relief > 8:
                        failures.append(f"{label} roadside approach spans {relief:.1f} studs of terrain relief")
                    if max_step_slope > 0.35:
                        failures.append(f"{label} roadside approach has a steep sampled terrain step ({max_step_slope:.0%})")

    if failures:
        print("SETTLEMENT CLEARANCE FAILED:")
        for failure in failures:
            print(f" - {failure}")
        return 1
    print(f"Settlement clearance passed: {len(plots)} building footprints clear {len(roads)} road polylines and one another; spawn centers are outside road and plot footprints; max sampled terrain relief is {max_foundation_relief[0]:.1f} studs at {max_foundation_relief[1]}.")
    return 0


if __name__ == "__main__":
    sys.exit(run())
