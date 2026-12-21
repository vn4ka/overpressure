"""Builds the three OVERPRESSURE open worlds (assets/models/worlds/world_<id>.glb) from
tools/blender/layout.py and emits scripts/data/layout_data.gd.

Godot coords: x right, z south, y up. Blender: (x, -z, y)  ->  Blender x = godot x,
Blender y = -godot z, Blender z = godot y.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import hires as H
import layout as L

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "models", "worlds")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "worlds")
GD = os.path.join(ROOT, "scripts", "data", "layout_data.gd")


def gbox(name, cx, cz, sx, sz, h, y0=0.0, yaw=0.0, material=None, bevel=0.0, segments=1, uv_tile=0.0, uv_offset=(0.0, 0.0), coll=None):
    # always emit UVs (default 1.5 m tiling) so every textured material is valid glTF
    return C.box(name, (sx, sz, h), loc=(cx, -cz, y0), rot=(0, 0, C.rad(yaw)), material=material, bevel=bevel, segments=segments, uv_tile=(uv_tile if uv_tile > 0 else 1.5), uv_offset=uv_offset, anchor="bottom", coll=coll)


def gcyl(name, cx, cz, r, h, y0=0.0, material=None, verts=24, uv_tile=0.0, r2=None, yaw=0.0):
    return C.cyl(name, r, h, loc=(cx, -cz, y0), rot=(0, 0, C.rad(yaw)), material=material, verts=verts, radius2=r2, uv_tile=(uv_tile if uv_tile > 0 else 1.5), uv_around=2.0, anchor="bottom")


def gcyl_x(name, cx, cz, y, r, length, material=None, verts=16, uv_tile=0.0):
    # cylinder along Godot X at height y (Blender: axis x)
    return C.cyl(name, r, length, loc=(cx, -cz, y), axis="x", material=material, verts=verts, uv_tile=uv_tile)


def gcyl_z(name, cx, cz, y, r, length, material=None, verts=16, uv_tile=0.0):
    # cylinder along Godot Z at height y (Blender: axis y)
    return C.cyl(name, r, length, loc=(cx, -cz, y), axis="y", material=material, verts=verts, uv_tile=uv_tile)


def build_materials(wd, wid):
    M = {}
    floor_tint = {"concrete": (1, 1, 1), "pearl": (1.75, 1.8, 1.9), "ice": (0.78, 0.95, 1.25)}[wd["ground"]]
    M["floor"] = C.tex_mat("FloorMat", "env/concrete_floor_albedo.png", "env/concrete_floor_normal.png", roughness=0.84, tint=floor_tint)
    M["road"] = C.tex_mat("Asphalt", "env/asphalt_albedo.png", "env/asphalt_normal.png", roughness=0.78, metallic=0.05)
    M["lane"] = C.mat("LanePaint", (0.78, 0.76, 0.62), 0.0, 0.6, emission=(0.9, 0.85, 0.6), emission_strength=0.25)
    M["wall"] = C.tex_mat("WallPanel", "env/metal_panel_albedo.png", "env/metal_panel_normal.png", roughness=0.6, metallic=0.35)
    M["rust"] = C.tex_mat("RustSteel", "env/rusty_steel_albedo.png", roughness=0.64, metallic=0.5)
    M["hazard"] = C.tex_mat("Hazard", "env/hazard_stripes.png", roughness=0.6)
    M["crate"] = C.tex_mat("CrateMetal", "env/crate_metal_albedo.png", "env/crate_metal_normal.png", roughness=0.6, metallic=0.35)
    M["tread"] = C.tex_mat("TreadPlate", "env/tread_plate_albedo.png", "env/tread_plate_normal.png", roughness=0.48, metallic=0.65)
    M["dark"] = C.mat("DarkMetal", (0.045, 0.048, 0.055), 0.75, 0.45)
    M["obsidian"] = C.mat("Obsidian", (0.025, 0.022, 0.04), 0.7, 0.18)
    M["ice_steel"] = C.tex_mat("IceSteel", "env/metal_panel_albedo.png", "env/metal_panel_normal.png", roughness=0.42, metallic=0.55, tint=(1.25, 1.45, 1.75))
    lc = wd["lamp_color"]
    ac = wd["accent_color"]
    M["lamp"] = C.mat("LampGlow", lc, 0.0, 0.4, emission=lc, emission_strength=3.6)
    M["accent"] = C.mat("AccentGlow", ac, 0.0, 0.4, emission=ac, emission_strength=2.0)
    M["accent_dim"] = C.mat("AccentDim", ac, 0.0, 0.4, emission=ac, emission_strength=0.8)
    M["red_glow"] = C.mat("GateRedGlow", (1.0, 0.12, 0.05), 0.0, 0.4, emission=(1.0, 0.12, 0.05), emission_strength=2.2)
    M["orange_glow"] = C.mat("MoltenGlow", (1.0, 0.38, 0.05), 0.0, 0.4, emission=(1.0, 0.38, 0.05), emission_strength=2.4)
    M["cyan_glow"] = C.mat("CyanGlow", (0.12, 0.7, 0.9), 0.0, 0.4, emission=(0.12, 0.7, 0.9), emission_strength=1.9)
    M["violet_glow"] = C.mat("VioletGlow", (0.72, 0.3, 1.0), 0.0, 0.4, emission=(0.72, 0.3, 1.0), emission_strength=1.9)
    M["crystal"] = C.mat("Crystal", (0.12, 0.42, 0.52), 0.35, 0.12, emission=(0.12, 0.62, 0.78), emission_strength=0.22)
    M["frost"] = C.mat("Frost", (0.32, 0.58, 0.82), 0.1, 0.3, emission=(0.28, 0.58, 0.86), emission_strength=0.8)
    M["frost_dim"] = C.mat("FrostDim", (0.22, 0.46, 0.68), 0.1, 0.35, emission=(0.22, 0.48, 0.76), emission_strength=0.4)
    # container paint variants
    M["cont_orange"] = C.tex_mat("ContainerOrange", "env/container_orange_albedo.png", "env/container_orange_normal.png", roughness=0.62, metallic=0.3)
    M["cont_teal"] = C.tex_mat("ContainerTeal", "env/container_teal_albedo.png", "env/container_teal_normal.png", roughness=0.62, metallic=0.3)
    M["cont_pearl"] = C.tex_mat("ContainerPearl", "env/container_teal_albedo.png", "env/container_teal_normal.png", roughness=0.5, metallic=0.35, tint=(1.45, 1.5, 1.62))
    M["cont_ice"] = C.tex_mat("ContainerIce", "env/container_teal_albedo.png", "env/container_teal_normal.png", roughness=0.5, metallic=0.35, tint=(1.9, 2.4, 2.9))
    M["cont_rust"] = C.tex_mat("ContainerRust", "env/container_orange_albedo.png", "env/container_orange_normal.png", roughness=0.6, metallic=0.35, tint=(1.1, 0.55, 0.45))
    # facades (albedo + emissive windows)
    fac = {}
    for name in set(wd["facades"]) | {
        "arc9_dark", "arc9_teal", "arc9_glass", "arc9_steel",
        "kepler_pearl", "kepler_coral", "vesta_ice", "vesta_frost",
    }:
        fac[name] = C.tex_mat("Facade_" + name, f"env/facade_{name}_albedo.png", None, roughness=0.5, metallic=0.25, emission_rel=f"env/facade_{name}_emissive.png", emission_strength=2.3)
    M["facades"] = fac
    M["warehouse"] = C.tex_mat("WarehouseMetal", "env/metal_panel_albedo.png", "env/metal_panel_normal.png", roughness=0.55, metallic=0.45, tint=(0.85, 0.8, 0.72))
    return M


# ----------------------------------------------------------------------------- floor, roads
def build_ground(w, wd, M):
    H = w["half"]
    gbox("Floor", 0, 0, 2 * H + 6.0, 2 * H + 6.0, 0.6, y0=-0.6, material=M["floor"], uv_tile=4.5)
    # roads: 4 strips (8 m wide) at |x| = 28 and |z| = 28, running across the whole map
    gbox("RoadEW_N", 0, -28.0, 2 * H + 1.0, 8.0, 0.03, y0=0.0, material=M["road"], uv_tile=3.2)
    gbox("RoadEW_S", 0, 28.0, 2 * H + 1.0, 8.0, 0.03, y0=0.0, material=M["road"], uv_tile=3.2)
    gbox("RoadNS_W", -28.0, 0, 8.0, 2 * H + 1.0, 0.032, y0=0.0, material=M["road"], uv_tile=3.2)
    gbox("RoadNS_E", 28.0, 0, 8.0, 2 * H + 1.0, 0.032, y0=0.0, material=M["road"], uv_tile=3.2)
    # lane dashes along the roads (outside the intersection / plaza crossings)
    di = 0
    for side in (-1, 1):
        for t in range(-56, 58, 6):
            if abs(t) < 36 or abs(t) > 52:
                if abs(t) < 22 or abs(t) in (22,):
                    continue
            if abs(t) < 22:
                continue
            # EW road centre line
            gbox(f"LaneEW_{di}", float(t), 28.0 * side, 2.8, 0.18, 0.012, y0=0.03, material=M["lane"])
            di += 1
            gbox(f"LaneNS_{di}", 28.0 * side, float(t), 0.18, 2.8, 0.012, y0=0.03, material=M["lane"])
            di += 1
    # crosswalks at the plaza crossings (4 x 5 stripes)
    ci = 0
    for k in range(5):
        off = -2.0 + k * 1.0
        gbox(f"CrossN_{ci}", off, -24.8, 0.52, 1.8, 0.012, y0=0.031, material=M["lane"])
        gbox(f"CrossS_{ci}", off, 24.8, 0.52, 1.8, 0.012, y0=0.031, material=M["lane"])
        gbox(f"CrossW_{ci}", -24.8, off, 1.8, 0.52, 0.012, y0=0.031, material=M["lane"])
        gbox(f"CrossE_{ci}", 24.8, off, 1.8, 0.52, 0.012, y0=0.031, material=M["lane"])
        ci += 1


# ----------------------------------------------------------------------------- shared props
def build_container(i, x, z, yaw, variant, M, scale=1.0):
    csx, csz, ch = L.CONTAINER_SIZE
    csx *= scale
    csz *= scale
    ch *= scale
    mat = M["cont_" + variant] if variant in ("orange", "teal", "pearl", "ice", "rust") else M["cont_teal"]
    gbox(f"Container_{i+1}", x, z, csx, csz, ch, yaw=yaw, material=mat, uv_tile=3.6, uv_offset=(i * 0.31, 0.04 + i * 0.07), bevel=0.05, segments=2)
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    for ci, (lx, lz) in enumerate(((-(csx / 2 - 0.1), -(csz / 2 - 0.05)), (csx / 2 - 0.1, -(csz / 2 - 0.05)), (-(csx / 2 - 0.1), csz / 2 - 0.05), (csx / 2 - 0.1, csz / 2 - 0.05))):
        wx = x + lx * cy + lz * sy
        wz = z - lx * sy + lz * cy
        for top_y, tag in ((0.02, "b"), (ch - 0.28 * scale, "t")):
            gbox(f"ContainerCorner_{i+1}_{tag}{ci}", wx, wz, 0.30, 0.22, 0.26 * scale, y0=top_y, yaw=yaw, material=M["rust"], uv_tile=0.8, bevel=0.025, segments=1)


def build_barrier(i, x, z, yaw, M):
    bsx, bsz, bh = L.BARRIER_SIZE
    gbox(f"Barrier_{i+1}", x, z, bsx, bsz, bh - 0.14, yaw=yaw, material=M["floor"], uv_tile=2.0, uv_offset=(0.2 * i, 0.1 * i), bevel=0.05, segments=2)
    gbox(f"BarrierTop_{i+1}", x, z, bsx + 0.04, bsz + 0.04, 0.14, y0=bh - 0.14, yaw=yaw, material=M["hazard"], uv_tile=1.1, bevel=0.025, segments=1)


def build_crate(i, x, z, yaw, sc, M):
    s = L.CRATE_SIZE * sc
    gbox(f"Crate_{i+1}", x, z, s, s, s, yaw=yaw, material=M["crate"], uv_tile=s, uv_offset=(0.13 * i, 0.07 * i), bevel=0.035, segments=2)


def build_platform(pi, px, pz, sx, sz, top, M):
    gbox(f"Platform_{pi+1}", px, pz, sx, sz, L.PLATFORM_THICK, y0=top - L.PLATFORM_THICK, material=M["tread"], uv_tile=2.0, bevel=0.03, segments=1)
    for e in (-1, 1):
        gbox(f"PlatformEdge_{pi+1}_{e}", px, pz + e * (sz / 2 - 0.14), sx - 0.12, 0.22, 0.014, y0=top + 0.001, material=M["hazard"], uv_tile=1.0)
    col_h = top - L.PLATFORM_THICK
    cs = L.PLATFORM_COLUMN
    for ci, (dx, dz) in enumerate(((-(sx / 2 - 0.45), -(sz / 2 - 0.35)), (sx / 2 - 0.45, -(sz / 2 - 0.35)), (-(sx / 2 - 0.45), sz / 2 - 0.35), (sx / 2 - 0.45, sz / 2 - 0.35))):
        gbox(f"PlatformCol_{pi+1}_{ci+1}", px + dx, pz + dz, cs, cs, col_h, material=M["rust"], uv_tile=1.5, bevel=0.03, segments=1)


def build_pillar(i, x, z, M, height=8.2):
    gbox(f"PillarBase_{i+1}", x, z, 1.4, 1.4, 0.65, material=M["floor"], uv_tile=1.6, uv_offset=(i * 0.3, 0.1), bevel=0.045, segments=2)
    gbox(f"Pillar_{i+1}", x, z, 1.0, 1.0, height, material=M["rust"], uv_tile=2.0, uv_offset=(0.1 * i, 0.2 * i), bevel=0.045, segments=1)
    gbox(f"PillarGlow_{i+1}", x, z, 1.06, 1.06, 0.16, y0=height - 0.9, material=M["accent_dim"])


def build_lamp(i, l, M):
    lx, lz, ly = l["x"], l["z"], l["y"]
    C.cyl(f"LampPole_{i}", 0.1, ly + 0.1, loc=(lx, -lz, 0.0), material=M["rust"], verts=10, uv_tile=1.5, anchor="bottom")
    gbox(f"LampBase_{i}", lx, lz, 0.46, 0.46, 0.5, material=M["dark"], bevel=0.04, segments=1)
    dx, dz = -lx, -lz
    dl = math.hypot(dx, dz)
    if dl < 0.01:
        dx, dz, dl = 0.0, 1.0, 1.0
    dx, dz = dx / dl, dz / dl
    yaw = math.degrees(math.atan2(dx, dz))
    ax, az = lx + dx * 0.5, lz + dz * 0.5
    gbox(f"LampArm_{i}", ax, az, 0.13, 1.1, 0.13, y0=ly - 0.12, yaw=yaw, material=M["dark"], bevel=0.025, segments=1)
    hx, hz = lx + dx * 1.0, lz + dz * 1.0
    gbox(f"LampHead_{i}", hx, hz, 0.62, 0.42, 0.2, y0=ly - 0.18, yaw=yaw, material=M["dark"], bevel=0.04, segments=1)
    gbox(f"LampGlass_{i}", hx, hz, 0.52, 0.34, 0.06, y0=ly - 0.23, yaw=yaw, material=M["lamp"])


# ----------------------------------------------------------------------------- plaza
def build_plaza(w, wd, M):
    H = L.HALF
    gbox("PlazaPave", 0, 0, 48.0, 48.0, 0.016, y0=0.0, material=M["floor"], uv_tile=4.0, uv_offset=(0.0, 0.0))
    C.cyl("CenterPlatform", L.CENTER_RADIUS, L.CENTER_HEIGHT, loc=(0, 0, 0), material=M["tread"], verts=32, uv_tile=2.2, anchor="bottom")
    for i in range(16):
        a = 2 * math.pi * i / 16
        r = 4.2
        gbox(f"MarkRing_{i}", r * math.sin(a), -r * math.cos(a), 1.25, 0.26, 0.014, y0=0.018, yaw=-math.degrees(a), material=M["hazard"], uv_tile=0.9)
    # plaza corner neon pylons / billboards (decor, non-colliding) — give the plaza a skyline frame
    ac = wd["accent_color"]
    for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1))):
        px, pz = sx * 22.6, sz * 22.6
        gbox(f"DecoPlazaPylon_{i}", px, pz, 0.42, 0.42, 7.8, material=M["dark"], bevel=0.05, segments=1)
        gbox(f"NeonPlazaStrip_{i}a", px, pz - sz * 0.23, 0.14, 0.06, 5.2, y0=1.6, material=M["accent"])
        gbox(f"NeonPlazaStrip_{i}b", px + sx * 0.4, pz, 1.5, 0.16, 0.5, y0=6.6, material=M["accent"])
        gbox(f"NeonPlazaStrip_{i}c", px + sx * 0.95, pz + sz * 0.1, 0.7, 0.14, 2.6, y0=6.9, yaw=sx * sz * 28.0, material=M["accent_dim"])


# ----------------------------------------------------------------------------- zones
def build_zone_accents(z, M, wd):
    cx, cz = z["setpiece_x"], z["setpiece_z"]
    zx, zz = z["cx"], z["cz"]
    x0, z0, x1, z1 = z["x0"], z["z0"], z["x1"], z["z1"]
    theme = z["theme"]
    glow = {"dock": M["hazard"], "foundry": M["orange_glow"], "reef": M["cyan_glow"], "spire": M["violet_glow"], "cryo": M["frost_dim"], "core": M["red_glow"]}[theme]
    # border inlay strips (4 m in from the zone edge)
    for i, (px, pz, sx, sz) in enumerate(((cx, cz - 13.4, 26.8, 0.24), (cx, cz + 13.4, 26.8, 0.24), (cx - 13.4, cz, 0.24, 26.8), (cx + 13.4, cz, 0.24, 26.8))):
        gbox(f"ZoneGlow_{z['id']}_border{i}", px, pz, sx, sz, 0.014, y0=0.02, material=glow)
    # ring around the set piece
    rr = float(z.get("setpiece_r", 2.35)) + 1.25
    for i in range(20):
        a = 2 * math.pi * i / 20
        gbox(f"ZoneGlow_{z['id']}_ring{i}", cx + rr * math.sin(a), cz - rr * math.cos(a), 0.95, 0.18, 0.014, y0=0.02, yaw=-math.degrees(a), material=glow)
    if theme == "spire":
        for i in range(2):
            gbox(f"ZoneGlow_{z['id']}_grid{i}", zx, zz, 26.0 if i == 0 else 0.18, 0.18 if i == 0 else 26.0, 0.012, y0=0.019, material=M["accent_dim"])
    if theme == "foundry" and z.get("kind") != "street":
        for i in range(4):
            a = math.pi * 0.5 * i + math.pi * 0.25
            gbox(f"ZoneGlow_{z['id']}_ray{i}", cx + 2.2 * math.sin(a), cz - 2.2 * math.cos(a), 0.4, 6.6, 0.016, y0=0.02, yaw=-math.degrees(a), material=M["orange_glow"])
    if theme == "foundry" and z.get("kind") == "street":
        # molten gutter strips along both sides of the corridor
        for sx in (-1, 1):
            gbox(f"ZoneGlow_{z['id']}_gutter{sx}", zx, zz + sx * 3.9, 24.0, 0.2, 0.014, y0=0.02, material=M["orange_glow"])
    if theme == "reef":
        for sx in (-1, 1):
            for sz in (-1, 1):
                gbox(f"ZoneGlow_{z['id']}_tile{sx}{sz}", zx + sx * 4.4, zz + sz * 4.4 + 0.0, 2.6, 2.6, 0.012, y0=0.019, material=M["crystal"])
    if z.get("kind") == "street":
        # corridor centre line + icy lane edge strips
        gbox(f"ZoneGlow_{z['id']}_lane", zx + 1.0, zz, 0.16, 7.5, 0.012, y0=0.019, material=M["accent_dim"])
        gbox(f"ZoneGlow_{z['id']}_lane2", zx - 3.2, zz, 0.16, 7.5, 0.012, y0=0.019, material=M["accent_dim"])


def build_setpiece(z, M):
    cx, cz = z["setpiece_x"], z["setpiece_z"]
    zx, zz = z["cx"], z["cz"]
    r0 = float(z.get("setpiece_r", 2.35))
    k = r0 / 2.35
    sp = z["setpiece"]
    if sp == "crate_stack":
        gcyl(f"SetBase_{z['id']}", cx, cz, 2.35, 0.35, 0.0, M["tread"], verts=32, uv_tile=2.0)
        gbox(f"SetCrateA_{z['id']}", cx, cz, 3.9, 2.3, 1.3, y0=0.35, yaw=0.0, material=M["cont_orange"], uv_tile=3.4, bevel=0.05, segments=2)
        gbox(f"SetCrateB_{z['id']}", cx + 0.1, cz, 3.5, 2.2, 1.3, y0=1.65, yaw=14.0, material=M["cont_teal"], uv_tile=3.4, bevel=0.05, segments=2)
        gbox(f"SetCrateCorner_{z['id']}", cx - 1.75, cz - 1.0, 0.32, 0.32, 2.5, y0=0.35, material=M["rust"], uv_tile=0.8, bevel=0.03, segments=1)
        gbox(f"SetCrateCorner2_{z['id']}", cx + 1.75, cz + 1.0, 0.32, 0.32, 2.5, y0=0.35, material=M["rust"], uv_tile=0.8, bevel=0.03, segments=1)
        gbox(f"NeonSet_{z['id']}", cx, cz - 1.53, 2.2, 0.05, 0.2, y0=2.62, material=M["accent"])
    elif sp == "furnace":
        gcyl(f"SetBase_{z['id']}", cx, cz, 2.35 * k, 0.5 * k, 0.0, M["dark"], verts=32)
        H.loft(f"SetFurnace_{z['id']}", [
            H.zring(0.5 * k, 2.15 * k, 2.15 * k, 2.2, x=cx, y=-cz), H.zring(1.2 * k, 2.25 * k, 2.25 * k, 2.2, x=cx, y=-cz),
            H.zring(2.2 * k, 2.05 * k, 2.05 * k, 2.2, x=cx, y=-cz), H.zring(2.85 * k, 1.75 * k, 1.75 * k, 2.2, x=cx, y=-cz),
            H.zring(3.0 * k, 1.45 * k, 1.45 * k, 2.2, x=cx, y=-cz),
        ], seg=36, material=M["dark"], uv_tile=2.2, subsurf=0)
        for i, (zz_, rr) in enumerate(((0.95, 2.27), (1.65, 2.22), (2.34, 2.03))):
            H.loft(f"SetFurnaceGlow{i}_{z['id']}", [
                H.zring(zz_ * k, rr * k, rr * k, 2.2, x=cx, y=-cz), H.zring((zz_ + 0.16) * k, rr * k, rr * k, 2.2, x=cx, y=-cz),
            ], seg=36, material=M["orange_glow"], cap_start=False, cap_end=False)
        gcyl(f"SetFurnaceCore_{z['id']}", cx, cz, 1.25 * k, 0.1 * k, 2.98 * k, M["orange_glow"], verts=28)
        # smokestacks: zone-corner pair for the arena, flanking pair for the street corridor
        if k > 0.9:
            stack_pos = [(zx + sx * 12.8, zz) for sx in (-1, 1)]
            sh = 9.5
        else:
            stack_pos = [(cx, cz + 2.35), (cx, cz - 2.35)]
            sh = 7.5
        for si, (sx_, sz_) in enumerate(stack_pos):
            gcyl(f"DecoStack{si}_{z['id']}", sx_, sz_, 0.46, sh, 0.0, M["dark"], verts=20, uv_tile=2.0)
            gcyl(f"NeonStack{si}_{z['id']}", sx_, sz_, 0.52, 0.3, sh - 1.0, M["orange_glow"], verts=20)
            gcyl(f"NeonStackTop{si}_{z['id']}", sx_, sz_, 0.38, 0.08, sh, M["orange_glow"], verts=18)
    elif sp == "crystal":
        gcyl(f"SetBase_{z['id']}", cx, cz, 2.35, 0.35, 0.0, M["dark"], verts=28)
        clusters = [(0.0, 0.0, 3.0, 1.05, 0.0, 0.0), (-1.2, 0.5, 2.1, 0.6, 10.0, -18.0), (1.1, 0.6, 1.8, 0.55, 12.0, 20.0),
                    (0.5, -1.25, 2.4, 0.6, -16.0, 8.0), (-0.8, -1.0, 1.6, 0.5, -14.0, -16.0), (1.35, -0.7, 1.4, 0.42, -8.0, 28.0)]
        for i, (dx, dz, h, r, rx, rz) in enumerate(clusters):
            rings = [H.zring(0.0, r, r, 5.0), H.zring(h * 0.55, r * 0.88, r * 0.88, 5.0), H.zring(h * 0.86, r * 0.5, r * 0.5, 5.0), H.zring(h, 0.03, 0.03, 5.0)]
            H.loft(f"SetCrystal{i}_{z['id']}", rings, seg=12, material=M["crystal"], loc=(cx + dx, -(cz + dz), 0.3 + (0.35 if i == 0 else 0.0)), rot=(math.radians(rx), math.radians(rz), 0.3 * i), cap_start=True, cap_end=True)
        gcyl(f"SetCrystalCore_{z['id']}", cx, cz, 0.42, 2.85, 0.35, M["cyan_glow"], verts=10, r2=0.16)
    elif sp == "obelisk":
        gcyl(f"SetBase_{z['id']}", cx, cz, 2.35 * k, 0.4 * k, 0.0, M["obsidian"], verts=8, yaw=22.5)
        H.loft(f"SetObelisk_{z['id']}", [
            H.zring(0.4 * k, 1.55 * k, 1.55 * k, 4.0, x=cx, y=-cz, twist=math.radians(45)),
            H.zring(1.4 * k, 1.35 * k, 1.35 * k, 4.0, x=cx, y=-cz, twist=math.radians(45)),
            H.zring(2.85 * k, 1.0 * k, 1.0 * k, 4.0, x=cx, y=-cz, twist=math.radians(45)),
            H.zring(3.0 * k, 0.82 * k, 0.82 * k, 4.0, x=cx, y=-cz, twist=math.radians(45)),
        ], seg=4, material=M["obsidian"], cap_end=True)
        for i in range(4):
            a = math.radians(45 + i * 90)
            gbox(f"NeonObelisk{i}_{z['id']}", cx + 1.5 * k * math.sin(a), cz + 1.5 * k * math.cos(a), 0.14, 0.06, 2.1 * k, y0=0.75 * k, yaw=math.degrees(a), material=M["violet_glow"])
        gcyl(f"NeonObeliskTop_{z['id']}", cx, cz, 0.55 * k, 0.12 * k, 3.0 * k, M["violet_glow"], verts=20)
        C.sphere(f"DecoOrb_{z['id']}", 0.38 * k, loc=(cx, -cz, 3.75 * k), material=M["violet_glow"], segments=20, rings=12)
        C.torus(f"DecoOrbRing_{z['id']}", 0.72 * k, 0.05 * k, loc=(cx, -cz, 3.75 * k), rot=(math.radians(70), 0.2, 0.0), material=M["accent_dim"], seg=28, ring=8)
    elif sp == "cryotank":
        gcyl(f"SetBase_{z['id']}", cx, cz, 2.35 * k, 0.45 * k, 0.0, M["dark"], verts=32)
        H.loft(f"SetCryoTank_{z['id']}", [
            H.zring(0.45 * k, 1.85 * k, 1.85 * k, 2.0, x=cx, y=-cz), H.zring(1.1 * k, 2.05 * k, 2.05 * k, 2.0, x=cx, y=-cz),
            H.zring(2.45 * k, 2.05 * k, 2.05 * k, 2.0, x=cx, y=-cz), H.zring(2.82 * k, 1.55 * k, 1.55 * k, 2.0, x=cx, y=-cz),
            H.zring(3.0 * k, 1.1 * k, 1.1 * k, 2.0, x=cx, y=-cz),
        ], seg=32, material=M["ice_steel"], uv_tile=2.4)
        for i, zz_ in enumerate((0.8, 1.75, 2.6)):
            rr = (2.06 if i < 2 else 1.9) * k
            H.loft(f"SetCryoBand{i}_{z['id']}", [H.zring(zz_ * k, rr, rr, 2.0, x=cx, y=-cz), H.zring((zz_ + 0.18) * k, rr, rr, 2.0, x=cx, y=-cz)], seg=32, material=M["dark"], cap_start=False, cap_end=False)
        for i in range(4):
            a = math.radians(45 + i * 90)
            gbox(f"NeonCryo{i}_{z['id']}", cx + 2.02 * k * math.sin(a), cz + 2.02 * k * math.cos(a), 0.26, 0.08, 1.5 * k, y0=1.05 * k, yaw=math.degrees(a), material=M["frost"])
        gcyl(f"NeonCryoTop_{z['id']}", cx, cz, 0.45 * k, 0.08 * k, 2.98 * k, M["frost"], verts=24)
        C.cyl(f"SetCryoValve_{z['id']}", 0.22 * k, 0.5 * k, loc=(cx + 1.2 * k, -cz, 3.1 * k), material=M["dark"], verts=18)
    elif sp == "reactor":
        gcyl(f"SetBase_{z['id']}", cx, cz, 2.35, 0.5, 0.0, M["dark"], verts=10, yaw=18.0)
        H.loft(f"SetReactorCore_{z['id']}", [
            H.zring(0.5, 0.85, 0.85, 2.0, x=cx, y=-cz), H.zring(1.3, 0.68, 0.68, 2.0, x=cx, y=-cz),
            H.zring(2.1, 0.82, 0.82, 2.0, x=cx, y=-cz), H.zring(2.75, 0.62, 0.62, 2.0, x=cx, y=-cz), H.zring(3.0, 0.45, 0.45, 2.0, x=cx, y=-cz),
        ], seg=24, material=M["red_glow"])
        for i in range(3):
            a = math.radians(30 + i * 120)
            px, pz = cx + 1.55 * math.sin(a), cz + 1.55 * math.cos(a)
            H.loft(f"SetReactorProng{i}_{z['id']}", [
                H.zring(0.5, 0.3, 0.3, 3.0, x=px, y=-pz), H.zring(1.6, 0.24, 0.24, 3.0, x=px, y=-pz),
                H.zring(2.6, 0.2, 0.2, 3.0, x=cx + 1.22 * math.sin(a), y=-(cz + 1.22 * math.cos(a))),
                H.zring(3.0, 0.12, 0.12, 3.0, x=cx + 1.0 * math.sin(a), y=-(cz + 1.0 * math.cos(a))),
            ], seg=10, material=M["dark"], uv_tile=1.5)
        for i, zz_ in enumerate((1.1, 1.9, 2.6)):
            C.torus(f"SetReactorRing{i}_{z['id']}", 1.02 - i * 0.08, 0.085, loc=(cx, -cz, zz_), material=M["dark"], seg=26, ring=8, rot=(0, 0, 0))
        gcyl(f"NeonReactorTop_{z['id']}", cx, cz, 0.5, 0.08, 3.0, M["red_glow"], verts=20)


def build_zone_signs(w, M):
    for i, sg in enumerate(w["signs"]):
        # sign strip over the zone edge: two posts + glowing board (decor, non-colliding)
        x, z = sg["x"], sg["z"]
        is_sw = z > 0
        for sx in (-3.6, 3.6):
            gbox(f"DecoSignPost{i}_{sx}", x + sx, z, 0.22, 0.22, 5.6, material=M["dark"], bevel=0.03, segments=1)
        gbox(f"SignBoard{i}", x, z, 8.4, 0.26, 1.35, y0=4.3, material=M["dark"], bevel=0.05, segments=1)
        gbox(f"NeonSignBar{i}a", x, z + (0.15 if is_sw else -0.15), 7.6, 0.05, 0.22, y0=5.2, material=M["accent"])
        gbox(f"NeonSignBar{i}b", x, z + (0.15 if is_sw else -0.15), 7.6, 0.05, 0.10, y0=4.62, material=M["accent_dim"])
        gbox(f"NeonSignGlyph{i}a", x - 1.6, z + (0.16 if is_sw else -0.16), 0.9, 0.05, 0.42, y0=4.76, material=M["hazard"])
        gbox(f"NeonSignGlyph{i}b", x + 0.6, z + (0.16 if is_sw else -0.16), 1.8, 0.05, 0.24, y0=4.85, material=M["hazard"])


# ----------------------------------------------------------------------------- buildings + skyline
def build_building(i, b, M):
    x, z, sx, sz, h = b["x"], b["z"], b["sx"], b["sz"], b["h"]
    style = b["style"]
    facade = M["warehouse"] if style == "warehouse" else M["facades"][b["facade"]]
    uv_tile = 7.0 if style == "warehouse" else 17.0
    ox = (b["seed"] % 7) * 0.37
    gbox(f"Bldg_{i}", x, z, sx, sz, h, material=facade, uv_tile=uv_tile, uv_offset=(ox, 0.0), bevel=0.14, segments=1)
    # parapet + roof trim
    gbox(f"BldgTrim_{i}", x, z, sx + 0.3, sz + 0.3, 0.55, y0=h - 0.1, material=M["dark"], bevel=0.06, segments=1)
    # vertical neon accent strips on two faces (decor)
    ac_m = M["accent"] if b["seed"] % 3 == 0 else M["accent_dim"]
    side = 1.0 if b["seed"] % 2 == 0 else -1.0
    gbox(f"NeonBldg_{i}a", x + sx * 0.5 + 0.06, z + side * (sz * 0.5 - 0.9), 0.08, 0.32, min(h - 2.2, 9.0), y0=2.0, material=ac_m)
    gbox(f"NeonBldg_{i}b", x - side * (sx * 0.5 - 1.2), z - sz * 0.5 - 0.06, 0.32, 0.08, min(h - 3.0, 6.0), y0=3.0, material=ac_m)
    # rooftop clutter (non-colliding)
    rng = random.Random(b["seed"])
    for k in range(rng.randint(1, 3)):
        rx = x + rng.uniform(-sx * 0.3, sx * 0.3)
        rz = z + rng.uniform(-sz * 0.3, sz * 0.3)
        rw = rng.uniform(1.4, 2.8)
        gbox(f"RoofUnit_{i}_{k}", rx, rz, rw, rw * rng.uniform(0.7, 1.3), rng.uniform(0.9, 1.8), y0=h, material=M["dark"], bevel=0.05, segments=1)
    if h > 12.0:
        gbox(f"RoofAntenna_{i}", x + rng.uniform(-sx * 0.25, sx * 0.25), z + rng.uniform(-sz * 0.25, sz * 0.25), 0.12, 0.12, rng.uniform(2.5, 5.0), y0=h, material=M["rust"])
    # warehouse roller doors + hazard sign (decor)
    if style == "warehouse":
        gbox(f"RoofDoor_{i}", x, z + sz * 0.5 + 0.04, min(sx * 0.5, 4.4), 0.08, 4.0, y0=0.05, material=M["hazard"])
        gbox(f"NeonWarehouse_{i}", x, z - sz * 0.5 - 0.06, min(sx * 0.6, 6.0), 0.06, 0.4, y0=h - 1.2, material=M["accent"])


def build_skyline(w, wd, M, rng):
    half = w["half"]
    mode = wd["skyline"]
    fac_names = wd["facades"]
    # dark outer ground apron so distant towers stand on something
    gbox("SkylineGround", 0, 0, 420.0, 420.0, 0.3, y0=-0.32, material=M["road"], uv_tile=20.0)
    n = 0
    for gx in range(-4, 5):
        for gz in range(-4, 5):
            bx, bz = gx * 34.0 + rng.uniform(-7, 7), gz * 34.0 + rng.uniform(-7, 7)
            if max(abs(bx), abs(bz)) < half + 12.0 or max(abs(bx), abs(bz)) > 150.0:
                continue
            if rng.random() < 0.18:
                continue
            if mode == "spires":
                sx = rng.uniform(6.0, 13.0)
                sz = rng.uniform(6.0, 13.0)
                h = rng.uniform(28.0, 95.0)
            elif mode == "elevator":
                sx = rng.uniform(9.0, 18.0)
                sz = rng.uniform(9.0, 18.0)
                h = rng.uniform(26.0, 105.0)
            else:
                sx = rng.uniform(11.0, 22.0)
                sz = rng.uniform(11.0, 22.0)
                h = rng.uniform(24.0, 98.0)
            fm = M["facades"][fac_names[n % len(fac_names)]] if rng.random() < 0.75 else M["dark"]
            gbox(f"Skyline_{n}", bx, bz, sx, sz, h, material=fm, uv_tile=22.0, uv_offset=(rng.random(), 0.0))
            if rng.random() < 0.45:
                gbox(f"NeonSkyline_{n}", bx, bz, sx + 0.4, 0.5, 0.5, y0=h - rng.uniform(1.0, 6.0), material=M["accent"] if rng.random() < 0.6 else M["accent_dim"])
            n += 1
    # world landmark
    if mode == "spires":
        # giant alien crystal spires behind the NE/NW corners
        for i, (bx, bz, h, r) in enumerate(((-84.0, -96.0, 120.0, 9.0), (-104.0, -74.0, 88.0, 7.0), (92.0, 96.0, 105.0, 8.0), (112.0, 72.0, 78.0, 6.0))):
            rings = [H.zring(-0.3, r, r, 5.0), H.zring(h * 0.45, r * 0.7, r * 0.7, 5.0), H.zring(h * 0.82, r * 0.34, r * 0.34, 5.0), H.zring(h, 0.25, 0.25, 5.0)]
            H.loft(f"SkylineSpire{i}", rings, seg=7, material=M["crystal"], loc=(bx, -bz, 0.0), rot=(0, 0, 0.4 * i))
    elif mode == "elevator":
        # orbital elevator tether + massive reactor stacks
        gbox("SkylineElevator", 88.0, -88.0, 7.0, 7.0, 230.0, material=M["dark"], bevel=0.2, segments=1)
        for k in range(7):
            gbox(f"NeonElevator_{k}", 88.0, -88.0, 8.4, 8.4, 1.2, y0=14.0 + k * 28.0, material=M["frost"] if k % 2 == 0 else M["accent_dim"])
        for i, (bx, bz) in enumerate(((-92.0, 90.0), (-110.0, 70.0), (94.0, 96.0))):
            gcyl(f"SkylineStack{i}", bx, bz, 9.0, 130.0, 0.0, M["dark"], verts=18, uv_tile=6.0, r2=6.0)
            gcyl(f"NeonStackTop{i}", bx, bz, 6.2, 2.0, 130.0, M["orange_glow"], verts=18)
    else:
        # arcology megatower + sky bridges behind the map
        gbox("SkylineMega", -88.0, 88.0, 26.0, 26.0, 150.0, material=M["facades"][fac_names[0]], uv_tile=24.0)
        gbox("SkylineMegaCap", -88.0, 88.0, 20.0, 20.0, 22.0, y0=150.0, material=M["dark"])
        gbox("NeonMegaA", -88.0, 101.2, 24.0, 0.6, 1.2, y0=64.0, material=M["accent"])
        gbox("NeonMegaB", -88.0, 101.2, 24.0, 0.6, 1.2, y0=118.0, material=M["accent"])
        gbox("SkylineBridge", -66.0, 74.0, 40.0, 5.0, 4.0, y0=42.0, material=M["dark"])
        gbox("NeonBridge", -66.0, 74.0 + 2.6, 40.0, 0.3, 0.5, y0=43.2, material=M["accent"])


# ----------------------------------------------------------------------------- perimeter wall
def build_perimeter(w, wd, M):
    H = L.HALF
    wh = L.WALL_HEIGHT
    wall_m = M["wall"]
    gbox("Wall_N", 0, -(H + 0.7), 2 * H + 4.0, 1.4, wh, material=wall_m, uv_tile=3.0, bevel=0.06, segments=1)
    gbox("Wall_S", 0, (H + 0.7), 2 * H + 4.0, 1.4, wh, material=wall_m, uv_tile=3.0, bevel=0.06, segments=1)
    gbox("Wall_E", (H + 0.7), 0, 1.4, 2 * H + 4.0, wh, material=wall_m, uv_tile=3.0, bevel=0.06, segments=1)
    gbox("Wall_W", -(H + 0.7), 0, 1.4, 2 * H + 4.0, wh, material=wall_m, uv_tile=3.0, bevel=0.06, segments=1)
    # skirting + caps
    for name, cx, cz, sx, sz, h, y0 in (
        ("Skirt_N", 0, -(H - 0.05), 2 * H, 0.3, 0.8, 0.0), ("Skirt_S", 0, H - 0.05, 2 * H, 0.3, 0.8, 0.0),
        ("Skirt_E", H - 0.05, 0, 0.3, 2 * H, 0.8, 0.0), ("Skirt_W", -(H - 0.05), 0, 0.3, 2 * H, 0.8, 0.0),
        ("Cap_N", 0, -(H + 0.7), 2 * H + 4.4, 1.9, 0.3, wh), ("Cap_S", 0, H + 0.7, 2 * H + 4.4, 1.9, 0.3, wh),
        ("Cap_E", H + 0.7, 0, 1.9, 2 * H + 4.4, 0.3, wh), ("Cap_W", -(H + 0.7), 0, 1.9, 2 * H + 4.4, 0.3, wh),
    ):
        gbox(name, cx, cz, sx, sz, h, y0=y0, material=M["rust"], uv_tile=2.0, bevel=0.04, segments=1)
    # buttresses every 10 m + glowing accent strip at the top inner face
    k = 0
    for t in range(-50, 51, 10):
        if abs(abs(t) - 28.0) < 6.0:
            continue  # leave the road exits clear
        for side in (-1, 1):
            gbox(f"Buttress_N{k}_{side}", t, -(H - 0.25), 0.6, 0.6, wh, material=M["rust"], uv_tile=2.0, bevel=0.04, segments=1)
            gbox(f"Buttress_S{k}_{side}", t, H - 0.25, 0.6, 0.6, wh, material=M["rust"], uv_tile=2.0, bevel=0.04, segments=1)
            gbox(f"Buttress_E{k}_{side}", H - 0.25, t, 0.6, 0.6, wh, material=M["rust"], uv_tile=2.0, bevel=0.04, segments=1)
            gbox(f"Buttress_W{k}_{side}", -(H - 0.25), t, 0.6, 0.6, wh, material=M["rust"], uv_tile=2.0, bevel=0.04, segments=1)
        k += 1
    # pipes along the walls (high up)
    C.cyl("Pipe_N", 0.16, 2 * H, loc=(0, H - 0.1, wh - 1.4), axis="x", material=M["rust"], verts=10, uv_tile=2.0)
    C.cyl("Pipe_S", 0.16, 2 * H, loc=(0, -(H - 0.1), wh - 1.4), axis="x", material=M["rust"], verts=10, uv_tile=2.0)
    C.cyl("Pipe_E", 0.16, 2 * H, loc=(H - 0.1, 0, wh - 1.4), axis="y", material=M["rust"], verts=10, uv_tile=2.0)
    C.cyl("Pipe_W", 0.16, 2 * H, loc=(-(H - 0.1), 0, wh - 1.4), axis="y", material=M["rust"], verts=10, uv_tile=2.0)
    # road-exit barricades: heavy hazard gate frames with red "sealed" lights (decor)
    for side in (-1, 1):
        for lane in (-1, 1):
            ex, ez = 28.0 * lane, side * (H - 0.4)
            gbox(f"DecoRoadGateN_{side}_{lane}", ex, ez, 7.4, 0.5, 5.4, yaw=0.0, material=M["dark"], bevel=0.08, segments=1)
            gbox(f"NeonRoadGateN_{side}_{lane}", ex, ez - side * 0.3, 6.2, 0.08, 0.34, y0=4.1, material=M["red_glow"])
            gbox(f"NeonRoadGateN2_{side}_{lane}", ex, ez - side * 0.3, 6.2, 0.08, 0.16, y0=0.9, material=M["hazard"])
            ex, ez = side * (H - 0.4), 28.0 * lane
            gbox(f"DecoRoadGateE_{side}_{lane}", ex, ez, 0.5, 7.4, 5.4, material=M["dark"], bevel=0.08, segments=1)
            gbox(f"NeonRoadGateE_{side}_{lane}", ex - side * 0.3, ez, 0.08, 6.2, 0.34, y0=4.1, material=M["red_glow"])
            gbox(f"NeonRoadGateE2_{side}_{lane}", ex - side * 0.3, ez, 0.08, 6.2, 0.16, y0=0.9, material=M["hazard"])


def _obj_gz(name, o):
    from mathutils import Vector
    cs = [o.matrix_world @ Vector(c) for c in o.bound_box]
    cx = sum(p.x for p in cs) / 8.0
    cy = sum(p.y for p in cs) / 8.0
    return cx, -cy


def _chunk_for(o):
    n = o.name
    gx, gz = _obj_gz(n, o)
    if n.startswith(("Skyline", "NeonSkyline", "NeonElevator", "NeonStackTop", "SkylineMega", "NeonMega", "NeonBridge")):
        return "Chunk_Skyline"
    if n.startswith(("Wall_", "Skirt_", "Cap_", "Buttress_", "Pipe_", "DecoRoadGate", "NeonRoadGate")):
        return "Chunk_Walls"
    if n.startswith("Lamp"):
        return "Chunk_Lamps"
    if n.startswith(("Floor", "Road", "Lane", "LaneEW", "LaneNS", "Cross", "PlazaPave", "SkylineGround")):
        return "Chunk_Ground"
    if abs(gx) <= 24.5 and abs(gz) <= 24.5:
        return "Chunk_Plaza"
    if gx < -31.5 and gz > 31.5:
        return "Chunk_ZoneSW"
    if gx > 31.5 and gz < -31.5:
        return "Chunk_ZoneNE"
    return "Chunk_City"


def merge_world_chunks():
    """Applies modifiers and joins all static meshes into ~10 region chunks (one MeshInstance
    per chunk in Godot -> ~60 draw calls instead of 2500+). Collision comes from layout OBBs."""
    import bpy
    bpy.context.view_layer.update()
    chunks = {}
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH":
            chunks.setdefault(_chunk_for(o), []).append(o)
    for cname, objs in chunks.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.hide_viewport = False
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.convert(target="MESH")
        bpy.context.view_layer.objects.active = objs[0]
        for o in objs:
            o.select_set(True)
        bpy.ops.object.join()
        joined = bpy.context.view_layer.objects.active
        joined.name = cname
        joined.data.name = cname
        joined.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    print("merged chunks:", ", ".join(f"{k}={len(v)}" for k, v in sorted(chunks.items())))


def build_world_file(wid, emit=False):
    w = L.build_world(wid)
    wd = L.WORLD_DEFS[wid]
    C.reset_scene()
    M = build_materials(wd, wid)
    build_ground(w, wd, M)
    build_plaza(w, wd, M)
    for i, (x, z, yaw, variant) in enumerate(w["containers"]):
        build_container(i, x, z, yaw, variant, M)
    for i, (x, z, yaw) in enumerate(w["barriers"]):
        build_barrier(i, x, z, yaw, M)
    for i, (x, z, yaw, sc) in enumerate(w["crates"]):
        build_crate(i, x, z, yaw, sc, M)
    for i, (x, z) in enumerate(w["pillars"]):
        build_pillar(i, x, z, M)
    for pi, (px, pz, sx, sz, top) in enumerate(w["platforms"]):
        build_platform(pi, px, pz, sx, sz, top, M)
    for z in w["zones"]:
        build_zone_accents(z, M, wd)
        build_setpiece(z, M)
    build_zone_signs(w, M)
    for i, l in enumerate(w["lamps"]):
        build_lamp(i, l, M)
    for i, b in enumerate(w["buildings"]):
        build_building(i, b, M)
    build_skyline(w, wd, M, random.Random(wd["seed"] + 5))
    build_perimeter(w, wd, M)
    merge_world_chunks()
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(BLEND_DIR, exist_ok=True)
    C.save_blend(os.path.join(BLEND_DIR, f"world_{wid}.blend"))
    C.export_glb(os.path.join(OUT_DIR, f"world_{wid}.glb"))


def build_all():
    for wid in L.WORLD_DEFS:
        build_world_file(wid)
    L.emit_gdscript(GD)


if __name__ == "__main__":
    build_all()
