"""Single source of truth for the OVERPRESSURE open worlds (Godot coords: x right, z south, y up).

Three planets (ARC-9, KEPLER-442b, VESTA-9), each a 120 x 120 m open district:
  * central Assembly plaza (the original arena layout, open to the streets)
  * 8 m road grid at |x|,|z| in [24, 32] running to the perimeter wall
  * two campaign zones in opposite corners: SW (zone 0) and NE (zone 1)
  * six city blocks filled with buildings (collision + navigation obstacles)
  * themed cover, set pieces, barrels, lamps and physics props

Used by tools/blender/build_worlds.py (geometry) AND to emit scripts/data/layout_data.gd.
Run `python3 tools/blender/layout.py` to validate all worlds.
"""
import math
import random

HALF = 60.0
WALL_HEIGHT = 8.2
PLAYER_SPAWN = (0.0, 15.0)
CENTER_RADIUS = 3.3
CENTER_HEIGHT = 0.35

CONTAINER_SIZE = (6.2, 2.5, 2.55)  # sx, sz, h
BARRIER_SIZE = (2.4, 0.55, 1.05)
CRATE_SIZE = 1.2
PLATFORM_THICK = 0.22
PLATFORM_COLUMN = 0.42
BARREL_RADIUS = 0.32
BARREL_HEIGHT = 1.02

# ---- central plaza (identical to the original arena, now open to the road grid) ----
PLAZA_CONTAINERS = [  # x, z, yaw_deg, variant
    (-10.5, -10.0, 20.0, "orange"),
    (10.5, -10.0, -20.0, "teal"),
    (-10.5, 10.5, -18.0, "teal"),
    (10.5, 10.5, 18.0, "orange"),
]
PLAZA_BARRIERS = [(-5.4, -5.4, 45.0), (5.4, -5.4, -45.0), (-5.4, 5.4, -45.0), (5.4, 5.4, 45.0)]
PLAZA_CRATES = [
    (-3.8, -9.2, 8.0, 1.0), (-5.25, -8.95, -6.0, 1.0), (3.8, -9.2, -8.0, 1.0), (5.25, -8.95, 6.0, 1.0),
    (-14.45, 3.65, 12.0, 1.0), (-14.45, 5.25, -8.0, 1.0), (14.45, -3.65, 10.0, 1.0), (14.45, -5.25, -10.0, 1.0),
    (-3.6, 17.8, 15.0, 1.0), (3.6, 17.8, -12.0, 1.0), (16.0, 9.0, 25.0, 1.0), (-16.0, -6.0, -20.0, 1.0),
    (-16.0, -7.7, 5.0, 0.8),
]
PLAZA_PILLARS = [(-20.5, -20.5), (20.5, -20.5), (-20.5, 20.5), (20.5, 20.5)]
PLAZA_PLATFORMS = [(-15.5, -15.5, 4.6, 3.2, 3.0), (15.5, 15.5, 4.6, 3.2, 3.0)]
PLAZA_BARRELS = [(-6.8, -3.2), (6.8, 3.2), (-12.8, 1.2), (12.8, -1.2), (2.6, -13.5), (-2.6, 13.5), (-17.0, -2.5), (13.5, 7.5)]
PLAZA_LAMPS = [
    {"x": -19.2, "z": -19.2, "y": 7.2, "shadows": True},
    {"x": 19.2, "z": -19.2, "y": 7.2, "shadows": True},
    {"x": -19.2, "z": 19.2, "y": 7.2, "shadows": False},
    {"x": 19.2, "z": 19.2, "y": 7.2, "shadows": False},
]
PLAZA_PHYS_PROPS = [
    (2.4, 14.4, 0.46), (-2.4, 14.4, 0.4), (5.2, 2.2, 0.5), (-5.2, -2.2, 0.44), (0.8, -5.2, 0.4),
    (13.2, 2.4, 0.46), (-13.2, -2.4, 0.46), (2.2, 5.6, 0.42), (-2.2, -5.6, 0.42), (17.2, 12.0, 0.48),
    (-17.2, -12.0, 0.48), (8.2, 14.4, 0.4), (-8.2, -14.4, 0.4), (1.6, 18.6, 0.44),
]

# zone rectangles (28 x 28) in the SW and NE corners
ZONE_SW = (-60.0, 32.0, -32.0, 60.0)  # x0, z0, x1, z1
ZONE_NE = (32.0, -60.0, 60.0, -32.0)

ZONE_THEMES = {
    "dock": {"sub": "CONTAINER YARD", "setpiece": "crate_stack"},
    "foundry": {"sub": "SMELTER FLOOR", "setpiece": "furnace"},
    "reef": {"sub": "GLASS REEF", "setpiece": "crystal"},
    "spire": {"sub": "DATA SPIRE", "setpiece": "obelisk"},
    "cryo": {"sub": "CRYO VAULT", "setpiece": "cryotank"},
    "core": {"sub": "REACTOR CORE", "setpiece": "reactor"},
}

