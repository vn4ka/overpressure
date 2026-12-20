"""Single source of truth for the OVERPRESSURE arena (Godot coords: x right, z south, y up).
Used by tools/blender/build_arena.py to build geometry AND to emit scripts/data/arena_layout.gd.
"""
import math

HALF = 24.0
WALL_HEIGHT = 9.0
PLAYER_SPAWN = (0.0, 15.0)
CENTER_RADIUS = 3.3
CENTER_HEIGHT = 0.35

CONTAINERS = [  # x, z, yaw_deg, variant
    (-10.5, -10.0, 20.0, "orange"),
    (10.5, -10.0, -20.0, "teal"),
    (-10.5, 10.5, -18.0, "teal"),
    (10.5, 10.5, 18.0, "orange"),
]
CONTAINER_SIZE = (6.2, 2.5, 2.55)  # sx, sz, h

BARRIERS = [  # x, z, yaw_deg
    (-5.4, -5.4, 45.0),
    (5.4, -5.4, -45.0),
    (-5.4, 5.4, -45.0),
    (5.4, 5.4, 45.0),
]
BARRIER_SIZE = (2.4, 0.55, 1.05)

CRATES = [  # x, z, yaw_deg, scale
    (-3.8, -9.2, 8.0, 1.0),
    (-5.25, -8.95, -6.0, 1.0),
    (3.8, -9.2, -8.0, 1.0),
    (5.25, -8.95, 6.0, 1.0),
    (-14.45, 3.65, 12.0, 1.0),
    (-14.45, 5.25, -8.0, 1.0),
    (14.45, -3.65, 10.0, 1.0),
    (14.45, -5.25, -10.0, 1.0),
    (-3.6, 17.8, 15.0, 1.0),
    (3.6, 17.8, -12.0, 1.0),
    (16.0, 9.0, 25.0, 1.0),
    (-16.0, -6.0, -20.0, 1.0),
    (-16.0, -7.7, 5.0, 0.8),
]
CRATE_SIZE = 1.2

PILLARS = [  # x, z
    (-20.5, -20.5),
    (20.5, -20.5),
    (-20.5, 20.5),
    (20.5, 20.5),
]
PILLAR_SIZE = 1.0

# Raised catwalk platforms (top y = 3.0), reached with shockwave jumps / containers
PLATFORMS = [  # x, z, sx, sz, top
    (-15.5, -15.5, 4.6, 3.2, 3.0),
    (15.5, 15.5, 4.6, 3.2, 3.0),
]
PLATFORM_THICK = 0.22
PLATFORM_COLUMN = 0.42

GATE_WALL_X = 0.0
GATES = [  # wall centre (Godot coords on the inner wall plane), spawn point, inward facing yaw of bots
    {"id": 0, "wall": (0.0, -24.0), "axis": "x", "spawn": (0.0, -21.6), "yaw": 180.0},
    {"id": 1, "wall": (24.0, 0.0), "axis": "z", "spawn": (21.6, 0.0), "yaw": 90.0},
    {"id": 2, "wall": (0.0, 24.0), "axis": "x", "spawn": (0.0, 21.6), "yaw": 0.0},
    {"id": 3, "wall": (-24.0, 0.0), "axis": "z", "spawn": (-21.6, 0.0), "yaw": -90.0},
]

BARRELS = [  # x, z
    (-6.8, -3.2),
    (6.8, 3.2),
    (-12.8, 1.2),
    (12.8, -1.2),
    (2.6, -13.5),
    (-2.6, 13.5),
    (-17.0, -2.5),
    (13.5, 7.5),
]
BARREL_RADIUS = 0.32
BARREL_HEIGHT = 1.02

LAMPS = [  # corner light masts (pos + light data)
    {"x": -19.2, "z": -19.2, "y": 7.2, "color": (1.0, 0.58, 0.26), "energy": 4.2, "range": 24.0, "shadows": True},
    {"x": 19.2, "z": -19.2, "y": 7.2, "color": (1.0, 0.58, 0.26), "energy": 4.2, "range": 24.0, "shadows": True},
    {"x": -19.2, "z": 19.2, "y": 7.2, "color": (1.0, 0.58, 0.26), "energy": 4.2, "range": 24.0, "shadows": False},
    {"x": 19.2, "z": 19.2, "y": 7.2, "color": (1.0, 0.58, 0.26), "energy": 4.2, "range": 24.0, "shadows": False},
]
# cool accent lights on the north / south walls
WALL_LIGHTS = [
    {"x": -10.0, "z": -23.0, "y": 5.6, "color": (0.25, 0.8, 0.95), "energy": 2.2, "range": 14.0},
    {"x": 10.0, "z": -23.0, "y": 5.6, "color": (0.25, 0.8, 0.95), "energy": 2.2, "range": 14.0},
    {"x": -10.0, "z": 23.0, "y": 5.6, "color": (0.25, 0.8, 0.95), "energy": 2.2, "range": 14.0},
    {"x": 10.0, "z": 23.0, "y": 5.6, "color": (0.25, 0.8, 0.95), "energy": 2.2, "range": 14.0},
]


