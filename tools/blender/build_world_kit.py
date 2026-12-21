"""Builds the runtime world kits for the procedural districts (v3.0):
assets/models/worlds/kit_{arc9,kepler,vesta}.glb

Each kit contains ~24 single-mesh modules (unit footprints, real-size props, set pieces and a
landmark) that scripts/arena/arena.gd instances with MultiMesh per region chunk. Materials and
textures are the project's own procedural env maps (same palette as the static fallback worlds).

Run:  blender --background --python tools/blender/build_world_kit.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import common as C
import layout as L
import build_arena as BA

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "models", "worlds")
BLEND_DIR = os.path.join(ROOT, "art", "blender", "worlds")

_PARTS = []


def reset_parts():
    global _PARTS
    _PARTS = []


def _ob(o):
    _PARTS.append(o)
    return o


def gb(sx, sz, h, x=0.0, z=0.0, y0=0.0, yaw=0.0, mat=None, uv=0.0, bevel=0.0, anchor="bottom"):
    return _ob(
        C.box(
            "p_%d" % len(_PARTS),
            (sx, sz, h),
            loc=(x, -z, y0),
            rot=(0.0, 0.0, C.rad(yaw)),
            material=mat,
            bevel=bevel,
            uv_tile=uv,
            anchor=anchor,
        )
    )


def gc(r, h, x=0.0, z=0.0, y0=0.0, mat=None, uv=0.0, verts=20, r2=None, yaw=0.0, anchor="bottom"):
    return _ob(
        C.cyl(
            "p_%d" % len(_PARTS),
            r,
            h,
            loc=(x, -z, y0),
            rot=(0.0, 0.0, C.rad(yaw)),
            material=mat,
            verts=verts,
            radius2=r2,
            uv_tile=uv,
            uv_around=2.0 if uv > 0 else 1.0,
            anchor=anchor,
        )
    )


def gs(r, x=0.0, z=0.0, y0=0.0, mat=None, seg=16, rings=10):
    return _ob(
        C.sphere("p_%d" % len(_PARTS), r, loc=(x, -z, y0), material=mat, segments=seg, rings=rings, anchor="center")
    )


def gt(major, minor, x=0.0, z=0.0, y0=0.0, mat=None, seg=24, ring=8):
    return _ob(
        C.torus("p_%d" % len(_PARTS), major, minor, loc=(x, -z, y0), material=mat, seg=seg, ring=ring)
    )


def finish_module(name):
    global _PARTS
    if not _PARTS:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in _PARTS:
        o.select_set(True)
    bpy.context.view_layer.objects.active = _PARTS[0]
    if len(_PARTS) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.name = name
    obj.data.name = name
    _PARTS = []
    return obj


def make_materials(pid, wd, M):
    lanes = {"arc9": ((0.02, 0.05, 0.075), (0.10, 0.06, 0.04), (0.06, 0.07, 0.09)),
             "kepler": ((0.02, 0.20, 0.24), (0.06, 0.32, 0.30), (0.42, 0.5, 0.56)),
             "vesta": ((0.02, 0.035, 0.065), (0.30, 0.42, 0.58), (0.30, 0.36, 0.44))}[pid]
    K = {}
    wcol = (lanes[0][0] * 0.42, lanes[0][1] * 0.38, lanes[0][2] * 0.46)
    K["water"] = C.mat("KitWater", wcol, 0.38, 0.2)
    K["abyss"] = C.mat("KitAbyss", (0.006, 0.01, 0.022), 0.2, 0.2, emission=(0.02, 0.05, 0.12), emission_strength=0.5)
    K["ice"] = C.tex_mat("KitIce", "env/concrete_floor_albedo.png", "env/concrete_floor_normal.png",
                         roughness=0.26, metallic=0.18, tint=(1.35, 1.85, 2.3))
    K["island"] = C.tex_mat("KitIsland", "env/asphalt_albedo.png", "env/asphalt_normal.png",
                            roughness=0.72, metallic=0.08, tint=lanes[2])
    K["terrace"] = C.tex_mat("KitTerrace", "env/concrete_floor_albedo.png", None,
                             roughness=0.8, metallic=0.05, tint=(0.65, 0.75, 0.85))
    K["skyring"] = C.mat("KitSkyRing", (0.55, 0.85, 0.95), 0.0, 0.4, emission=(0.45, 0.78, 0.92), emission_strength=1.6)
    K["crystal"] = C.mat("KitCrystal", (0.12, 0.5, 0.6), 0.35, 0.12, emission=(0.15, 0.7, 0.85), emission_strength=0.55)
    K["glow_orange"] = C.mat("KitGlowOrange", (1.0, 0.5, 0.12), 0.0, 0.4, emission=(1.0, 0.48, 0.12), emission_strength=2.6)
    K["glow_cyan"] = C.mat("KitGlowCyan", (0.2, 0.85, 1.0), 0.0, 0.4, emission=(0.2, 0.85, 1.0), emission_strength=2.6)
    K["glow_violet"] = C.mat("KitGlowViolet", (0.72, 0.35, 1.0), 0.0, 0.4, emission=(0.72, 0.35, 1.0), emission_strength=2.6)
    K["glow_red"] = C.mat("KitGlowRed", (1.0, 0.28, 0.16), 0.0, 0.4, emission=(1.0, 0.26, 0.14), emission_strength=2.8)
    return K


def build_kit(pid):
    wd = L.WORLD_DEFS[pid]
    C.reset_scene()
    M = BA.build_materials(wd, pid)
    K = make_materials(pid, wd, M)
    fac_names = list(wd["facades"])
    fac_mats = [M["facades"][n] for n in fac_names]
    accent = M["accent"]
    lamp = M["accent"] if pid == "kepler" else M["accent"]
    cont_a = {"arc9": M["cont_orange"], "kepler": M["cont_pearl"], "vesta": M["cont_ice"]}[pid]
    cont_b = {"arc9": M["cont_teal"], "kepler": M["cont_teal"], "vesta": M["cont_rust"]}[pid]
    ground_mat = {"arc9": M["floor"], "kepler": K["island"], "vesta": K["ice"]}[pid]

    # ---- ground / water / slabs ----
    reset_parts()
    gb(1.0, 1.0, 1.0, mat=ground_mat, uv=0.034)
    finish_module("Ground")
    reset_parts()
    gb(1.0, 1.0, 0.04, mat=K["water"], uv=0.18, anchor="center")
    finish_module("Water")
    reset_parts()
    gb(1.0, 1.0, 0.06, mat=K["abyss"], uv=0.1, anchor="center")
    finish_module("Abyss")
    reset_parts()
    # slab is a 1 x 0.2 x 1 centred deck (platforms, bridges, ramps)
    _ob(C.box("p_slab", (1.0, 1.0, 0.2), loc=(0, 0, 0), material=M["tread"], uv_tile=0.55, anchor="center"))
    finish_module("Slab")
    reset_parts()
    for e in (-1, 1):
        gb(1.0, 0.12, 0.03, x=0.0, z=e * 0.42, y0=0.11, mat=M["hazard"], uv=0.5)
    finish_module("RailAccent")
    reset_parts()
    gb(1.0, 0.3, 0.3, mat=M["wall"], uv=0.4, anchor="center")
    finish_module("Roof")
    reset_parts()
    gb(1.0, 1.0, 0.05, mat=accent, uv=0.2, anchor="center")
    finish_module("GlowStrip")
    # island / terrace unit cylinders (radius 0.5 so scale x/z = diameter)
    reset_parts()
    gc(0.5, 1.0, mat=ground_mat, uv=0.14, verts=28)
    finish_module("Island")
    reset_parts()
    gc(0.5, 1.0, mat=K["terrace"] if pid != "arc9" else M["floor"], uv=0.14, verts=28)
    finish_module("Terrace")

    # ---- buildings: 4 facade variants (unit footprint, scaled per instance) ----
    for fi in range(4):
        reset_parts()
        gb(1.0, 1.0, 1.0, mat=fac_mats[fi % len(fac_mats)], uv=1.2, bevel=0.015)
        # thin roof trim + parapet (scaled with building, visible silhouette)
        gb(1.01, 1.01, 0.018, y0=0.985, mat=M["dark"], uv=0.5)
        finish_module("Bld%d" % fi)

    # ---- container (real size 6.2 x 2.5 x 2.6) ----
    for cname, cmat in (("Container", cont_a), ("ContainerB", cont_b)):
        reset_parts()
        gb(6.2, 2.5, 2.34, y0=0.08, mat=cmat, uv=3.6, bevel=0.05)
        for lx in (-3.0, 3.0):
            for lz in (-1.18, 1.18):
                gb(0.3, 0.22, 2.44, x=lx, z=lz, y0=0.06, mat=M["rust"], uv=0.8)
        gb(6.32, 2.6, 0.12, y0=2.44, mat=M["rust"], uv=1.0)
        finish_module(cname)
    # ---- barrier (3.2 x 0.55 x 1.1) ----
    reset_parts()
    gb(3.2, 0.55, 0.96, mat=M["floor"], uv=2.0, bevel=0.04)
    gb(3.24, 0.59, 0.14, y0=0.96, mat=M["hazard"], uv=1.1)
    finish_module("Barrier")
    # ---- crate (1.5 x 1.5 x 1.35) ----
    reset_parts()
    gb(1.5, 1.5, 1.35, mat=M["crate"], uv=1.5, bevel=0.04)
    finish_module("Crate")
    # ---- pillar (unit footprint, scaled) ----
    reset_parts()
    gb(1.0, 1.0, 1.0, mat=M["rust"], uv=0.5, bevel=0.02)
    finish_module("Pillar")

    # ---- lamp (real size, ~6.2 m tall) ----
    reset_parts()
    gb(0.46, 0.46, 0.5, mat=M["dark"], uv=1.0)
    gc(0.09, 6.0, y0=0.4, mat=M["rust"], uv=1.5, verts=10)
    gb(0.14, 1.1, 0.14, x=0.0, z=0.45, y0=5.95, mat=M["dark"])
    gb(0.62, 0.42, 0.2, x=0.0, z=0.92, y0=5.86, mat=M["dark"])
    gb(0.5, 0.32, 0.06, x=0.0, z=0.92, y0=5.82, mat=lamp)
    finish_module("Lamp")

    # ---- gate pylon pair (local X spans the gate, faces +Z / -Z) ----
    reset_parts()
    for sx in (-1.25, 1.25):
        gb(0.34, 0.34, 2.4, x=sx, y0=0.0, mat=M["dark"], uv=1.0)
        gb(0.42, 0.42, 0.25, x=sx, y0=2.35, mat=M["rust"], uv=1.0)
        gb(0.12, 0.36, 1.2, x=sx - 0.16 * (1 if sx > 0 else -1), y0=0.8, mat=accent)
    gb(2.8, 0.22, 0.2, y0=2.5, mat=M["dark"])
    gb(2.4, 0.1, 0.08, y0=2.44, mat=accent)
    finish_module("Gate")

    # ---- set pieces (6 themes, built at 2.35 m radius / 3 m tall base scale) ----
    # dock: crate stack
    reset_parts()
    gc(2.35, 0.35, mat=M["tread"], uv=2.0, verts=28)
    gb(3.9, 2.3, 1.3, y0=0.35, mat=M["cont_orange"], uv=3.0, bevel=0.05)
    gb(3.5, 2.2, 1.3, y0=1.65, yaw=14.0, mat=M["cont_teal"], uv=3.0, bevel=0.05)
    gb(2.2, 0.08, 0.22, z=-1.28, y0=2.62, mat=accent)
    for sx in (-1.7, 1.7):
        gb(0.3, 0.3, 2.5, x=sx, mat=M["rust"], uv=0.8)
    finish_module("Set_dock")
    # foundry furnace
    reset_parts()
    gc(2.35, 0.5, mat=M["dark"], uv=1.5, verts=28)
    gc(2.1, 2.3, y0=0.5, mat=M["dark"], uv=2.0, verts=28, r2=1.75)
    for yy in (0.95, 1.6, 2.25):
        gc(2.12 if yy < 2.0 else 1.9, 0.16, y0=yy, mat=K["glow_orange"], verts=24)
    gc(1.25, 0.65, y0=2.8, mat=K["glow_orange"], verts=20, r2=0.9)
    for sx in (-1.45, 1.45):
        gc(0.42, 4.3, x=sx, z=0.5, mat=M["dark"], uv=1.6, verts=14)
        gc(0.46, 0.3, x=sx, z=0.5, y0=4.0, mat=K["glow_orange"], verts=14)
        gc(0.38, 0.09, x=sx, z=0.5, y0=4.3, mat=K["glow_orange"], verts=14)
    finish_module("Set_foundry")
    # reef crystal cluster
    reset_parts()
    gc(2.35, 0.35, mat=M["dark"], uv=1.5, verts=28)
    for (dx, dz, hh, rr, r2) in (
        (0.0, 0.0, 3.0, 0.78, 0.12),
        (-1.15, 0.5, 2.2, 0.52, 0.08),
        (1.1, 0.6, 1.95, 0.46, 0.07),
        (0.45, -1.2, 2.45, 0.5, 0.09),
        (-0.85, -1.0, 1.65, 0.4, 0.06),
        (1.3, -0.7, 1.45, 0.34, 0.05),
    ):
        gc(rr, hh, x=dx, z=dz, y0=0.35, mat=K["crystal"], uv=1.2, verts=8, r2=r2, anchor="bottom")
    gc(0.3, 2.8, y0=0.35, mat=K["glow_cyan"], verts=8, r2=0.06)
    finish_module("Set_reef")
    # spire obelisk
    reset_parts()
    gc(2.35, 0.4, mat=M["obsidian"], uv=1.6, verts=8, yaw=22.5)
    gc(1.6, 2.7, y0=0.4, mat=M["obsidian"], uv=1.8, verts=4, r2=0.72, yaw=45.0)
    for i in range(4):
        a = C.rad(45.0 + i * 90.0)
        gb(0.14, 0.07, 2.1, x=1.45 * math.sin(a), z=1.45 * math.cos(a), y0=0.75, yaw=math.degrees(a), mat=K["glow_violet"])
    gc(0.5, 0.12, y0=3.1, mat=K["glow_violet"], verts=18)
    gs(0.36, y0=3.48, mat=K["glow_violet"], seg=16, rings=10)
    gt(0.68, 0.05, y0=3.48, mat=M["accent_dim"], seg=22, ring=6)
    finish_module("Set_spire")
    # cryo tank
    reset_parts()
    gc(2.35, 0.45, mat=M["dark"], uv=1.5, verts=28)
    gc(2.05, 2.55, y0=0.45, mat=M["ice_steel"], uv=2.2, verts=28)
    for yy in (0.75, 1.7, 2.58):
        gc(2.08 if yy < 2.5 else 1.72, 0.18, y0=yy, mat=M["dark"], verts=26)
    for i in range(4):
        a = C.rad(45.0 + i * 90.0)
        gb(0.26, 0.08, 1.5, x=2.02 * math.sin(a), z=2.02 * math.cos(a), y0=1.05, yaw=math.degrees(a), mat=K["glow_cyan"])
    gc(0.48, 0.1, y0=2.95, mat=K["glow_cyan"], verts=20)
    gb(0.42, 0.5, 0.28, x=1.15, z=0.7, y0=2.95, mat=M["dark"])
    finish_module("Set_cryo")
    # core reactor
    reset_parts()
    gc(2.35, 0.5, mat=M["dark"], uv=1.5, verts=10, yaw=18.0)
    gc(0.85, 2.3, y0=0.5, mat=K["glow_red"], verts=24, r2=0.68)
    gc(0.5, 0.2, y0=2.8, mat=K["glow_red"], verts=20)
    for i in range(3):
        a = C.rad(30.0 + i * 120.0)
        px = 1.5 * math.sin(a)
        pz = 1.5 * math.cos(a)
        gb(0.46, 0.42, 2.35, x=px, z=pz, y0=0.5, yaw=math.degrees(a), mat=M["dark"], uv=1.5, bevel=0.03)
        gb(0.2, 0.16, 0.5, x=px * 0.72, z=pz * 0.72, y0=2.75, yaw=math.degrees(a), mat=M["dark"])
    for yy, rr in ((1.05, 1.02), (1.85, 0.96), (2.55, 0.88)):
        gt(rr, 0.085, y0=yy, mat=M["dark"], seg=26, ring=8)
    finish_module("Set_core")

    # ---- skyline tower variants ----
    for si in range(2):
        reset_parts()
        gb(1.0, 1.0, 1.0, mat=fac_mats[si % len(fac_mats)], uv=1.2)
        gb(1.02, 1.02, 0.02, y0=0.985, mat=M["dark"])
        finish_module("SkyTower%d" % si)

    # ---- landmark per planet (+ sky ring for Kepler) ----
    reset_parts()
    if pid == "arc9":
        # orbital elevator spire (~86 m)
        gb(11.0, 11.0, 5.0, mat=M["floor"], uv=0.2, bevel=0.2)
        gb(7.0, 7.0, 6.0, y0=5.0, mat=M["wall"], uv=1.5, bevel=0.15)
        gc(2.2, 50.0, y0=11.0, mat=M["wall"], uv=6.0, verts=12, r2=1.0)
        gc(1.25, 22.0, y0=61.0, mat=M["rust"], uv=4.0, verts=10, r2=0.35)
        for yy, rr in ((14.0, 2.5), (27.0, 2.05), (40.0, 1.75), (52.0, 1.4), (66.0, 1.2)):
            gc(rr, 0.55, y0=yy, mat=accent, verts=14)
        gs(0.8, y0=84.0, mat=accent, seg=12, rings=8)
    elif pid == "kepler":
        # giant crystal spire cluster (~24 m)
        gc(2.4, 1.4, mat=K["island"], uv=0.5, verts=8, r2=2.0)
        for (dx, dz, hh, rr, r2) in (
            (0.0, 0.0, 24.0, 2.0, 0.16),
            (-2.6, 1.2, 15.0, 1.2, 0.1),
            (2.4, 1.8, 13.0, 1.05, 0.08),
            (1.2, -2.6, 17.0, 1.25, 0.1),
            (-1.8, -2.2, 11.0, 0.9, 0.07),
            (3.4, -1.0, 8.5, 0.7, 0.06),
        ):
            gc(rr, hh, x=dx, z=dz, y0=0.6, mat=K["crystal"], uv=2.2, verts=8, r2=r2)
        gc(0.5, 22.0, y0=1.5, mat=K["glow_cyan"], verts=8, r2=0.08)
    else:
        # vesta reactor towers (~42 m)
        gb(12.0, 8.0, 3.5, mat=M["dark"], uv=0.4, bevel=0.2)
        for sx in (-3.2, 3.2):
            gc(2.4, 38.0, x=sx, y0=3.5, mat=M["ice_steel"], uv=6.0, verts=16, r2=1.8)
            for yy in (8.0, 17.0, 26.0, 35.0):
                gc(2.46, 0.7, x=sx, y0=yy, mat=(M["red_glow"] if sx > 0 else M["frost"]), verts=16)
        gc(1.25, 19.0, y0=3.5, mat=M["dark"], uv=3.0, verts=10, r2=0.75)
        gc(1.3, 0.6, y0=21.5, mat=M["red_glow"], verts=12)
        gs(0.7, y0=42.6, x=-3.2, mat=M["red_glow"], seg=12, rings=8)
    finish_module("Landmark")

    if pid == "kepler":
        reset_parts()
        gt(46.0, 1.05, mat=K["skyring"], seg=72, ring=8)
        gt(38.0, 0.45, mat=K["skyring"], seg=64, ring=6)
        finish_module("SkyRing")

    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(BLEND_DIR, exist_ok=True)
    C.save_blend(os.path.join(BLEND_DIR, f"kit_{pid}.blend"))
    C.export_glb(os.path.join(OUT_DIR, f"kit_{pid}.glb"), selection=objs)
    print(f"kit {pid}: {len(objs)} modules")


def main():
    for pid in ("arc9", "kepler", "vesta"):
        build_kit(pid)


if __name__ == "__main__":
    main()