WORLD_DEFS = {
    "arc9": {
        "title": "ARC-9",
        "facades": ["arc9_dark", "arc9_teal", "arc9_glass", "arc9_steel"],
        "blocks": {"NW": "towers", "N": "towers", "W": "towers", "E": "towers", "S": "towers", "SE": "warehouse"},
        "heights": (11.0, 30.0),
        "zone_a": ("DOCKLANDS", "dock"),
        "zone_b": ("FOUNDRY", "foundry"),
        "zones": ["stack", "street"],
        "relays": [(28.0, -14.0), (-28.0, 16.0), (-4.0, -28.0)],
        "skyline": "city",
        "seed": 1101,
        "lamp_color": (1.0, 0.58, 0.26),
        "accent_color": (0.25, 0.8, 0.95),
        "ground": "concrete",
    },
    "kepler": {
        "title": "KEPLER-442b",
        "facades": ["kepler_pearl", "arc9_teal", "kepler_coral"],
        "blocks": {"NW": "towers", "N": "towers", "W": "towers", "E": "towers", "S": "towers", "SE": "towers"},
        "heights": (15.0, 40.0),
        "zone_a": ("TIDAL SHELF", "reef"),
        "zone_b": ("DATA SPIRE", "spire"),
        "zones": ["arena", "vertical"],
        "relays": [(28.0, 16.0), (-28.0, -14.0), (6.0, 28.0)],
        "skyline": "spires",
        "seed": 2202,
        "lamp_color": (0.55, 0.95, 1.0),
        "accent_color": (1.0, 0.35, 0.85),
        "ground": "pearl",
    },
    "vesta": {
        "title": "VESTA-9",
        "facades": ["vesta_ice", "arc9_dark", "vesta_frost"],
        "blocks": {"NW": "towers", "N": "towers", "W": "warehouse", "E": "towers", "S": "towers", "SE": "warehouse"},
        "heights": (12.0, 34.0),
        "zone_a": ("CRYO VAULT", "cryo"),
        "zone_b": ("CORE", "core"),
        "zones": ["street", "arena"],
        "relays": [(-28.0, -8.0), (28.0, 10.0), (10.0, -28.0)],
        "skyline": "elevator",
        "seed": 3303,
        "lamp_color": (0.55, 0.85, 1.0),
        "accent_color": (1.0, 0.32, 0.16),
        "ground": "ice",
    },
}