def obstacle_list():
    """Solid ground obstacles: list of dicts (x, z, sx, sz, yaw, h, top, kind, id)."""
    out = []
    for i, (x, z, yaw, variant) in enumerate(CONTAINERS):
        out.append({"id": f"container_{i+1}", "kind": "container", "x": x, "z": z, "sx": CONTAINER_SIZE[0], "sz": CONTAINER_SIZE[1], "yaw": yaw, "h": CONTAINER_SIZE[2], "top": CONTAINER_SIZE[2]})
    for i, (x, z, yaw) in enumerate(BARRIERS):
        out.append({"id": f"barrier_{i+1}", "kind": "barrier", "x": x, "z": z, "sx": BARRIER_SIZE[0], "sz": BARRIER_SIZE[1], "yaw": yaw, "h": BARRIER_SIZE[2], "top": BARRIER_SIZE[2]})
    for i, (x, z, yaw, sc) in enumerate(CRATES):
        s = CRATE_SIZE * sc
        out.append({"id": f"crate_{i+1}", "kind": "crate", "x": x, "z": z, "sx": s, "sz": s, "yaw": yaw, "h": s, "top": s})
    for i, (x, z) in enumerate(PILLARS):
        out.append({"id": f"pillar_{i+1}", "kind": "pillar", "x": x, "z": z, "sx": PILLAR_SIZE, "sz": PILLAR_SIZE, "yaw": 0.0, "h": WALL_HEIGHT, "top": WALL_HEIGHT})
    for pi, (px, pz, sx, sz, top) in enumerate(PLATFORMS):
        for ci, (dx, dz) in enumerate(((-(sx / 2 - 0.45), -(sz / 2 - 0.35)), (sx / 2 - 0.45, -(sz / 2 - 0.35)), (-(sx / 2 - 0.45), sz / 2 - 0.35), (sx / 2 - 0.45, sz / 2 - 0.35))):
            out.append({"id": f"platform_{pi+1}_col_{ci+1}", "kind": "column", "x": px + dx, "z": pz + dz, "sx": PLATFORM_COLUMN, "sz": PLATFORM_COLUMN, "yaw": 0.0, "h": top - PLATFORM_THICK, "top": top - PLATFORM_THICK})
    return out


def validate():
    """Cheap sanity checks: no solid overlaps, barrels/spawns/gates in free space."""
    def obb_corners(o, inflate=0.0):
        c, s = math.cos(math.radians(o["yaw"])), math.sin(math.radians(o["yaw"]))
        hx, hz = o["sx"] / 2 + inflate, o["sz"] / 2 + inflate
        pts = []
        for lx, lz in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)):
            pts.append((o["x"] + lx * c + lz * s, o["z"] - lx * s + lz * c))
        return pts

    def overlap(a, b, inflate=0.04):
        # SAT on 2 OBBs
        for o in (a, b):
            pass
        def axes(o):
            c, s = math.cos(math.radians(o["yaw"])), math.sin(math.radians(o["yaw"]))
            return [(c, -s), (s, c)]
        ca, cb = obb_corners(a, inflate), obb_corners(b, inflate)
        for ax, az in axes(a) + axes(b):
            pa = [p[0] * ax + p[1] * az for p in ca]
            pb = [p[0] * ax + p[1] * az for p in cb]
            if max(pa) < min(pb) or max(pb) < min(pa):
                return False
        return True

    obs = obstacle_list()
    problems = []
    for i in range(len(obs)):
        for j in range(i + 1, len(obs)):
            if overlap(obs[i], obs[j]):
                problems.append(f"overlap: {obs[i]['id']} vs {obs[j]['id']}")
    def point_blocked(x, z, r=0.5):
        probe = {"x": x, "z": z, "sx": 2 * r, "sz": 2 * r, "yaw": 0.0}
        for o in obs:
            if overlap(probe, o, 0.0):
                return o["id"]
        if math.hypot(x, z) < CENTER_RADIUS + r:
            return "center_platform"
        return None
    for (x, z) in BARRELS:
        b = point_blocked(x, z, BARREL_RADIUS + 0.15)
        if b:
            problems.append(f"barrel at ({x},{z}) blocked by {b}")
        for (gx, gz, *_rest) in [(g["spawn"][0], g["spawn"][1]) for g in GATES] + [PLAYER_SPAWN]:
            if math.hypot(x - gx, z - gz) < 2.5:
                problems.append(f"barrel at ({x},{z}) too close to spawn ({gx},{gz})")
    for g in GATES:
        b = point_blocked(g["spawn"][0], g["spawn"][1], 1.0)
        if b:
            problems.append(f"gate {g['id']} spawn blocked by {b}")
    b = point_blocked(PLAYER_SPAWN[0], PLAYER_SPAWN[1], 1.0)
    if b:
        problems.append(f"player spawn blocked by {b}")
    return problems


