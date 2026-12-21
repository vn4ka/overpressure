"""Builds the interplanetary frigate / dropship (assets/models/ships/frigate.glb), facing +Y."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import hires as H

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "ships")
BLEND = os.path.join(ROOT, "art", "blender", "ships")


def build():
    C.reset_scene()
    A = "env/bot_armor_albedo.png"
    N = "env/bot_armor_normal.png"
    hull = C.tex_mat("FrigateHull", A, N, 0.46, 0.62, 0.9, tint=(0.42, 0.45, 0.5))
    armor = C.tex_mat("FrigateArmor", A, N, 0.4, 0.66, 0.9, tint=(0.72, 0.75, 0.8))
    dark = C.tex_mat("FrigateDark", A, N, 0.45, 0.75, 0.9, tint=(0.13, 0.15, 0.18))
    orange = C.tex_mat("FrigateAccent", A, N, 0.5, 0.3, 0.7, tint=(1.6, 0.5, 0.08))
    glow_c = C.mat("EngineCyan", (0.12, 0.55, 1.0), 0.0, 0.3, emission=(0.12, 0.55, 1.0), emission_strength=3.8)
    glow_o = C.mat("BridgeGlow", (1.0, 0.6, 0.25), 0.0, 0.4, emission=(1.0, 0.6, 0.25), emission_strength=3.2)
    glow_r = C.mat("HangarGlow", (1.0, 0.3, 0.1), 0.0, 0.4, emission=(1.0, 0.3, 0.1), emission_strength=2.2)
    steel = C.mat("FrigateSteel", (0.5, 0.52, 0.56), 0.95, 0.25)
    root = C.empty("Frigate")

    # main hull (prow at +Y)
    H.loft("Hull", [
        H.yring(-20.0, 3.2, 1.9, 2.8, z=0.0), H.yring(-14.0, 5.0, 2.9, 3.0, z=0.0),
        H.yring(-6.0, 6.4, 3.5, 3.2, z=0.1), H.yring(2.0, 6.8, 3.7, 3.2, z=0.2),
        H.yring(10.0, 6.0, 3.1, 3.0, z=0.0), H.yring(16.0, 3.9, 2.0, 2.8, z=-0.2),
        H.yring(21.0, 1.6, 0.9, 2.5, z=-0.4), H.yring(24.0, 0.35, 0.22, 2.2, z=-0.5),
    ], seg=22, material=hull, parent=root, uv_tile=6.0, subsurf=1)
    # dorsal armour belt
    H.loft("Belt", [
        H.yring(-12.0, 4.3, 1.2, 3.2, z=2.6), H.yring(-2.0, 5.6, 1.5, 3.4, z=3.1),
        H.yring(8.0, 4.6, 1.3, 3.2, z=2.7), H.yring(15.0, 2.4, 0.8, 2.8, z=1.7),
    ], seg=20, material=armor, parent=root, uv_tile=5.0, subsurf=1)
    # superstructure + bridge tower
    H.loft("Superstructure", [
        H.yring(-11.0, 3.1, 1.0, 3.0, z=3.9), H.yring(-4.0, 3.5, 1.3, 3.2, z=4.3),
        H.yring(3.0, 2.8, 1.1, 3.0, z=4.1), H.yring(7.5, 1.4, 0.6, 2.6, z=3.6),
    ], seg=18, material=armor, parent=root, uv_tile=4.0, subsurf=1)
    H.loft("BridgeTower", [
        H.zring(4.4, 1.9, 2.6, 3.0, y=1.5), H.zring(5.6, 1.5, 2.1, 3.0, y=2.0),
        H.zring(7.0, 1.35, 1.8, 2.8, y=2.4), H.zring(7.9, 1.0, 1.3, 2.6, y=2.7),
    ], seg=18, material=hull, parent=root, uv_tile=3.5, subsurf=1)
    H.plate("BridgeWindows", H.rounded_rect(2.0, 0.34, 0.1), 0.2, loc=(0, 4.08, 6.3), rot=(math.radians(80), 0, 0), material=glow_o, parent=root, bevel=0.04)
    C.cyl("BridgeMast", 0.11, 5.0, loc=(0, -2.4, 9.6), material=steel, parent=root, verts=10)
    C.cyl("BridgeDish", 0.9, 0.16, loc=(0, -2.3, 10.6), rot=(math.radians(60), 0, 0), material=armor, parent=root, verts=18, uv_tile=2.0, uv_around=2.0)
    # side hangar pods
    for sx in (-1, 1):
        H.loft(f"HangarPod{sx}", [
            H.yring(-13.0, 1.3, 1.3, 3.0, x=sx * 5.2, z=-1.1), H.yring(-7.0, 1.7, 1.8, 3.2, x=sx * 6.3, z=-1.2),
            H.yring(1.0, 1.5, 1.5, 3.0, x=sx * 6.2, z=-1.0), H.yring(6.0, 0.8, 0.8, 2.6, x=sx * 5.4, z=-0.7),
        ], seg=18, material=armor, parent=root, uv_tile=4.5, subsurf=1)
        H.plate(f"HangarDoor{sx}", H.rounded_rect(5.2, 0.9, 0.15), 0.16, loc=(sx * 7.35, -4.0, -1.0), rot=(0, math.radians(sx * 90), 0), material=glow_r, parent=root, bevel=0.03)
        # side fins
        H.plate(f"SideFin{sx}", [(0.0, 0.0), (5.5, 1.2), (7.5, 0.6), (6.0, -0.4), (1.0, -1.6), (-1.5, -1.2)], 0.4, loc=(sx * 6.3, -13.5, 0.6), rot=(math.radians(90), math.radians(sx * 90), math.radians(sx * -12)), material=armor, parent=root, bevel=0.12)
        H.plate(f"SideFinTrim{sx}", [(0.0, 0.0), (5.0, 1.1), (0.6, 1.5), (-1.2, -1.0)], 0.46, loc=(sx * 6.35, -13.5, 0.65), rot=(math.radians(90), math.radians(sx * 90), math.radians(sx * -12)), material=orange, parent=root, bevel=0.08)
    # dorsal fins
    H.plate("TopFinA", [(0.0, 0.0), (2.2, 0.2), (4.2, 3.6), (3.4, 4.0), (0.6, 1.6)], 0.36, loc=(0.0, -10.0, 4.6), rot=(math.radians(90), 0, math.radians(90)), material=armor, parent=root, bevel=0.1, center=True)
    H.plate("TopFinB", [(0.0, 0.0), (1.8, 0.2), (3.2, 2.8), (2.6, 3.2), (0.4, 1.3)], 0.32, loc=(0.0, -15.0, 3.2), rot=(math.radians(90), 0, math.radians(90)), material=armor, parent=root, bevel=0.1, center=True)
    # engine cluster (4 nacelles + glow discs)
    for sx in (-1, 1):
        for sz in (-1, 1):
            ex, ez = sx * 3.0, 0.9 + sz * 1.55
            if sz < 0:
                ex, ez = sx * 2.2, -1.35
            H.loft(f"Engine{sx}{sz}", [
                H.yring(-24.5, 1.5, 1.5, 2.2, x=ex, z=ez), H.yring(-22.5, 1.85, 1.85, 2.2, x=ex, z=ez),
                H.yring(-19.0, 1.7, 1.7, 2.2, x=ex, z=ez), H.yring(-16.5, 1.3, 1.3, 2.2, x=ex, z=ez),
            ], seg=20, material=dark, parent=root, uv_tile=3.5, subsurf=1)
            C.cyl(f"EngineGlow{sx}{sz}", 1.38, 0.3, loc=(ex, -24.3, ez), rot=(math.radians(90), 0, 0), material=glow_c, parent=root, verts=22)
            C.torus(f"EngineRing{sx}{sz}", 1.52, 0.16, loc=(ex, -24.5, ez), rot=(math.radians(90), 0, 0), material=steel, parent=root, seg=22, ring=8)
    C.cyl("EngineCore", 1.6, 1.6, loc=(0, -19.6, 1.0), rot=(math.radians(90), 0, 0), material=dark, parent=root, verts=20, uv_tile=3.0, uv_around=2.0)
    C.cyl("EngineCoreGlow", 1.3, 0.3, loc=(0, -20.5, 1.0), rot=(math.radians(90), 0, 0), material=glow_c, parent=root, verts=22)
    # point-defence turrets
    for i, (tx, ty) in enumerate(((-3.6, 6.0), (3.6, 6.0), (-2.6, -6.0), (2.6, -6.0))):
        C.sphere(f"TurretBase{i}", 0.55, loc=(tx, -ty, 3.55 if ty > 0 else 4.5), material=C.mat("FrigateTurret", (0.16, 0.18, 0.2), 0.85, 0.38), parent=root, segments=16, rings=10)
        C.cyl(f"TurretGun{i}", 0.12, 2.6, loc=(tx, -ty + 1.1, (3.55 if ty > 0 else 4.5) + 0.25), rot=(math.radians(90), 0, 0), material=steel, parent=root, verts=10)
    # hull stripes + bow antenna
    for sx in (-1, 1):
        H.plate(f"HullStripe{sx}", H.rounded_rect(0.5, 12.0, 0.2), 0.2, loc=(sx * 6.1, 1.0, 0.3), rot=(0, math.radians(sx * 90), 0), material=orange, parent=root, bevel=0.05, center=True)
    C.cyl("BowAntenna", 0.08, 3.2, loc=(0, 21.8, -0.1), rot=(math.radians(90), 0, 0), material=steel, parent=root, verts=8)
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(BLEND, exist_ok=True)
    C.save_blend(os.path.join(BLEND, "frigate.blend"))
    C.export_glb(os.path.join(OUT, "frigate.glb"))


if __name__ == "__main__":
    build()