def _zone_cover(cx, cz, theme, kind, zi, rng, out):
    """Zone layouts by archetype (four structurally different fight spaces):
    stack    - classic container-yard cover cluster (Docklands)
    street   - corridor walled by containers with a central gate gap (Foundry, Cryo Vault)
    arena    - open circular arena, side containers, corner catwalks (Tidal Shelf, Core)
    vertical - catwalk chain 2.9 -> 5.6 -> 8.2 m + corner containers (Data Spire)
    zi: 0 = SW corner (player spawns on the +z side), 1 = NE corner (spawns on the -z side).
    Returns the setpiece centre (x, z, radius)."""
    variant_a, variant_b = ("orange", "teal") if theme in ("dock", "foundry") else (
        ("teal", "pearl") if theme in ("reef", "spire") else ("ice", "rust"))
    spawn_dz = 1.0 if zi == 0 else -1.0
    if kind == "street":
        for sx in (-1, 1):
            out["containers"] += [
                (round(cx - 7.6, 2), round(cz + sx * 5.6, 2), 0.0, variant_a if sx > 0 else variant_b),
                (round(cx + 4.8, 2), round(cz + sx * 5.6, 2), 0.0, variant_b if sx > 0 else variant_a),
            ]
        out["barriers"] += [
            (round(cx - 5.4, 2), round(cz - 1.9, 2), 12.0), (round(cx - 0.4, 2), round(cz + 1.9, 2), -9.0),
            (round(cx + 4.6, 2), round(cz - 1.8, 2), 16.0), (round(cx - 8.6, 2), round(cz + 2.4, 2), -30.0),
        ]
        out["crates"] += [
            (round(cx - 3.0, 2), round(cz + 3.2, 2), 8.0, 1.0), (round(cx - 3.0, 2), round(cz + 4.5, 2), -6.0, 0.85),
            (round(cx + 1.5, 2), round(cz - 3.1, 2), -10.0, 1.0), (round(cx + 3.2, 2), round(cz - 3.3, 2), 12.0, 1.0),
            (round(cx + 7.0, 2), round(cz + 2.2, 2), 20.0, 1.0), (round(cx - 5.8, 2), round(cz + 2.6, 2), -12.0, 0.9),
        ]
        out["platforms"] += [
            (round(cx - 2.4, 2), round(cz + 9.6, 2), 3.6, 2.2, 2.9),
            (round(cx + 3.4, 2), round(cz - 9.6, 2), 3.6, 2.2, 2.9),
        ]
        out["barrels"] += [
            (round(cx - 2.0, 2), round(cz - 3.3, 2)), (round(cx + 3.6, 2), round(cz + 3.2, 2)),
            (round(cx + 8.8, 2), round(cz - 2.6, 2)), (round(cx - 3.2, 2), round(cz - 1.2, 2)),
        ]
        return (round(cx - 9.6, 2), round(cz, 2), 1.5)
    if kind == "arena":
        # container on the far edge + two side containers; the spawn edge stays open
        out["containers"] += [
            (round(cx, 2), round(cz - spawn_dz * 9.8, 2), 0.0, variant_a),
            (round(cx - 9.8, 2), round(cz, 2), 90.0, variant_b),
            (round(cx + 9.8, 2), round(cz, 2), 90.0, variant_b),
        ]
        out["barriers"] += [
            (round(cx - 4.2, 2), round(cz - 4.2, 2), 45.0), (round(cx + 4.2, 2), round(cz - 4.2, 2), -45.0),
            (round(cx - 4.2, 2), round(cz + 4.2, 2), -45.0), (round(cx + 4.2, 2), round(cz + 4.2, 2), 45.0),
        ]
        out["crates"] += [
            (round(cx - 10.8, 2), round(cz + 5.8, 2), 12.0, 1.0), (round(cx + 10.8, 2), round(cz - 5.8, 2), -14.0, 1.0),
            (round(cx - 10.8, 2), round(cz - 5.8, 2), 8.0, 1.0), (round(cx + 10.8, 2), round(cz + 5.8, 2), -8.0, 1.0),
        ]
        out["platforms"] += [
            (round(cx - 9.8, 2), round(cz + spawn_dz * 10.6, 2), 4.0, 2.4, 2.9),
            (round(cx + 9.8, 2), round(cz - spawn_dz * 10.6, 2), 4.0, 2.4, 2.9),
        ]
        out["barrels"] += [
            (round(cx + 3.8, 2), round(cz, 2)), (round(cx - 3.8, 2), round(cz, 2)),
            (round(cx, 2), round(cz - spawn_dz * 6.6, 2)), (round(cx, 2), round(cz + spawn_dz * 6.6, 2)),
        ]
        return (round(cx, 2), round(cz, 2), 2.35)
    if kind == "vertical":
        out["containers"] += [
            (round(cx - 8.6, 2), round(cz - 8.4, 2), 20.0, variant_a), (round(cx + 8.6, 2), round(cz - 8.4, 2), -20.0, variant_b),
            (round(cx - 8.6, 2), round(cz + 8.4, 2), -18.0, variant_b), (round(cx + 8.6, 2), round(cz + 8.4, 2), 18.0, variant_a),
        ]
        out["barriers"] += [
            (round(cx - 3.6, 2), round(cz + 3.6, 2), 45.0), (round(cx + 3.6, 2), round(cz - 3.6, 2), 45.0),
        ]
        out["crates"] += [
            (round(cx + 0.9, 2), round(cz + 9.6, 2), 8.0, 1.0), (round(cx - 0.9, 2), round(cz - 9.6, 2), -8.0, 1.0),
        ]
        # catwalk chain: 2.9 m -> 5.6 m -> 8.2 m (wave jump / thumper / rocket jump routes)
        out["platforms"] += [
            (round(cx - 2.8, 2), round(cz - 11.6, 2), 4.4, 2.6, 2.9),
            (round(cx + 2.8, 2), round(cz - 11.6, 2), 4.4, 2.6, 5.6),
            (round(cx + 10.4, 2), round(cz - 1.0, 2), 2.8, 4.4, 8.2),
            (round(cx + 2.8, 2), round(cz + 11.6, 2), 4.4, 2.6, 5.6),
            (round(cx - 2.8, 2), round(cz + 11.6, 2), 4.4, 2.6, 2.9),
        ]
        out["barrels"] += [
            (round(cx - 3.2, 2), round(cz, 2)), (round(cx + 3.2, 2), round(cz, 2)),
        ]
        return (round(cx, 2), round(cz, 2), 1.65)
    # "stack" (classic cover cluster)
    out["containers"] += [
        (round(cx - 8.6, 2), round(cz - 8.4, 2), 20.0, variant_a), (round(cx + 8.6, 2), round(cz - 8.4, 2), -20.0, variant_b),
        (round(cx - 8.6, 2), round(cz + 8.4, 2), -18.0, variant_b), (round(cx + 8.6, 2), round(cz + 8.4, 2), 18.0, variant_a),
    ]
    out["barriers"] += [(round(cx - 4.0, 2), round(cz - 4.0, 2), 45.0), (round(cx + 4.0, 2), round(cz - 4.0, 2), -45.0), (round(cx - 4.0, 2), round(cz + 4.0, 2), -45.0), (round(cx + 4.0, 2), round(cz + 4.0, 2), 45.0)]
    out["crates"] += [
        (round(cx - 0.78, 2), round(cz - 9.3, 2), 8.0, 1.0), (round(cx + 0.78, 2), round(cz - 9.3, 2), -6.0, 1.0),
        (round(cx - 4.5, 2), round(cz + 8.7, 2), -8.0, 1.0), (round(cx + 4.5, 2), round(cz - 8.7, 2), 7.0, 1.0),
        (round(cx - 4.5, 2), round(cz - 8.7, 2), 14.0, 1.0), (round(cx + 4.5, 2), round(cz + 8.7, 2), -12.0, 1.0),
    ]
    out["platforms"] += [(round(cx - 10.4, 2), round(cz, 2), 3.6, 2.2, 2.9), (round(cx + 10.4, 2), round(cz, 2), 3.6, 2.2, 2.9)]
    out["barrels"] += [
        (round(cx, 2), round(cz - 6.5, 2)), (round(cx, 2), round(cz + 6.5, 2)),
        (round(cx - 6.8, 2), round(cz, 2)), (round(cx + 6.8, 2), round(cz, 2)),
    ]
    return (round(cx, 2), round(cz, 2), 2.35)