def emit_gdscript(path):
    lines = []
    lines.append("class_name ArenaLayout")
    lines.append("extends RefCounted")
    lines.append("## AUTO-GENERATED by tools/blender/build_arena.py from tools/blender/layout.py. Do not edit by hand.")
    lines.append("")
    lines.append(f"const HALF := {HALF}")
    lines.append(f"const WALL_HEIGHT := {WALL_HEIGHT}")
    lines.append(f"const PLAYER_SPAWN := Vector2({PLAYER_SPAWN[0]}, {PLAYER_SPAWN[1]})")
    lines.append(f"const CENTER_RADIUS := {CENTER_RADIUS}")
    lines.append(f"const CENTER_HEIGHT := {CENTER_HEIGHT}")
    lines.append("")
    lines.append("const OBSTACLES: Array[Dictionary] = [")
    for o in obstacle_list():
        lines.append("\t{\"id\": \"%s\", \"kind\": \"%s\", \"x\": %s, \"z\": %s, \"sx\": %s, \"sz\": %s, \"yaw\": %s, \"h\": %s, \"top\": %s}," % (
            o["id"], o["kind"], o["x"], o["z"], o["sx"], o["sz"], o["yaw"], round(o["h"], 3), round(o["top"], 3)))
    lines.append("]")
    lines.append("")
    lines.append("const PLATFORMS: Array[Dictionary] = [")
    for (x, z, sx, sz, top) in PLATFORMS:
        lines.append("\t{\"x\": %s, \"z\": %s, \"sx\": %s, \"sz\": %s, \"top\": %s}," % (x, z, sx, sz, top))
    lines.append("]")
    lines.append("")
    lines.append("const GATES: Array[Dictionary] = [")
    for g in GATES:
        lines.append("\t{\"id\": %d, \"x\": %s, \"z\": %s, \"yaw\": %s, \"axis\": \"%s\"}," % (g["id"], g["spawn"][0], g["spawn"][1], g["yaw"], g["axis"]))
    lines.append("]")
    lines.append("")
    lines.append("const BARRELS: Array[Vector2] = [")
    lines.append("\t" + ", ".join(f"Vector2({x}, {z})" for x, z in BARRELS))
    lines.append("]")
    lines.append("")
    lines.append("const LAMPS: Array[Dictionary] = [")
    for l in LAMPS:
        c = l["color"]
        lines.append("\t{\"x\": %s, \"z\": %s, \"y\": %s, \"color\": Color(%s, %s, %s), \"energy\": %s, \"range\": %s, \"shadows\": %s}," % (
            l["x"], l["z"], l["y"], c[0], c[1], c[2], l["energy"], l["range"], "true" if l["shadows"] else "false"))
    lines.append("]")
    lines.append("")
    lines.append("const WALL_LIGHTS: Array[Dictionary] = [")
    for l in WALL_LIGHTS:
        c = l["color"]
        lines.append("\t{\"x\": %s, \"z\": %s, \"y\": %s, \"color\": Color(%s, %s, %s), \"energy\": %s, \"range\": %s}," % (
            l["x"], l["z"], l["y"], c[0], c[1], c[2], l["energy"], l["range"]))
    lines.append("]")
    lines.append("")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print("emitted", path)


if __name__ == "__main__":
    probs = validate()
    print("layout problems:", probs if probs else "none")