def _zone_gates(zone_id, x0, z0, x1, z1, cx, cz, kind="stack"):
    """Eight bot entry points inside the zone edges, facing the zone centre (per-kind layout)."""
    if kind == "street":
        pts = [(cx - 12.0, cz), (cx - 12.0, cz - 6.0), (cx - 12.0, cz + 6.0), (cx - 5.2, z0 + 1.6),
               (cx + 5.2, z0 + 1.6), (cx - 5.2, z1 - 1.6), (cx + 5.2, z1 - 1.6), (cx + 12.0, cz - 6.0)]
    elif kind == "vertical":
        pts = [(cx - 7.9, z0 + 1.6), (cx + 7.9, z0 + 1.6), (cx - 7.9, z1 - 1.6), (cx + 7.9, z1 - 1.6),
               (x0 + 1.7, cz - 3.8), (x0 + 1.7, cz + 3.8), (x1 - 1.7, cz + 3.6), (x1 - 1.7, cz - 4.6)]
    elif kind == "arena":
        pts = [(cx - 4.6, z0 + 1.6), (cx + 4.6, z0 + 1.6), (cx - 4.6, z1 - 1.6), (cx + 4.6, z1 - 1.6),
               (x0 + 1.9, cz - 8.6), (x0 + 1.9, cz + 8.6), (x1 - 1.9, cz - 8.6), (x1 - 1.9, cz + 8.6)]
    else:
        pts = [(cx - 4.0, z0 + 1.6), (cx + 4.0, z0 + 1.6), (cx - 4.0, z1 - 1.6), (cx + 4.0, z1 - 1.6),
               (x0 + 1.6, cz - 4.0), (x0 + 1.6, cz + 4.0), (x1 - 1.6, cz - 4.0), (x1 - 1.6, cz + 4.0)]
    out = []
    for (x, z) in pts:
        yaw = math.degrees(math.atan2(-(cx - x), -(cz - z)))
        out.append({"x": round(x, 2), "z": round(z, 2), "yaw": round(yaw, 1), "zone": zone_id})
    return out


def _gen_buildings(x0, z0, x1, z1, rng, hmin, hmax, style, facades, out):
    w, d = x1 - x0, z1 - z0
    if w >= d:
        mid = x0 + w * rng.uniform(0.42, 0.58)
        parcels = [(x0, z0, mid - 2.0, z1), (mid + 2.0, z0, x1, z1)]
    else:
        mid = z0 + d * rng.uniform(0.42, 0.58)
        parcels = [(x0, z0, x1, mid - 2.0), (x0, mid + 2.0, x1, z1)]
    for (px0, pz0, px1, pz1) in parcels:
        m = rng.uniform(1.8, 3.0)
        bx0, bz0, bx1, bz1 = px0 + m, pz0 + m, px1 - m, pz1 - m
        parts = [(bx0, bz0, bx1, bz1)]
        if (bx1 - bx0) > (bz1 - bz0) and (bx1 - bx0) > 15.0 and rng.random() < 0.7:
            mid2 = (bx0 + bx1) * 0.5 + rng.uniform(-1.5, 1.5)
            parts = [(bx0, bz0, mid2 - 1.8, bz1), (mid2 + 1.8, bz0, bx1, bz1)]
        elif (bz1 - bz0) >= (bx1 - bx0) and (bz1 - bz0) > 15.0 and rng.random() < 0.7:
            mid2 = (bz0 + bz1) * 0.5 + rng.uniform(-1.5, 1.5)
            parts = [(bx0, bz0, bx1, mid2 - 1.8), (bx0, mid2 + 1.8, bx1, bz1)]
        for (ax0, az0, ax1, az1) in parts:
            if ax1 - ax0 < 5.0 or az1 - az0 < 5.0:
                continue
            h = hmin + (hmax - hmin) * (rng.random() ** 1.35)
            if style == "warehouse":
                h = rng.uniform(6.5, 10.5)
            out.append({
                "x": round((ax0 + ax1) * 0.5, 2), "z": round((az0 + az1) * 0.5, 2),
                "sx": round(ax1 - ax0, 2), "sz": round(az1 - az0, 2), "h": round(h, 1),
                "style": style, "facade": facades[rng.randrange(len(facades))],
                "seed": rng.randrange(1 << 20),
            })


def build_world(world_id):
    wd = WORLD_DEFS[world_id]
    rng = random.Random(wd["seed"])
    out = {
        "id": world_id, "half": HALF, "wall_height": WALL_HEIGHT, "player_spawn": PLAYER_SPAWN,
        "center_radius": CENTER_RADIUS, "center_height": CENTER_HEIGHT,
        "containers": list(PLAZA_CONTAINERS), "barriers": list(PLAZA_BARRIERS), "crates": list(PLAZA_CRATES),
        "pillars": list(PLAZA_PILLARS), "platforms": list(PLAZA_PLATFORMS), "barrels": list(PLAZA_BARRELS),
        "lamps": [], "wall_lights": [], "buildings": [], "gates": [], "zones": [], "tanks": [],
        "phys_props": [], "signs": [],
    }
    lc = wd["lamp_color"]
    ac = wd["accent_color"]
    for l in PLAZA_LAMPS:
        out["lamps"].append({"x": l["x"], "z": l["z"], "y": l["y"], "color": lc, "energy": 4.2, "range": 26.0, "shadows": l["shadows"]})
    # neon perimeter accents on the 4 plaza corners (open-air billboards instead of wall strips)
    for i, (x, z) in enumerate(((-21.8, -21.8), (21.8, -21.8), (-21.8, 21.8), (21.8, 21.8))):
        out["wall_lights"].append({"x": x, "z": z, "y": 5.4, "color": ac, "energy": 2.4, "range": 15.0})
    for (x, z, s) in PLAZA_PHYS_PROPS:
        out["phys_props"].append({"x": x, "z": z, "s": s, "c": rng.choice(["olive", "orange", "teal", "steel", "hazard"])})
    # ---- zones ----
    for zi, (rect, key, theme_key) in enumerate(((ZONE_SW, "zone_a", None), (ZONE_NE, "zone_b", None))):
        x0, z0, x1, z1 = rect
        cx, cz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
        name, theme = wd[key]
        th = ZONE_THEMES[theme]
        # spawn: corridor entrance for "street", else the outer edge facing the zone centre
        kind = wd["zones"][zi]
        if kind == "street":
            sx, sz, yaw = cx + 11.6, cz, 90.0
        elif zi == 0:
            sx, sz, yaw = cx, cz + 11.0, 0.0
        else:
            sx, sz, yaw = cx, cz - 11.0, 180.0
        gates = _zone_gates(zi, x0, z0, x1, z1, cx, cz, kind)
        gstart = len(out["gates"])
        for g in gates:
            g["id"] = len(out["gates"])
            out["gates"].append(g)
        spx, spz, spr = _zone_cover(cx, cz, theme, kind, zi, rng, out)
        out["zones"].append({
            "id": zi, "name": name, "sub": th["sub"], "theme": theme, "setpiece": th["setpiece"], "kind": kind,
            "cx": cx, "cz": cz, "setpiece_x": spx, "setpiece_z": spz, "setpiece_r": spr,
            "spawn_x": sx, "spawn_z": sz, "spawn_yaw": round(yaw, 1),
            "gate_start": gstart, "gate_count": len(gates), "x0": x0, "z0": z0, "x1": x1, "z1": z1,
        })
        # set piece obstacle (may be off-centre for street / compact for vertical)
        out["tanks"].append({"x": spx, "z": spz, "r": spr, "h": 3.0, "theme": th["setpiece"], "kind": "setpiece"})
        # two zone lamps (one shadowed) keep light count / GPU cost low
        for k, (dx, dz, sh) in enumerate(((-12.6, -12.6, True), (12.6, 12.6, False))):
            out["lamps"].append({"x": cx + dx, "z": cz + dz, "y": 6.9, "color": lc, "energy": 4.6, "range": 30.0, "shadows": sh})
        for (dx, dz) in ((-11.0, 0.0), (11.0, 0.0)):
            out["wall_lights"].append({"x": cx + dx, "z": cz + dz, "y": 4.4, "color": ac, "energy": 2.2, "range": 13.0})
        # corner banners/signs (decorative geometry)
        out["signs"].append({"x": cx, "z": z0 + 0.35, "theme": theme, "text": name + " // " + th["sub"]})
    # four street lamps at the plaza ring-road corners (wide radius, no shadows)
    for (x, z) in ((-30.8, -30.8), (30.8, 30.8), (-30.8, 30.8), (30.8, -30.8)):
        out["lamps"].append({"x": x, "z": z, "y": 6.8, "color": lc, "energy": 3.6, "range": 28.0, "shadows": False})
    # ---- building blocks ----
    blocks = {
        "NW": (-60.0, -60.0, -32.0, -32.0), "N": (-24.0, -60.0, 24.0, -32.0), "W": (-60.0, -24.0, -32.0, 24.0),
        "E": (32.0, -24.0, 60.0, 24.0), "S": (-24.0, 32.0, 24.0, 60.0), "SE": (32.0, 32.0, 60.0, 60.0),
    }
    hmin, hmax = wd["heights"]
    for name, rect in blocks.items():
        _gen_buildings(rect[0], rect[1], rect[2], rect[3], rng, hmin, hmax, wd["blocks"][name], wd["facades"], out["buildings"])
    # barrels along the roads
    for (x, z) in ((-28.0, -28.0), (28.0, 28.0), (-28.0, 28.0), (28.0, -28.0)):
        out["barrels"].append((x, z))
    # open-world objective relays (3 broadcast pylons per district, on the roads around the plaza)
    out["relays"] = [{"x": rx, "z": rz} for (rx, rz) in wd["relays"]]
    # extra dynamic scrap crates in zones and on the roads (rejection-sampled clear of all solids)
    obs = obstacle_list(out)
    keepout = [(z["spawn_x"], z["spawn_z"]) for z in out["zones"]] + [(g["x"], g["z"]) for g in out["gates"]] + [(bx, bz) for bx, bz in out["barrels"]] + [(r["x"], r["z"]) for r in out["relays"]]

    def clear(x, z, r):
        probe = {"x": x, "z": z, "sx": 2 * r, "sz": 2 * r, "yaw": 0.0}
        if math.hypot(x, z) < CENTER_RADIUS + r + 0.3:
            return False
        for o in obs:
            if _overlap(probe, o, 0.0):
                return False
        for (kx, kz) in keepout:
            if math.hypot(x - kx, z - kz) < 1.6 + r:
                return False
        return True

    palette = ["olive", "orange", "teal", "steel", "hazard"]
    for z in out["zones"]:
        placed = 0
        tries = 0
        while placed < 6 and tries < 400:
            tries += 1
            x = round(z["cx"] + rng.uniform(-11.5, 11.5), 2)
            zz = round(z["cz"] + rng.uniform(-11.5, 11.5), 2)
            sz = round(rng.uniform(0.38, 0.52), 2)
            if clear(x, zz, sz * 0.75):
                out["phys_props"].append({"x": x, "z": zz, "s": sz, "c": rng.choice(palette)})
                keepout.append((x, zz))
                placed += 1
    placed = 0
    tries = 0
    while placed < 8 and tries < 600:
        tries += 1
        if rng.random() < 0.5:
            x, zz = round(rng.uniform(-52, 52), 2), round(rng.choice([-1, 1]) * rng.uniform(26.2, 29.8), 2)
        else:
            x, zz = round(rng.choice([-1, 1]) * rng.uniform(26.2, 29.8), 2), round(rng.uniform(-52, 52), 2)
        sz = round(rng.uniform(0.4, 0.52), 2)
        if clear(x, zz, sz * 0.75):
            out["phys_props"].append({"x": x, "z": zz, "s": sz, "c": rng.choice(palette)})
            keepout.append((x, zz))
            placed += 1
    return out


def obstacle_list(w):
    out = []
    for i, (x, z, yaw, variant) in enumerate(w["containers"]):
        out.append({"id": f"container_{i+1}", "kind": "container", "x": x, "z": z, "sx": CONTAINER_SIZE[0], "sz": CONTAINER_SIZE[1], "yaw": yaw, "h": CONTAINER_SIZE[2], "top": CONTAINER_SIZE[2]})
    for i, (x, z, yaw) in enumerate(w["barriers"]):
        out.append({"id": f"barrier_{i+1}", "kind": "barrier", "x": x, "z": z, "sx": BARRIER_SIZE[0], "sz": BARRIER_SIZE[1], "yaw": yaw, "h": BARRIER_SIZE[2], "top": BARRIER_SIZE[2]})
    for i, (x, z, yaw, sc) in enumerate(w["crates"]):
        s = CRATE_SIZE * sc
        out.append({"id": f"crate_{i+1}", "kind": "crate", "x": x, "z": z, "sx": s, "sz": s, "yaw": yaw, "h": s, "top": s})
    for i, (x, z) in enumerate(w["pillars"]):
        out.append({"id": f"pillar_{i+1}", "kind": "pillar", "x": x, "z": z, "sx": 1.0, "sz": 1.0, "yaw": 0.0, "h": WALL_HEIGHT, "top": WALL_HEIGHT})
    for pi, (px, pz, sx, sz, top) in enumerate(w["platforms"]):
        for ci, (dx, dz) in enumerate(((-(sx / 2 - 0.45), -(sz / 2 - 0.35)), (sx / 2 - 0.45, -(sz / 2 - 0.35)), (-(sx / 2 - 0.45), sz / 2 - 0.35), (sx / 2 - 0.45, sz / 2 - 0.35))):
            out.append({"id": f"platform_{pi+1}_col_{ci+1}", "kind": "column", "x": round(px + dx, 2), "z": round(pz + dz, 2), "sx": PLATFORM_COLUMN, "sz": PLATFORM_COLUMN, "yaw": 0.0, "h": round(top - PLATFORM_THICK, 2), "top": round(top - PLATFORM_THICK, 2)})
    for i, t in enumerate(w["tanks"]):
        s = round(t["r"] * 1.72, 2)
        out.append({"id": f"setpiece_{i+1}", "kind": "tank", "x": t["x"], "z": t["z"], "sx": s, "sz": s, "yaw": 0.0, "h": t["h"], "top": t["h"]})
    for i, b in enumerate(w["buildings"]):
        out.append({"id": f"building_{i+1}", "kind": "building", "x": b["x"], "z": b["z"], "sx": b["sx"], "sz": b["sz"], "yaw": 0.0, "h": b["h"], "top": b["h"]})
    return out


def _overlap(a, b, inflate=0.04):
    def obb_corners(o):
        c, s = math.cos(math.radians(o["yaw"])), math.sin(math.radians(o["yaw"]))
        hx, hz = o["sx"] / 2 + inflate, o["sz"] / 2 + inflate
        return [(o["x"] + lx * c + lz * s, o["z"] - lx * s + lz * c) for lx, lz in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz))]

    def axes(o):
        c, s = math.cos(math.radians(o["yaw"])), math.sin(math.radians(o["yaw"]))
        return [(c, -s), (s, c)]

    ca, cb = obb_corners(a), obb_corners(b)
    for ax, az in axes(a) + axes(b):
        pa = [p[0] * ax + p[1] * az for p in ca]
        pb = [p[0] * ax + p[1] * az for p in cb]
        if max(pa) < min(pb) or max(pb) < min(pa):
            return False
    return True


def validate_world(w):
    obs = obstacle_list(w)
    problems = []
    for i in range(len(obs)):
        for j in range(i + 1, len(obs)):
            if _overlap(obs[i], obs[j], 0.0):
                problems.append(f"overlap: {obs[i]['id']}({obs[i]['x']},{obs[i]['z']},{obs[i]['sx']}x{obs[i]['sz']}) vs {obs[j]['id']}({obs[j]['x']},{obs[j]['z']},{obs[j]['sx']}x{obs[j]['sz']})")

    def point_blocked(x, z, r=0.5, ignore_kinds=()):
        probe = {"x": x, "z": z, "sx": 2 * r, "sz": 2 * r, "yaw": 0.0}
        for o in obs:
            if o["kind"] in ignore_kinds:
                continue
            if _overlap(probe, o, 0.0):
                return o["id"]
        return None

    for (x, z) in w["barrels"]:
        b = point_blocked(x, z, BARREL_RADIUS + 0.12)
        if b:
            problems.append(f"barrel at ({x},{z}) blocked by {b}")
    for p in w["phys_props"]:
        b = point_blocked(p["x"], p["z"], p["s"] * 0.6, ignore_kinds=("building",))
        if b:
            problems.append(f"phys prop at ({p['x']},{p['z']}) blocked by {b}")
    for z in w["zones"]:
        b = point_blocked(z["spawn_x"], z["spawn_z"], 0.8, ignore_kinds=("building",))
        if b:
            problems.append(f"zone {z['id']} spawn blocked by {b}")
        if abs(z["spawn_x"]) > w["half"] - 2 or abs(z["spawn_z"]) > w["half"] - 2:
            problems.append(f"zone {z['id']} spawn outside world")
    for g in w["gates"]:
        b = point_blocked(g["x"], g["z"], 0.85, ignore_kinds=("building",))
        if b:
            problems.append(f"gate {g['id']} ({g['x']},{g['z']}) blocked by {b}")
        if abs(g["x"]) > w["half"] - 1.5 or abs(g["z"]) > w["half"] - 1.5:
            problems.append(f"gate {g['id']} outside world")
    b = point_blocked(PLAYER_SPAWN[0], PLAYER_SPAWN[1], 1.0)
    if b:
        problems.append(f"player spawn blocked by {b}")
    for l in w["lamps"]:
        b = point_blocked(l["x"], l["z"], 0.5, ignore_kinds=("building",))
        if b:
            problems.append(f"lamp at ({l['x']},{l['z']}) blocked by {b}")
    for r in w["relays"]:
        b = point_blocked(r["x"], r["z"], 1.2)
        if b:
            problems.append(f"relay at ({r['x']},{r['z']}) blocked by {b}")
        if abs(r["x"]) > w["half"] - 3 or abs(r["z"]) > w["half"] - 3:
            problems.append(f"relay at ({r['x']},{r['z']}) too close to the edge")
    return problems


def _vec2(x, z):
    return f"Vector2({x}, {z})"


def _gd_val(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"' + v.replace('"', '\\"') + '"'
    if isinstance(v, (int,)):
        return str(v)
    if isinstance(v, float):
        return repr(round(v, 3))
    if isinstance(v, tuple):
        return "Color(" + ", ".join(str(round(c, 3)) for c in v) + ")" if len(v) == 3 else str(v)
    return str(v)


def emit_gdscript(path):
    """Emits scripts/data/layout_data.gd with every world's playable layout."""
    worlds = {wid: build_world(wid) for wid in WORLD_DEFS}
    lines = []
    lines.append("class_name LayoutData")
    lines.append("extends RefCounted")
    lines.append("## AUTO-GENERATED by tools/blender/build_worlds.py from tools/blender/layout.py. Do not edit by hand.")
    lines.append("")
    lines.append("const WORLDS: Dictionary = {")
    for wid, w in worlds.items():
        lines.append(f'\t"{wid}": {{')
        lines.append(f'\t\t"id": "{wid}", "title": "{WORLD_DEFS[wid]["title"]}", "half": {w["half"]}, "wall_height": {w["wall_height"]},')
        lines.append(f'\t\t"player_spawn": Vector2({w["player_spawn"][0]}, {w["player_spawn"][1]}), "center_radius": {w["center_radius"]}, "center_height": {w["center_height"]},')
        lines.append(f'\t\t"lamp_color": Color({WORLD_DEFS[wid]["lamp_color"][0]}, {WORLD_DEFS[wid]["lamp_color"][1]}, {WORLD_DEFS[wid]["lamp_color"][2]}), "accent_color": Color({WORLD_DEFS[wid]["accent_color"][0]}, {WORLD_DEFS[wid]["accent_color"][1]}, {WORLD_DEFS[wid]["accent_color"][2]}),')
        lines.append('\t\t"model": "res://assets/models/worlds/world_' + wid + '.glb",')
        lines.append('\t\t"obstacles": [')
        for o in obstacle_list(w):
            lines.append('\t\t\t{"id": "%s", "kind": "%s", "x": %s, "z": %s, "sx": %s, "sz": %s, "yaw": %s, "h": %s, "top": %s},' % (
                o["id"], o["kind"], o["x"], o["z"], o["sx"], o["sz"], o["yaw"], round(o["h"], 2), round(o["top"], 2)))
        lines.append("\t\t],")
        lines.append('\t\t"buildings": [')
        for b in w["buildings"]:
            lines.append('\t\t\t{"x": %s, "z": %s, "sx": %s, "sz": %s, "h": %s, "style": "%s", "facade": "%s", "seed": %d},' % (b["x"], b["z"], b["sx"], b["sz"], b["h"], b["style"], b["facade"], b["seed"]))
        lines.append("\t\t],")
        lines.append('\t\t"platforms": [')
        for (x, z, sx, sz, top) in w["platforms"]:
            lines.append('\t\t\t{"x": %s, "z": %s, "sx": %s, "sz": %s, "top": %s},' % (x, z, sx, sz, top))
        lines.append("\t\t],")
        lines.append('\t\t"gates": [')
        for g in w["gates"]:
            lines.append('\t\t\t{"id": %d, "x": %s, "z": %s, "yaw": %s, "zone": %d},' % (g["id"], g["x"], g["z"], g["yaw"], g["zone"]))
        lines.append("\t\t],")
        lines.append('\t\t"zones": [')
        for z in w["zones"]:
            lines.append('\t\t\t{"id": %d, "name": "%s", "sub": "%s", "theme": "%s", "setpiece": "%s", "kind": "%s",' % (
                z["id"], z["name"], z["sub"], z["theme"], z["setpiece"], z["kind"]))
            lines.append('\t\t\t "cx": %s, "cz": %s, "setpiece_x": %s, "setpiece_z": %s, "setpiece_r": %s,' % (
                z["cx"], z["cz"], z["setpiece_x"], z["setpiece_z"], z["setpiece_r"]))
            lines.append('\t\t\t "spawn_x": %s, "spawn_z": %s, "spawn_yaw": %s, "gate_start": %d, "gate_count": %d,' % (
                z["spawn_x"], z["spawn_z"], z["spawn_yaw"], z["gate_start"], z["gate_count"]))
            lines.append('\t\t\t "x0": %s, "z0": %s, "x1": %s, "z1": %s},' % (z["x0"], z["z0"], z["x1"], z["z1"]))
        lines.append("\t\t],")
        lines.append('\t\t"barrels": [')
        lines.append("\t\t\t" + ", ".join(f"Vector2({x}, {z})" for x, z in w["barrels"]) + ",")
        lines.append("\t\t],")
        lines.append('\t\t"lamps": [')
        for l in w["lamps"]:
            c = l["color"]
            lines.append('\t\t\t{"x": %s, "z": %s, "y": %s, "color": Color(%s, %s, %s), "energy": %s, "range": %s, "shadows": %s},' % (l["x"], l["z"], l["y"], c[0], c[1], c[2], l["energy"], l["range"], "true" if l["shadows"] else "false"))
        lines.append("\t\t],")
        lines.append('\t\t"wall_lights": [')
        for l in w["wall_lights"]:
            c = l["color"]
            lines.append('\t\t\t{"x": %s, "z": %s, "y": %s, "color": Color(%s, %s, %s), "energy": %s, "range": %s},' % (l["x"], l["z"], l["y"], c[0], c[1], c[2], l["energy"], l["range"]))
        lines.append("\t\t],")
        lines.append('\t\t"relays": [')
        for r in w["relays"]:
            lines.append('\t\t\t{"x": %s, "z": %s},' % (r["x"], r["z"]))
        lines.append("\t\t],")
        lines.append('\t\t"phys_props": [')
        for p in w["phys_props"]:
            lines.append('\t\t\t{"x": %s, "z": %s, "s": %s, "c": "%s"},' % (p["x"], p["z"], p["s"], p["c"]))
        lines.append("\t\t],")
        lines.append("\t},")
    lines.append("}")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("emitted", path, len(lines), "lines")


if __name__ == "__main__":
    bad = 0
    for wid in WORLD_DEFS:
        w = build_world(wid)
        probs = validate_world(w)
        bad += len(probs)
        print(f"[{wid}] obstacles={len(obstacle_list(w))} buildings={len(w['buildings'])} lamps={len(w['lamps'])} gates={len(w['gates'])} barrels={len(w['barrels'])} props={len(w['phys_props'])} -> problems: {len(probs)}")
        for p in probs[:25]:
            print("   ", p)
    if bad:
        raise SystemExit(1)
