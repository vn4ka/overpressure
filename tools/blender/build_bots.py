"""High-res enemy robot models for OVERPRESSURE (facing +Y in Blender -> -Z forward in Godot).

Smooth, partially anthropomorphic sci-fi silhouettes (Halo-like): superellipse lofts,
parallel-transport tubes, spherical shells and extruded plates with PBR armor textures.
Gameplay-facing part names are preserved (see BotBase.PART_NAMES) and new parts added
for procedural animation: Torso, FootL/FootR, Weapon, Cannon, Shield, Core...
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import hires as H
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "bots")
BLEND = os.path.join(ROOT, "art", "blender", "bots")


def mats():
    """Shared PBR material library (textured armor tinted per role + emissive accents)."""
    A = "env/bot_armor_albedo.png"
    N = "env/bot_armor_normal.png"
    return {
        "gun": C.tex_mat("BotArmorDark", A, N, 0.40, 0.78, 0.8, tint=(0.16, 0.18, 0.25)),
        "armor": C.tex_mat("BotArmorMid", A, N, 0.36, 0.72, 0.8, tint=(0.62, 0.66, 0.80)),
        "ceramic": C.tex_mat("BotArmorCeramic", A, N, 0.30, 0.40, 0.7, tint=(1.45, 1.48, 1.60)),
        "char": C.mat("BotJoint", (0.03, 0.032, 0.04), 0.6, 0.58),
        "rubber": C.mat("BotRubber", (0.018, 0.018, 0.022), 0.0, 0.9),
        "steel": C.mat("BotSteel", (0.55, 0.57, 0.62), 0.95, 0.24),
        "dark_steel": C.mat("BotDarkSteel", (0.13, 0.14, 0.17), 0.9, 0.35),
        "orange": C.tex_mat("BotAccentOrange", A, N, 0.5, 0.3, 0.6, tint=(1.7, 0.52, 0.07)),
        "yellow": C.tex_mat("BotAccentHazard", A, N, 0.5, 0.3, 0.6, tint=(1.6, 1.1, 0.12)),
        "rust": C.tex_mat("BotRustRed", A, N, 0.55, 0.5, 0.7, tint=(0.95, 0.22, 0.08)),
        "teal": C.tex_mat("BotTeal", A, N, 0.45, 0.55, 0.7, tint=(0.14, 0.62, 0.72)),
        "eye_red": C.mat("BotEyeRed", (1.0, 0.10, 0.03), 0.0, 0.4, emission=(1.0, 0.10, 0.03), emission_strength=4.5),
        "eye_orange": C.mat("BotEyeOrange", (1.0, 0.38, 0.04), 0.0, 0.4, emission=(1.0, 0.38, 0.04), emission_strength=4.5),
        "eye_cyan": C.mat("BotEyeCyan", (0.10, 0.7, 1.0), 0.0, 0.4, emission=(0.10, 0.7, 1.0), emission_strength=4.0),
        "shield": C.mat("BotShieldGlow", (0.10, 0.55, 1.0), 0.0, 0.4, emission=(0.10, 0.55, 1.0), emission_strength=4.0),
        "core": C.mat("BotCoreGlow", (1.0, 0.45, 0.05), 0.0, 0.4, emission=(1.0, 0.45, 0.05), emission_strength=5.0),
        "lens": C.mat("BotLens", (0.015, 0.03, 0.045), 0.85, 0.08),
    }


def mount(objs, name, pivot, root, parent_pivot=(0, 0, 0)):
    """Creates a pivot empty at `pivot` (root coordinates, parented to `root`) and re-bases
    root-space geometry `objs` under it (mesh data is shifted by -pivot)."""
    piv = Vector(pivot)
    pp = Vector(parent_pivot)
    e = C.empty(name, loc=tuple(piv - pp), parent=root)
    for o in objs:
        if o is None:
            continue
        M = Matrix.Translation(o.location) @ o.rotation_euler.to_matrix().to_4x4()
        o.data.transform(M)
        o.data.transform(Matrix.Translation(-piv))
        o.location = (0, 0, 0)
        o.rotation_euler = (0, 0, 0)
        o.parent = e
    return e


def mirror_x(objs, name_suffix="R"):
    """Returns mirrored copies of root-space objects across X (for symmetric limbs)."""
    out = []
    for o in objs:
        if o is None:
            continue
        dup = o.copy()
        dup.data = o.data.copy()
        dup.name = o.name.replace("L_", "R_") + name_suffix
        bpy_link(dup)
        # world matrix before mirroring
        M = Matrix.Translation(o.location) @ o.rotation_euler.to_matrix().to_4x4()
        S = Matrix.Scale(-1.0, 4, (1, 0, 0))
        dup.data.transform(M)
        dup.data.transform(S)
        dup.data.flip_normals()
        dup.location = (0, 0, 0)
        dup.rotation_euler = (0, 0, 0)
        dup.parent = o.parent
        # move attached mesh copies too (rare)
        out.append(dup)
    return out


def bpy_link(obj):
    import bpy
    bpy.context.scene.collection.objects.link(obj)


def strip_prefix(objs, prefix):
    for o in objs:
        if o is not None and o.name.startswith(prefix):
            o.name = o.name[len(prefix):]


# =====================================================================================
# TROOPER — biped marine android (1.87 m): helmet with visor, cuirass, pauldrons, rifle
# =====================================================================================
def build_trooper(m):
    root = C.empty("Trooper")
    R = []

    # ---------------- pelvis / hips (static) ----------------
    R.append(H.loft("Pelvis", [
        H.zring(0.925, 0.15, 0.115, 2.6),
        H.zring(0.985, 0.19, 0.142, 2.8),
        H.zring(1.045, 0.172, 0.128, 2.7),
        H.zring(1.075, 0.16, 0.118, 2.6),
    ], seg=30, material=m["gun"], uv_tile=0.62, subsurf=1))
    R.append(H.loft("Belt", [
        H.zring(1.03, 0.192, 0.146, 2.9),
        H.zring(1.065, 0.198, 0.150, 2.9),
        H.zring(1.092, 0.184, 0.138, 2.8),
    ], seg=30, material=m["char"], uv_tile=0.5))
    R.append(H.plate("Buckle", H.rounded_rect(0.085, 0.06, 0.018), 0.03, loc=(0, 0.143, 1.058), rot=(math.radians(86), 0, 0), material=m["steel"], bevel=0.007))
    R.append(H.plate("BuckleGlow", H.rounded_rect(0.036, 0.016, 0.006), 0.012, loc=(0, 0.159, 1.06), rot=(math.radians(86), 0, 0), material=m["orange"], bevel=0.003))
    # hip armor flares (left/right) + front cod plate
    for sx, tag in ((-1, "L"), (1, "R")):
        R.append(H.plate(f"HipGuard{tag}", H.rounded_rect(0.17, 0.19, 0.05), 0.035, loc=(sx * 0.165, -0.005, 0.985), rot=(0, math.radians(sx * 74), 0), material=m["armor"], bevel=0.012, uv_tile=0.5))
        R.append(H.bolt(f"HipBolt{tag}", (sx * 0.19, 0.01, 1.0), 0.014, 0.014, m["steel"], rot=(0, math.radians(sx * 90), 0)))
    # rear thruster pack lower vents
    R.append(H.plate("CodPlate", H.rounded_rect(0.12, 0.13, 0.035), 0.03, loc=(0, 0.125, 0.95), rot=(math.radians(80), 0, 0), material=m["armor"], bevel=0.01, uv_tile=0.5))

    # ---------------- torso (pivot at waist 1.06) ----------------
    T = []
    T.append(H.loft("Undersuit", [
        H.zring(1.05, 0.158, 0.118, 2.6),
        H.zring(1.10, 0.148, 0.112, 2.4),
        H.zring(1.15, 0.155, 0.115, 2.5),
        H.zring(1.20, 0.175, 0.125, 2.6),
    ], seg=28, material=m["char"], uv_tile=0.45))
    for i, zz in enumerate((1.085, 1.12, 1.155)):
        T.append(H.loft(f"AbRib{i}", [
            H.zring(zz - 0.008, 0.153 - i * 0.002, 0.116, 2.5),
            H.zring(zz + 0.008, 0.153 - i * 0.002, 0.116, 2.5),
        ], seg=28, material=m["rubber"], cap_start=False, cap_end=False))
    # main cuirass
    T.append(H.loft("Cuirass", [
        H.zring(1.185, 0.185, 0.135, 2.8, y=0.005),
        H.zring(1.24, 0.232, 0.158, 3.0, y=0.012),
        H.zring(1.32, 0.262, 0.172, 3.1, y=0.016),
        H.zring(1.41, 0.272, 0.172, 3.1, y=0.012),
        H.zring(1.49, 0.245, 0.152, 2.9, y=0.004),
        H.zring(1.545, 0.195, 0.128, 2.7, y=-0.004),
        H.zring(1.575, 0.125, 0.098, 2.4, y=-0.004),
    ], seg=36, material=m["gun"], uv_tile=0.72, subsurf=1))
    # ceramic chest overlay (front-biased shell band)
    T.append(H.loft("ChestArmor", [
        H.zring(1.255, 0.225, 0.165, 3.2, y=0.022),
        H.zring(1.31, 0.252, 0.180, 3.3, y=0.028),
        H.zring(1.40, 0.262, 0.180, 3.3, y=0.026),
        H.zring(1.465, 0.236, 0.160, 3.0, y=0.018),
    ], seg=36, material=m["armor"], uv_tile=0.65, subsurf=1, cap_start=False, cap_end=False))
    # raised centre plate + glowing core slit
    T.append(H.plate("SternumPlate", H.rounded_rect(0.15, 0.20, 0.04), 0.035, loc=(0, 0.185, 1.36), rot=(math.radians(82), 0, 0), material=m["ceramic"], bevel=0.012, uv_tile=0.6))
    T.append(H.plate("SternumGlow", H.rounded_rect(0.026, 0.085, 0.01), 0.02, loc=(0, 0.206, 1.37), rot=(math.radians(82), 0, 0), material=m["eye_red"], bevel=0.004))
    for sx, tag in ((-1, "L"), (1, "R")):
        T.append(H.plate(f"PecPlate{tag}", H.rounded_rect(0.115, 0.115, 0.03), 0.03, loc=(sx * 0.148, 0.205, 1.39), rot=(math.radians(80), 0, math.radians(-sx * 16)), material=m["orange"], bevel=0.01, uv_tile=0.6))
        T.append(H.plate(f"PecStripe{tag}", H.rounded_rect(0.09, 0.022, 0.008), 0.015, loc=(sx * 0.148, 0.218, 1.435), rot=(math.radians(80), 0, math.radians(-sx * 16)), material=m["ceramic"], bevel=0.004))
    # collar ring
    T.append(H.loft("Collar", [
        H.zring(1.535, 0.165, 0.125, 2.5, y=-0.005),
        H.zring(1.585, 0.14, 0.11, 2.4, y=-0.005),
        H.zring(1.62, 0.105, 0.092, 2.3, y=-0.005),
    ], seg=28, material=m["armor"], uv_tile=0.55, cap_end=False))
    # back pack + twin vents
    T.append(H.ellipsoid("BackPack", (0.175, 0.095, 0.20), loc=(0, -0.175, 1.375), material=m["gun"], seg=26, rings=14, uv_tile=0.7))
    T.append(H.plate("BackSpine", H.rounded_rect(0.075, 0.30, 0.025), 0.04, loc=(0, -0.262, 1.375), material=m["armor"], bevel=0.012, uv_tile=0.6))
    for sx, tag in ((-1, "L"), (1, "R")):
        T.append(H.loft(f"BackVent{tag}", [
            H.yring(-0.225, 0.04, 0.055, 2.6, x=sx * 0.105, z=1.47),
            H.yring(-0.285, 0.034, 0.046, 2.4, x=sx * 0.105, z=1.48),
            H.yring(-0.31, 0.024, 0.032, 2.2, x=sx * 0.105, z=1.485),
        ], seg=16, material=m["steel"], uv_tile=0.4))
        T.append(H.loft(f"BackVentGlow{tag}", [
            H.yring(-0.308, 0.018, 0.024, 2.0, x=sx * 0.105, z=1.485),
            H.yring(-0.318, 0.012, 0.016, 2.0, x=sx * 0.105, z=1.485),
        ], seg=14, material=m["eye_orange"]))
        T.append(H.plate(f"BackSidePlate{tag}", H.rounded_rect(0.10, 0.16, 0.03), 0.03, loc=(sx * 0.12, -0.24, 1.30), rot=(0, 0, math.radians(-sx * 22)), material=m["armor"], bevel=0.01, uv_tile=0.6))
    T.append(H.tube("Neck", [(0, -0.005, 1.545), (0, 0.0, 1.60), (0, 0.008, 1.665)], [0.068, 0.062, 0.06], seg=18, material=m["rubber"]))
    torso_e = mount(T, "Torso", (0, 0, 1.06), root)

    # ---------------- head (pivot at neck 1.57) ----------------
    HD = []
    HD.append(H.loft("Helmet", [
        H.zring(1.615, 0.098, 0.118, 2.5, y=0.012),
        H.zring(1.665, 0.116, 0.142, 2.7, y=0.018),
        H.zring(1.73, 0.126, 0.156, 2.9, y=0.016),
        H.zring(1.795, 0.121, 0.15, 2.9, y=0.006),
        H.zring(1.845, 0.100, 0.128, 2.8, y=-0.008),
        H.zring(1.878, 0.070, 0.095, 2.5, y=-0.022),
    ], seg=34, material=m["gun"], uv_tile=0.55, subsurf=1))
    # dark visor recess + glowing visor band (curved shell)
    HD.append(H.shell("VisorFrame", 1.0, 1.12, 1.98, -1.02, 1.02, 0.022, seg_p=6, seg_t=16, material=m["char"], loc=(0, 0.028, 1.735), scale=(0.131, 0.163, 0.128)))
    HD.append(H.shell("Visor", 1.0, 1.27, 1.84, -0.82, 0.82, 0.014, seg_p=5, seg_t=16, material=m["eye_red"], loc=(0, 0.030, 1.735), scale=(0.130, 0.166, 0.126)))
    HD.append(H.shell("Brow", 1.0, 0.74, 1.24, -1.06, 1.06, 0.026, seg_p=6, seg_t=16, material=m["armor"], loc=(0, 0.026, 1.74), scale=(0.138, 0.168, 0.134), uv_tile=0.55))
    HD.append(H.shell("Crown", 1.0, 0.18, 0.82, -0.95, 0.95, 0.024, seg_p=6, seg_t=14, material=m["armor"], loc=(0, 0.012, 1.742), scale=(0.134, 0.162, 0.146), uv_tile=0.55))
    # jaw / breather unit
    HD.append(H.ellipsoid("Jaw", (0.078, 0.075, 0.06), loc=(0, 0.098, 1.652), material=m["char"], seg=22, rings=12))
    for sx, tag in ((-1, "L"), (1, "R")):
        HD.append(H.tube(f"Breather{tag}", [(sx * 0.052, 0.115, 1.648), (sx * 0.075, 0.135, 1.64)], [0.026, 0.022], seg=16, material=m["steel"]))
        HD.append(H.ellipsoid(f"Cheek{tag}", (0.032, 0.062, 0.07), loc=(sx * 0.118, 0.0, 1.715), material=m["armor"], seg=18, rings=10, uv_tile=0.45))
        HD.append(H.cyl(f"EarCap{tag}", 0.038, 0.03, loc=(sx * 0.138, 0.0, 1.725), rot=(0, math.radians(sx * 90), 0), material=m["steel"], verts=18))
    HD.append(H.cyl("EarGlow", 0.018, 0.036, loc=(0.142, 0.0, 1.725), rot=(0, math.radians(90), 0), material=m["eye_red"], verts=14))
    HD.append(H.tube("Antenna", [(0.128, -0.03, 1.80), (0.142, -0.055, 1.92), (0.152, -0.085, 2.01)], [0.009, 0.006, 0.0035], seg=10, material=m["steel"]))
    HD.append(H.tube("AntennaL", [(-0.12, -0.03, 1.80), (-0.128, -0.05, 1.88)], [0.008, 0.004], seg=10, material=m["dark_steel"]))
    HD.append(H.plate("HeadCrest", H.rounded_rect(0.055, 0.18, 0.02), 0.03, loc=(0, 0.01, 1.888), rot=(math.radians(-10), 0, 0), material=m["orange"], bevel=0.01))
    head_e = mount(HD, "Head", (0, 0, 1.57), root)
    head_e.parent = torso_e
    head_e.location = Vector((0, 0, 1.57)) - Vector((0, 0, 1.06))

    # ---------------- rifle (Weapon node, static on root) ----------------
    W = []
    wx, wy, wz = 0.305, 0.0, 1.31
    W.append(H.loft("RifleBody", [
        H.yring(wy + 0.02, 0.030, 0.052, 2.9, x=wx, z=wz),
        H.yring(wy + 0.10, 0.042, 0.070, 3.2, x=wx, z=wz + 0.002),
        H.yring(wy + 0.24, 0.041, 0.068, 3.1, x=wx, z=wz + 0.004),
        H.yring(wy + 0.36, 0.036, 0.058, 3.0, x=wx, z=wz + 0.006),
        H.yring(wy + 0.45, 0.028, 0.042, 2.7, x=wx, z=wz + 0.008),
    ], seg=22, material=m["gun"], uv_tile=0.32, subsurf=1))
    W.append(H.loft("RifleShroud", [
        H.yring(wy + 0.12, 0.030, 0.030, 2.8, x=wx, z=wz + 0.062),
        H.yring(wy + 0.30, 0.028, 0.028, 2.8, x=wx, z=wz + 0.064),
        H.yring(wy + 0.58, 0.024, 0.024, 2.6, x=wx, z=wz + 0.06),
        H.yring(wy + 0.66, 0.020, 0.020, 2.5, x=wx, z=wz + 0.056),
    ], seg=20, material=m["armor"], uv_tile=0.32, subsurf=1))
    W.append(H.tube("RifleBarrel", [(wx, wy + 0.44, wz + 0.02), (wx, wy + 0.74, wz + 0.02), (wx, wy + 0.88, wz + 0.02)], [0.019, 0.016, 0.015], seg=18, material=m["steel"]))
    W.append(H.loft("MuzzleBrake", [
        H.yring(wy + 0.82, 0.027, 0.027, 2.8, x=wx, z=wz + 0.02),
        H.yring(wy + 0.86, 0.031, 0.031, 2.8, x=wx, z=wz + 0.02),
        H.yring(wy + 0.90, 0.026, 0.026, 2.8, x=wx, z=wz + 0.02),
    ], seg=18, material=m["dark_steel"]))
    W.append(H.loft("EnergyCell", [
        H.yring(wy + 0.16, 0.028, 0.030, 2.6, x=wx, z=wz - 0.068),
        H.yring(wy + 0.40, 0.026, 0.028, 2.6, x=wx, z=wz - 0.066),
    ], seg=18, material=m["eye_cyan"], uv_tile=0.3))
    W.append(H.loft("CellHousing", [
        H.yring(wy + 0.14, 0.034, 0.018, 2.8, x=wx, z=wz - 0.052),
        H.yring(wy + 0.42, 0.032, 0.018, 2.8, x=wx, z=wz - 0.052),
    ], seg=16, material=m["dark_steel"]))
    # magazine + grip + stock
    W.append(H.loft("Magazine", [
        H.yring(wy + 0.205, 0.028, 0.05, 2.8, x=wx, z=wz - 0.095),
        H.yring(wy + 0.215, 0.026, 0.044, 2.8, x=wx + 0.005, z=wz - 0.145),
        H.yring(wy + 0.245, 0.022, 0.038, 2.6, x=wx + 0.02, z=wz - 0.185),
    ], seg=16, material=m["armor"], uv_tile=0.3))
    W.append(H.loft("Grip", [
        H.yring(wy + 0.055, 0.022, 0.032, 2.8, x=wx, z=wz - 0.06),
        H.yring(wy + 0.03, 0.022, 0.03, 2.8, x=wx, z=wz - 0.12),
    ], seg=14, material=m["rubber"]))
    W.append(H.loft("Stock", [
        H.yring(wy - 0.05, 0.026, 0.052, 2.8, x=wx + 0.01, z=wz - 0.024),
        H.yring(wy - 0.14, 0.022, 0.062, 2.8, x=wx + 0.02, z=wz - 0.03),
        H.yring(wy - 0.19, 0.024, 0.07, 2.8, x=wx + 0.02, z=wz - 0.035),
    ], seg=18, material=m["armor"], uv_tile=0.3))
    # scope
    W.append(H.tube("Scope", [(wx, wy + 0.10, wz + 0.108), (wx, wy + 0.34, wz + 0.108)], [0.024, 0.024], seg=18, material=m["dark_steel"]))
    W.append(H.cyl("ScopeLens", 0.02, 0.008, loc=(wx, wy + 0.342, wz + 0.108), rot=(math.radians(-90), 0, 0), material=m["eye_cyan"], verts=16))
    W.append(H.cyl("ScopeBack", 0.018, 0.008, loc=(wx, wy + 0.098, wz + 0.108), rot=(math.radians(-90), 0, 0), material=m["lens"], verts=16))
    # side rails / vents / ammo indicator
    for i in range(3):
        W.append(C.box(f"Vent{i}", (0.09, 0.035, 0.016), loc=(wx, wy + 0.20 + i * 0.06, wz + 0.045), material=m["rubber"], parent=root, bevel=0.004, segments=1))
    W.append(C.box("AmmoStrip", (0.012, 0.12, 0.016), loc=(wx - 0.043, wy + 0.22, wz + 0.02), material=m["eye_red"], parent=root))
    W.append(C.box("AmmoStripR", (0.012, 0.12, 0.016), loc=(wx + 0.043, wy + 0.22, wz + 0.02), material=m["eye_red"], parent=root))
    # re-base all rifle parts onto the Weapon empty at the grip pivot (relative to root for now)
    for o in W:
        o.parent = root
    weapon_e = C.empty("Weapon", loc=(wx, wy + 0.16, wz), parent=root)
    for o in W:
        M = Matrix.Translation(o.location) @ o.rotation_euler.to_matrix().to_4x4()
        if o.parent is not root:
            continue
        o.data.transform(M)
        o.data.transform(Matrix.Translation(-Vector((wx, wy + 0.16, wz))))
        o.location = (0, 0, 0)
        o.rotation_euler = (0, 0, 0)
        o.parent = weapon_e
    C.empty("Muzzle", loc=(0.0, 0.90 - (wy + 0.16), 0.0), parent=weapon_e)

    # ---------------- arms (pivots at shoulders) ----------------
    # Left arm reaches across to the rifle foregrip
    AL = []
    AL.append(H.ellipsoid("PauldronL", (0.115, 0.128, 0.112), loc=(-0.315, 0.0, 1.505), material=m["armor"], seg=26, rings=14, uv_tile=0.5))
    AL.append(H.shell("PauldronCapL", 1.0, 0.05, 0.95, math.radians(-70), math.radians(70), 0.028, seg_p=6, seg_t=14, material=m["gun"], loc=(-0.315, 0.0, 1.505), scale=(0.122, 0.135, 0.122), rot=(0, math.radians(-14), 0), uv_tile=0.5))
    AL.append(H.shell("PauldronStripeL", 1.0, 0.30, 0.52, math.radians(-68), math.radians(68), 0.016, seg_p=3, seg_t=14, material=m["orange"], loc=(-0.315, 0.0, 1.505), scale=(0.131, 0.143, 0.13), rot=(0, math.radians(-14), 0)))
    AL.append(H.tube("UpperArmL", [(-0.285, 0.0, 1.44), (-0.30, 0.055, 1.34), (-0.305, 0.10, 1.245)], [(0.062, 0.066), (0.06, 0.064), (0.052, 0.056)], seg=18, material=m["char"], uv_tile=0.4))
    AL.append(H.ellipsoid("ElbowL", (0.056, 0.058, 0.056), loc=(-0.305, 0.105, 1.235), material=m["rubber"], seg=18, rings=10))
    AL.append(H.tube("ForearmL", [(-0.305, 0.105, 1.235), (-0.20, 0.27, 1.25), (-0.04, 0.44, 1.28)], [(0.055, 0.058), (0.058, 0.06), (0.042, 0.044)], seg=18, material=m["gun"], uv_tile=0.4))
    AL.append(H.tube("GauntletL", [(-0.265, 0.16, 1.24), (-0.19, 0.275, 1.255)], [0.068, 0.062], seg=18, material=m["armor"], uv_tile=0.45))
    AL.append(H.ellipsoid("HandL", (0.046, 0.06, 0.042), loc=(-0.005, 0.475, 1.285), material=m["char"], seg=18, rings=10))
    for k in range(3):
        AL.append(H.tube(f"FingerL{k}", [(-0.012, 0.475 + k * 0.022, 1.30), (0.015, 0.48 + k * 0.022, 1.318), (0.035, 0.478 + k * 0.022, 1.30)], [0.014, 0.013, 0.011], seg=10, material=m["char"]))
    # Right arm on the rifle grip
    AR = []
    AR.append(H.ellipsoid("PauldronR", (0.115, 0.128, 0.112), loc=(0.325, 0.0, 1.505), material=m["armor"], seg=26, rings=14, uv_tile=0.5))
    AR.append(H.shell("PauldronCapR", 1.0, 0.05, 0.95, math.radians(-70), math.radians(70), 0.028, seg_p=6, seg_t=14, material=m["gun"], loc=(0.325, 0.0, 1.505), scale=(0.122, 0.135, 0.122), rot=(0, math.radians(14), 0), uv_tile=0.5))
    AR.append(H.shell("PauldronStripeR", 1.0, 0.30, 0.52, math.radians(-68), math.radians(68), 0.016, seg_p=3, seg_t=14, material=m["orange"], loc=(0.325, 0.0, 1.505), scale=(0.131, 0.143, 0.13), rot=(0, math.radians(14), 0)))
    AR.append(H.tube("UpperArmR", [(0.30, 0.0, 1.44), (0.325, 0.01, 1.32), (0.335, 0.02, 1.20)], [(0.062, 0.066), (0.06, 0.064), (0.052, 0.056)], seg=18, material=m["char"], uv_tile=0.4))
    AR.append(H.ellipsoid("ElbowR", (0.056, 0.058, 0.056), loc=(0.335, 0.025, 1.19), material=m["rubber"], seg=18, rings=10))
    AR.append(H.tube("ForearmR", [(0.335, 0.025, 1.19), (0.325, 0.11, 1.2), (0.31, 0.205, 1.235)], [(0.055, 0.058), (0.058, 0.06), (0.043, 0.045)], seg=18, material=m["gun"], uv_tile=0.4))
    AR.append(H.tube("GauntletR", [(0.332, 0.06, 1.195), (0.322, 0.14, 1.205)], [0.068, 0.062], seg=18, material=m["armor"], uv_tile=0.45))
    AR.append(H.ellipsoid("HandR", (0.046, 0.055, 0.055), loc=(0.305, 0.215, 1.255), material=m["char"], seg=18, rings=10))
    for k in range(3):
        AR.append(H.tube(f"FingerR{k}", [(0.30, 0.225 + k * 0.018, 1.275), (0.272, 0.225 + k * 0.018, 1.3), (0.262, 0.22 + k * 0.018, 1.275)], [0.014, 0.013, 0.011], seg=10, material=m["char"]))
    arm_l = mount(AL, "ArmL", (-0.285, 0.0, 1.46), root)
    arm_r = mount(AR, "ArmR", (0.30, 0.0, 1.46), root)

    # ---------------- legs: hip -> knee -> ankle hierarchy ----------------
    for sx, tag, px in ((-1, "L", -0.135), (1, "R", 0.135)):
        hip = Vector((px, 0.0, 0.985))
        knee = Vector((px, 0.012, 0.555))
        ankle = Vector((px, 0.0, 0.115))
        # thigh
        TH = []
        TH.append(H.tube(f"Thigh{tag}", [hip + Vector((sx * 0.01, 0, 0.0)), hip.lerp(knee, 0.45) + Vector((-sx * 0.012, 0.01, 0)), knee], [(0.088, 0.098), (0.082, 0.092), (0.064, 0.07)], seg=20, material=m["gun"], uv_tile=0.55, subsurf=1))
        TH.append(H.tube(f"ThighPlate{tag}", [hip.lerp(knee, 0.16) + Vector((0, 0.055, 0)), hip.lerp(knee, 0.8) + Vector((0, 0.052, 0))], [(0.062, 0.035), (0.05, 0.03)], seg=18, material=m["armor"], uv_tile=0.5, subsurf=1))
        TH.append(H.plate(f"HipJoint{tag}", H.rounded_rect(0.14, 0.15, 0.045), 0.03, loc=(px + sx * 0.095, 0.0, 0.97), rot=(0, math.radians(sx * 82), 0), material=m["armor"], bevel=0.01, uv_tile=0.5))
        SH = []
        SH.append(H.ellipsoid(f"Knee{tag}", (0.066, 0.072, 0.07), loc=knee + Vector((0, 0.012, 0)), material=m["rubber"], seg=20, rings=12))
        SH.append(H.plate(f"KneeCap{tag}", H.rounded_rect(0.1, 0.13, 0.035), 0.04, loc=knee + Vector((0, 0.072, 0.01)), rot=(math.radians(84), 0, 0), material=m["armor"], bevel=0.012, uv_tile=0.5))
        SH.append(H.plate(f"KneeAccent{tag}", H.rounded_rect(0.055, 0.022, 0.008), 0.016, loc=knee + Vector((0, 0.098, 0.02)), rot=(math.radians(84), 0, 0), material=m["orange"], bevel=0.004))
        SH.append(H.tube(f"Shin{tag}", [knee + Vector((0, -0.008, -0.01)), knee.lerp(ankle, 0.35) + Vector((0, -0.025, 0)), knee.lerp(ankle, 0.72) + Vector((0, -0.008, 0)), ankle], [(0.068, 0.078), (0.07, 0.086), (0.055, 0.062), (0.046, 0.052)], seg=20, material=m["gun"], uv_tile=0.55, subsurf=1))
        SH.append(H.tube(f"ShinGuard{tag}", [knee.lerp(ankle, 0.16) + Vector((0, 0.058, 0)), knee.lerp(ankle, 0.82) + Vector((0, 0.048, 0))], [(0.052, 0.032), (0.042, 0.03)], seg=18, material=m["armor"], uv_tile=0.5, subsurf=1))
        SH.append(H.cyl(f"CalfPiston{tag}", 0.02, 0.26, loc=knee.lerp(ankle, 0.5) + Vector((sx * 0.05, -0.062, 0)), rot=(math.radians(6), 0, 0), material=m["steel"], verts=14))
        FT = []
        FT.append(H.loft(f"Boot{tag}", [
            H.xring(px - 0.058, 0.055, 0.05, 2.8, y=-0.045, z=0.085),
            H.xring(px - 0.03, 0.068, 0.07, 3.0, y=-0.03, z=0.075),
            H.xring(px, 0.074, 0.076, 3.0, y=-0.02, z=0.072),
            H.xring(px + 0.03, 0.068, 0.07, 3.0, y=-0.03, z=0.075),
            H.xring(px + 0.058, 0.055, 0.05, 2.8, y=-0.045, z=0.085),
        ], seg=22, material=m["gun"], uv_tile=0.45, subsurf=1))
        FT.append(H.loft(f"Foot{tag}", [
            H.yring(-0.115, 0.052, 0.052, 2.8, x=px, z=0.072),
            H.yring(-0.04, 0.066, 0.068, 3.0, x=px, z=0.082),
            H.yring(0.04, 0.068, 0.056, 3.0, x=px, z=0.062),
            H.yring(0.13, 0.062, 0.042, 2.9, x=px, z=0.045),
            H.yring(0.21, 0.05, 0.03, 2.7, x=px, z=0.036),
            H.yring(0.245, 0.036, 0.02, 2.5, x=px, z=0.032),
        ], seg=22, material=m["gun"], uv_tile=0.45, subsurf=1))
        FT.append(H.loft(f"Sole{tag}", [
            H.yring(-0.12, 0.05, 0.018, 3.4, x=px, z=0.022),
            H.yring(0.04, 0.07, 0.02, 3.6, x=px, z=0.02),
            H.yring(0.16, 0.063, 0.018, 3.4, x=px, z=0.02),
            H.yring(0.245, 0.036, 0.014, 3.0, x=px, z=0.02),
        ], seg=20, material=m["rubber"], uv_tile=0.3))
        FT.append(H.plate(f"ToeCap{tag}", H.rounded_rect(0.095, 0.07, 0.025), 0.03, loc=(px, 0.2, 0.052), rot=(math.radians(66), 0, 0), material=m["armor"], bevel=0.01, uv_tile=0.4))
        FT.append(H.tube(f"HeelVent{tag}", [(px + sx * 0.045, -0.11, 0.085), (px + sx * 0.06, -0.09, 0.11)], [0.02, 0.016], seg=14, material=m["eye_orange"]))
        leg_e = mount(TH, f"Leg{tag}", hip, root)
        shin_e = mount(SH, f"Shin{tag}", knee, leg_e, hip)
        foot_e = mount(FT, f"Foot{tag}", ankle, shin_e, knee)
        R.extend([leg_e, shin_e, foot_e])

    return root


# =====================================================================================
# STINGER — quadruped scythe predator (Halo Elite-like): mandibles, energy blades
# =====================================================================================
def build_stinger(m):
    root = C.empty("Stinger")
    B = []
    # elongated hunched body along +Y
    B.append(H.loft("Body", [
        H.yring(-0.46, 0.055, 0.055, 2.4, z=0.585),
        H.yring(-0.32, 0.125, 0.11, 2.6, z=0.60),
        H.yring(-0.14, 0.19, 0.16, 2.8, z=0.61),
        H.yring(0.04, 0.225, 0.19, 2.9, z=0.612),
        H.yring(0.20, 0.235, 0.195, 2.9, z=0.612),
        H.yring(0.34, 0.205, 0.175, 2.8, z=0.625),
        H.yring(0.45, 0.14, 0.13, 2.5, z=0.65),
    ], seg=32, material=m["gun"], uv_tile=0.62, subsurf=1))
    B.append(H.loft("Belly", [
        H.yring(-0.28, 0.10, 0.07, 2.4, z=0.53),
        H.yring(-0.05, 0.17, 0.11, 2.6, z=0.50),
        H.yring(0.18, 0.185, 0.12, 2.6, z=0.505),
        H.yring(0.36, 0.14, 0.09, 2.4, z=0.55),
    ], seg=26, material=m["char"], uv_tile=0.45, subsurf=1))
    # overlapping dorsal carapace plates
    B.append(H.shell("CarapaceBack", 1.0, 0.15, 1.35, -1.15, 1.15, 0.035, seg_p=8, seg_t=18, material=m["armor"], loc=(0, -0.12, 0.60), scale=(0.235, 0.28, 0.235), uv_tile=0.55, subsurf=1))
    B.append(H.shell("CarapaceMid", 1.0, 0.15, 1.35, -1.15, 1.15, 0.035, seg_p=8, seg_t=18, material=m["gun"], loc=(0, 0.10, 0.605), scale=(0.255, 0.27, 0.25), uv_tile=0.55, subsurf=1))
    B.append(H.shell("CarapaceFront", 1.0, 0.2, 1.3, -1.0, 1.0, 0.03, seg_p=7, seg_t=16, material=m["armor"], loc=(0, 0.30, 0.63), scale=(0.22, 0.20, 0.21), uv_tile=0.55, subsurf=1))
    B.append(H.shell("BackStripe", 1.0, 0.42, 0.62, -0.9, 0.9, 0.02, seg_p=4, seg_t=14, material=m["yellow"], loc=(0, -0.02, 0.61), scale=(0.252, 0.36, 0.245)))
    # dorsal glow vents
    for i, yy in enumerate((-0.2, -0.02, 0.16, 0.32)):
        B.append(H.ellipsoid(f"SpineGlow{i}", (0.026, 0.042, 0.022), loc=(0, yy, 0.79 + (0.02 if i in (1, 2) else 0.0)), material=m["eye_orange"], seg=14, rings=8))
    # side flank plates
    for sx, tag in ((-1, "L"), (1, "R")):
        B.append(H.plate(f"FlankPlate{tag}", H.rounded_rect(0.34, 0.2, 0.06), 0.035, loc=(sx * 0.215, 0.06, 0.6), rot=(0, math.radians(sx * 82), 0), material=m["armor"], bevel=0.012, uv_tile=0.5))
        B.append(H.plate(f"FlankStripe{tag}", H.rounded_rect(0.22, 0.045, 0.015), 0.018, loc=(sx * 0.238, 0.06, 0.63), rot=(0, math.radians(sx * 82), 0), material=m["orange"], bevel=0.005))
    # tail
    B.append(H.tube("Tail", [(0, -0.42, 0.585), (0, -0.6, 0.625), (0, -0.78, 0.70), (0, -0.93, 0.79)], [0.075, 0.06, 0.042, 0.026], seg=20, material=m["gun"], uv_tile=0.5, subsurf=1))
    B.append(H.plate("TailBlade", [(0.0, 0.0), (0.075, 0.11), (0.045, 0.24), (0.0, 0.31), (-0.045, 0.24), (-0.075, 0.11)], 0.03, loc=(0, -0.93, 0.80), rot=(math.radians(-138), math.radians(90), 0), material=m["steel"], bevel=0.01))
    B.append(H.tube("TailGlow", [(0, -0.52, 0.66), (0, -0.7, 0.705), (0, -0.86, 0.77)], [0.02, 0.016, 0.012], seg=12, material=m["eye_orange"]))
    HD = []
    # neck + head
    B.append(H.tube("Neck", [(0, 0.42, 0.64), (0, 0.52, 0.675), (0, 0.6, 0.695)], [0.105, 0.095, 0.085], seg=22, material=m["char"], uv_tile=0.45))
    HD.append(H.loft("Head", [
        H.yring(0.54, 0.095, 0.085, 2.5, z=0.70),
        H.yring(0.64, 0.128, 0.105, 2.9, z=0.72),
        H.yring(0.74, 0.128, 0.095, 3.1, z=0.725),
        H.yring(0.84, 0.095, 0.07, 3.1, z=0.71),
        H.yring(0.93, 0.06, 0.042, 2.8, z=0.695),
    ], seg=30, material=m["gun"], uv_tile=0.5, subsurf=1))
    HD.append(H.shell("HeadPlate", 1.0, 0.15, 1.15, -1.2, 1.2, 0.028, seg_p=7, seg_t=16, material=m["armor"], loc=(0, 0.68, 0.725), scale=(0.135, 0.22, 0.115), uv_tile=0.5, subsurf=1))
    HD.append(H.plate("Crest", [(0.0, -0.16), (0.04, -0.06), (0.035, 0.08), (0.0, 0.17), (-0.035, 0.08), (-0.04, -0.06)], 0.03, loc=(0, 0.66, 0.835), rot=(math.radians(6), 0, 0), material=m["orange"], bevel=0.008, uv_tile=0.4))
    HD.append(H.plate("CrestBack", [(0.0, -0.2), (0.05, -0.04), (0.03, 0.1), (0.0, 0.18), (-0.03, 0.1), (-0.05, -0.04)], 0.03, loc=(0, 0.46, 0.775), rot=(math.radians(14), 0, 0), material=m["armor"], bevel=0.008, uv_tile=0.4))
    for sx, tag in ((-1, "L"), (1, "R")):
        HD.append(H.ellipsoid(f"EyeA{tag}", (0.024, 0.034, 0.02), loc=(sx * 0.092, 0.76, 0.745), material=m["eye_red"], seg=16, rings=8))
        HD.append(H.ellipsoid(f"EyeB{tag}", (0.018, 0.026, 0.016), loc=(sx * 0.112, 0.69, 0.73), material=m["eye_red"], seg=14, rings=8))
        HD.append(H.plate(f"CheekGuard{tag}", H.rounded_rect(0.2, 0.085, 0.025), 0.028, loc=(sx * 0.112, 0.71, 0.685), rot=(0, math.radians(sx * 76), 0), material=m["armor"], bevel=0.01, uv_tile=0.45))
        # four mandibles (upper + lower)
        HD.append(H.tube(f"MandibleUp{tag}", [(sx * 0.065, 0.82, 0.685), (sx * 0.095, 0.92, 0.675), (sx * 0.07, 1.005, 0.66), (sx * 0.028, 1.055, 0.65)], [(0.03, 0.032), (0.026, 0.03), (0.018, 0.022), (0.006, 0.008)], seg=14, material=m["steel"]))
        HD.append(H.tube(f"MandibleLow{tag}", [(sx * 0.06, 0.8, 0.635), (sx * 0.085, 0.9, 0.618), (sx * 0.06, 0.975, 0.61), (sx * 0.022, 1.01, 0.618)], [(0.026, 0.026), (0.022, 0.022), (0.015, 0.016), (0.005, 0.006)], seg=14, material=m["dark_steel"]))
    mount(HD, "Head", (0, 0.56, 0.69), root)
    C.empty("Muzzle", loc=(0, 1.0, 0.66), parent=root)

    # scythe arms (pivot shoulders)
    for sx, tag in ((-1, "L"), (1, "R")):
        piv = Vector((sx * 0.245, 0.27, 0.615))
        elb = Vector((sx * 0.36, 0.36, 0.48))
        wr = Vector((sx * 0.31, 0.60, 0.455))
        A = []
        A.append(H.ellipsoid(f"Shoulder{tag}", (0.09, 0.105, 0.09), loc=piv, material=m["rubber"], seg=20, rings=12))
        A.append(H.shell(f"ShoulderPad{tag}", 1.0, 0.1, 1.25, -1.1, 1.1, 0.03, seg_p=7, seg_t=14, material=m["armor"], loc=piv + Vector((sx * 0.02, 0, 0.015)), scale=(0.135, 0.155, 0.135), rot=(0, math.radians(sx * 22), 0), uv_tile=0.5, subsurf=1))
        A.append(H.tube(f"UpperArm{tag}", [piv, piv.lerp(elb, 0.5), elb], [(0.066, 0.07), (0.062, 0.066), (0.052, 0.056)], seg=18, material=m["gun"], uv_tile=0.45, subsurf=1))
        A.append(H.ellipsoid(f"Elbow{tag}", (0.058, 0.064, 0.06), loc=elb, material=m["rubber"], seg=18, rings=10))
        A.append(H.tube(f"Forearm{tag}", [elb, elb.lerp(wr, 0.5), wr], [(0.056, 0.06), (0.064, 0.07), (0.05, 0.052)], seg=18, material=m["gun"], uv_tile=0.45, subsurf=1))
        A.append(H.tube(f"Bracer{tag}", [elb.lerp(wr, 0.3) + Vector((0, 0, 0.022)), elb.lerp(wr, 0.86) + Vector((0, 0, 0.02))], [(0.052, 0.028), (0.046, 0.026)], seg=16, material=m["armor"], uv_tile=0.4, subsurf=1))
        A.append(H.plate(f"ElbowSpike{tag}", [(0.0, 0.0), (0.035, 0.05), (0.02, 0.17), (0.0, 0.21), (-0.02, 0.17), (-0.035, 0.05)], 0.026, loc=elb + Vector((sx * 0.045, -0.02, 0.0)), rot=(math.radians(-100), 0, math.radians(sx * 80)), material=m["orange"], bevel=0.008))
        arm_e = mount(A, f"BladeArm{tag}", piv, root)
        # blade child: pivot at wrist
        BL = []
        bpts = [wr + Vector((sx * 0.0, -0.02, 0.0)), wr + Vector((sx * 0.01, 0.16, 0.045)), wr + Vector((sx * 0.02, 0.38, 0.02)), wr + Vector((sx * 0.03, 0.58, -0.08)), wr + Vector((sx * 0.04, 0.72, -0.24)), wr + Vector((sx * 0.045, 0.77, -0.36))]
        BL.append(H.tube(f"Blade{tag}", bpts, [(0.018, 0.05), (0.018, 0.085), (0.016, 0.095), (0.013, 0.075), (0.009, 0.045), (0.004, 0.012)], seg=16, material=m["dark_steel"], subsurf=1))
        BL.append(H.tube(f"BladeEdge{tag}", [bpts[0] + Vector((sx * 0.012, 0.0, 0.018)), bpts[1] + Vector((sx * 0.012, 0.0, 0.03)), bpts[2] + Vector((sx * 0.012, 0.0, 0.034)), bpts[3] + Vector((sx * 0.012, 0.0, 0.026)), bpts[4] + Vector((sx * 0.01, 0.0, 0.016)), bpts[5] + Vector((sx * 0.006, 0.0, 0.006))], [(0.012, 0.016), (0.013, 0.026), (0.012, 0.03), (0.009, 0.024), (0.006, 0.014), (0.003, 0.005)], seg=14, material=m["steel"], subsurf=1))
        BL.append(H.tube(f"BladeSpine{tag}", [bpts[0] + Vector((0, 0, 0.045)), bpts[1] + Vector((0, 0, 0.07)), bpts[2] + Vector((0, 0, 0.075)), bpts[3] + Vector((0, 0, 0.05))], [(0.022, 0.018), (0.022, 0.02), (0.02, 0.018), (0.012, 0.012)], seg=14, material=m["armor"]))
        BL.append(H.ellipsoid(f"Hilt{tag}", (0.05, 0.07, 0.055), loc=wr + Vector((0, 0.03, 0.0)), material=m["orange"], seg=18, rings=10))
        blade_e = mount(BL, f"Blade{tag}", wr, arm_e, piv)
        GL = []
        gl_pts = [wr + Vector((sx * 0.004, 0.02, 0.0)), wr + Vector((sx * 0.02, 0.18, 0.055)), wr + Vector((sx * 0.03, 0.40, 0.03)), wr + Vector((sx * 0.04, 0.60, -0.07)), wr + Vector((sx * 0.05, 0.74, -0.23))]
        GL.append(H.tube(f"BladeGlow{tag}", gl_pts, [(0.012, 0.022), (0.014, 0.04), (0.014, 0.05), (0.011, 0.04), (0.006, 0.02)], seg=14, material=m["eye_red"]))
        mount(GL, f"BladeGlow{tag}", wr, arm_e, piv)

    # four legs (rigid pivots at hips/shoulders)
    leg_defs = [
        ("FL", -1, 0.16, 0.55, Vector((-0.36, 0.25, 0.37)), Vector((-0.40, 0.17, 0.13)), Vector((-0.42, 0.30, 0.035)), 0.06, 0.048, 0.035),
        ("FR", 1, 0.16, 0.55, Vector((0.36, 0.25, 0.37)), Vector((0.40, 0.17, 0.13)), Vector((0.42, 0.30, 0.035)), 0.06, 0.048, 0.035),
        ("BL", -1, -0.22, 0.56, Vector((-0.42, -0.34, 0.40)), Vector((-0.41, -0.18, 0.12)), Vector((-0.42, -0.02, 0.035)), 0.078, 0.058, 0.042),
        ("BR", 1, -0.22, 0.56, Vector((0.42, -0.34, 0.40)), Vector((0.41, -0.18, 0.12)), Vector((0.42, -0.02, 0.035)), 0.078, 0.058, 0.042),
    ]
    for name, sx, hy, hz, knee, ankle, toe, r0, r1, r2 in leg_defs:
        piv = Vector((sx * 0.235, hy, hz))
        L = []
        L.append(H.ellipsoid(f"Hip{name}", (r0 * 1.15, r0 * 1.25, r0 * 1.15), loc=piv, material=m["rubber"], seg=20, rings=12))
        L.append(H.tube(f"UpperLeg{name}", [piv, piv.lerp(knee, 0.55), knee], [(r0 * 1.25, r0 * 1.45), (r0 * 1.05, r0 * 1.15), (r1, r1 * 1.1)], seg=18, material=m["gun"], uv_tile=0.48, subsurf=1))
        L.append(H.shell(f"ThighArmor{name}", 1.0, 0.2, 1.3, -1.1, 1.1, 0.026, seg_p=6, seg_t=14, material=m["armor"], loc=piv.lerp(knee, 0.45), scale=(r0 * 1.6, r0 * 1.9, r0 * 1.55), rot=(math.radians(18), math.radians(sx * -30), math.radians(sx * -18)), uv_tile=0.45, subsurf=1))
        L.append(H.ellipsoid(f"Knee{name}", (r1 * 1.15, r1 * 1.2, r1 * 1.15), loc=knee, material=m["rubber"], seg=18, rings=10))
        L.append(H.plate(f"KneeCap{name}", H.rounded_rect(r1 * 2.1, r1 * 2.0, r1 * 0.5), 0.03, loc=knee + Vector((sx * r1 * 1.1, 0.02, 0.01)), rot=(0, math.radians(sx * 80), 0), material=m["armor"], bevel=0.008, uv_tile=0.4))
        L.append(H.tube(f"LowerLeg{name}", [knee, knee.lerp(ankle, 0.5) + Vector((0, -0.02, 0.01)), ankle], [(r1, r1 * 1.12), (r1 * 0.95, r1 * 1.25), (r2, r2 * 1.12)], seg=18, material=m["gun"], uv_tile=0.48, subsurf=1))
        L.append(H.tube(f"ShinGuard{name}", [knee.lerp(ankle, 0.12) + Vector((sx * 0.022, 0.018, 0)), knee.lerp(ankle, 0.86) + Vector((sx * 0.022, 0.018, 0))], [(r1 * 0.9, r1 * 0.55), (r2 * 0.95, r2 * 0.6)], seg=16, material=m["armor"], uv_tile=0.42, subsurf=1))
        # foot claws: two forward talons + rear spur
        L.append(H.tube(f"Claw{name}", [ankle, ankle.lerp(toe, 0.5) + Vector((0, 0, 0.02)), toe + Vector((0, 0.04, -0.012))], [(r2 * 1.1, r2 * 1.05), (r2 * 0.9, r2 * 0.8), (0.012, 0.012)], seg=14, material=m["steel"], subsurf=1))
        L.append(H.tube(f"ClawIn{name}", [ankle + Vector((-sx * 0.05, 0, -0.01)), ankle.lerp(toe, 0.6) + Vector((-sx * 0.085, 0.02, -0.01)), toe + Vector((-sx * 0.07, 0.03, -0.015))], [r2 * 0.72, r2 * 0.62, 0.011], seg=12, material=m["steel"]))
        L.append(H.tube(f"Spur{name}", [ankle + Vector((0, -0.02, 0.0)), ankle + Vector((sx * 0.01, -0.12, -0.02)), ankle + Vector((sx * 0.01, -0.18, -0.085))], [r2 * 0.85, r2 * 0.6, 0.01], seg=12, material=m["dark_steel"]))
        mount(L, f"Leg{name}", piv, root)
    return root


# =====================================================================================
# SAPPER — hovering spherical bomb drone with lens eye, claw legs and pulsing beacon
# =====================================================================================
def build_sapper(m):
    root = C.empty("Sapper")
    ZC = 0.63
    S = []
    S.append(H.ellipsoid("Core", (0.265, 0.265, 0.245), loc=(0, 0, ZC), material=m["rust"], seg=32, rings=18, uv_tile=0.52))
    # armored top & bottom caps
    S.append(H.loft("TopShell", [
        H.zring(ZC + 0.09, 0.262, 0.262, 2.1),
        H.zring(ZC + 0.15, 0.243, 0.243, 2.1),
        H.zring(ZC + 0.205, 0.196, 0.196, 2.1),
        H.zring(ZC + 0.245, 0.12, 0.12, 2.1),
        H.zring(ZC + 0.262, 0.045, 0.045, 2.1),
    ], seg=34, material=m["gun"], uv_tile=0.55, subsurf=1, cap_start=False))
    S.append(H.loft("BottomShell", [
        H.zring(ZC - 0.09, 0.262, 0.262, 2.1),
        H.zring(ZC - 0.145, 0.238, 0.238, 2.1),
        H.zring(ZC - 0.19, 0.18, 0.18, 2.1),
        H.zring(ZC - 0.215, 0.12, 0.12, 2.1),
    ], seg=34, material=m["gun"], uv_tile=0.55, subsurf=1, cap_end=False))
    # equator armor belt + glow seam
    S.append(H.loft("Belt", [
        H.zring(ZC - 0.06, 0.276, 0.276, 2.05),
        H.zring(ZC - 0.015, 0.29, 0.29, 2.05),
        H.zring(ZC + 0.03, 0.292, 0.292, 2.05),
        H.zring(ZC + 0.07, 0.274, 0.274, 2.05),
    ], seg=34, material=m["armor"], uv_tile=0.55, cap_start=False, cap_end=False))
    S.append(H.loft("SeamGlow", [
        H.zring(ZC - 0.085, 0.268, 0.268, 2.05),
        H.zring(ZC - 0.068, 0.272, 0.272, 2.05),
    ], seg=34, material=m["eye_orange"], cap_start=False, cap_end=False))
    # front eye assembly
    S.append(H.ellipsoid("EyeHousing", (0.135, 0.085, 0.10), loc=(0, 0.245, ZC + 0.02), material=m["gun"], seg=24, rings=12, uv_tile=0.45))
    S.append(H.ellipsoid("EyeSocket", (0.102, 0.06, 0.075), loc=(0, 0.285, ZC + 0.02), material=m["char"], seg=22, rings=12))
    S.append(H.ellipsoid("EyeLens", (0.082, 0.05, 0.06), loc=(0, 0.30, ZC + 0.02), material=m["lens"], seg=24, rings=12))
    S.append(H.ellipsoid("EyeIris", (0.045, 0.035, 0.035), loc=(0, 0.332, ZC + 0.02), material=m["eye_red"], seg=20, rings=10))
    S.append(H.shell("EyeRim", 1.0, 0.55, 1.2, -1.15, 1.15, 0.025, seg_p=5, seg_t=16, material=m["gun"], loc=(0, 0.24, ZC + 0.025), scale=(0.15, 0.115, 0.115)))
    S.append(H.shell("EyeBrowOrange", 1.0, 0.72, 0.9, -1.1, 1.1, 0.02, seg_p=3, seg_t=16, material=m["orange"], loc=(0, 0.245, ZC + 0.025), scale=(0.158, 0.122, 0.122)))
    for sx, tag in ((-1, "L"), (1, "R")):
        S.append(H.plate(f"EyeFang{tag}", [(0.0, 0.0), (0.055, 0.02), (0.03, 0.075), (0.0, 0.11), (-0.03, 0.06)], 0.03, loc=(sx * 0.085, 0.27, ZC - 0.035), rot=(math.radians(96), math.radians(sx * 10), math.radians(sx * 150)), material=m["steel"], bevel=0.008))
    for sx, tag in ((-1, "L"), (1, "R")):
        S.append(H.ellipsoid(f"Sensor{tag}", (0.026, 0.02, 0.026), loc=(sx * 0.125, 0.245, ZC + 0.085), material=m["eye_cyan"], seg=14, rings=8))
        S.append(H.plate(f"SidePlate{tag}", H.rounded_rect(0.2, 0.17, 0.05), 0.04, loc=(sx * 0.275, -0.02, ZC), rot=(0, math.radians(sx * 84), 0), material=m["yellow"], bevel=0.012, uv_tile=0.5))
        S.append(H.plate(f"BackFin{tag}", [(0.0, 0.0), (0.09, 0.03), (0.16, 0.14), (0.1, 0.3), (0.0, 0.22), (-0.05, 0.08)], 0.035, loc=(sx * 0.2, -0.19, ZC + 0.02), rot=(math.radians(90), math.radians(sx * 38), math.radians(sx * 20)), material=m["armor"], bevel=0.01, uv_tile=0.45))
        S.append(H.tube(f"Antenna{tag}", [(sx * 0.11, -0.12, ZC + 0.2), (sx * 0.15, -0.2, ZC + 0.34), (sx * 0.19, -0.3, ZC + 0.42), (sx * 0.24, -0.4, ZC + 0.44)], [0.014, 0.011, 0.008, 0.004], seg=10, material=m["steel"]))
    # under-thruster (emissive disc + nozzle)
    S.append(H.loft("Thruster", [
        H.zring(ZC - 0.19, 0.15, 0.15, 2.1),
        H.zring(ZC - 0.24, 0.13, 0.13, 2.1),
        H.zring(ZC - 0.285, 0.095, 0.095, 2.1),
    ], seg=26, material=m["dark_steel"], uv_tile=0.4, cap_start=False, subsurf=1))
    S.append(H.cyl("ThrusterGlow", 0.075, 0.014, loc=(0, 0, ZC - 0.28), material=m["eye_orange"], verts=22))
    # four folded claw legs reaching the ground, each on its own pivot (animated dangle)
    for sx, stag in ((-1, "L"), (1, "R")):
        for sy, ftag in ((1, "F"), (-1, "B")):
            pts = [(sx * 0.2, sy * 0.16, ZC - 0.14), (sx * 0.34, sy * 0.28, 0.36), (sx * 0.31, sy * 0.26, 0.17), (sx * 0.25, sy * 0.22, 0.05)]
            LG = []
            LG.append(H.tube(f"Leg{sx}{sy}", pts, [0.055, 0.042, 0.03, 0.02], seg=16, material=m["gun"], uv_tile=0.4, subsurf=1))
            LG.append(H.ellipsoid(f"LegJoint{sx}{sy}", (0.052, 0.052, 0.052), loc=pts[1], material=m["armor"], seg=18, rings=10, uv_tile=0.35))
            LG.append(H.tube(f"Claw{sx}{sy}", [(sx * 0.34, sy * 0.28, 0.36), (sx * 0.31, sy * 0.26, 0.17), (sx * 0.26, sy * 0.225, 0.035), (sx * 0.2, sy * 0.17, 0.0)], [0.036, 0.028, 0.02, 0.008], seg=14, material=m["steel"], subsurf=1))
            mount(LG, f"Leg{ftag}{stag}", pts[0], root)
    # beacon node (pulsing orb in a coil cage) — pivot at its base
    bp = Vector((0, 0.0, ZC + 0.265))
    BC = []
    BC.append(H.cyl("BeaconBase", 0.085, 0.05, loc=bp + Vector((0, 0, 0.02)), material=m["dark_steel"], verts=20))
    BC.append(H.loft("BeaconCoilLow", [
        H.zring(bp.z + 0.04, 0.075, 0.075, 2.0),
        H.zring(bp.z + 0.06, 0.062, 0.062, 2.0),
    ], seg=20, material=m["armor"], cap_start=False, cap_end=False))
    BC.append(H.ellipsoid("BeaconOrb", (0.058, 0.058, 0.062), loc=bp + Vector((0, 0, 0.12)), material=m["eye_orange"], seg=22, rings=14))
    BC.append(H.loft("BeaconCoilHigh", [
        H.zring(bp.z + 0.17, 0.05, 0.05, 2.0),
        H.zring(bp.z + 0.19, 0.062, 0.062, 2.0),
        H.zring(bp.z + 0.205, 0.04, 0.04, 2.0),
    ], seg=20, material=m["armor"], cap_start=False, cap_end=False))
    BC.append(H.cyl("BeaconAntenna", 0.012, 0.12, loc=bp + Vector((0, 0, 0.26)), material=m["steel"], verts=10))
    mount(BC, "Beacon", bp, root)
    C.empty("Muzzle", loc=(0, 0.34, ZC + 0.02), parent=root)
    return root


# =====================================================================================
# BULWARK — 2.6 m heavy brute (Halo Hunter/Brute-like): curved tower shield, arm cannon
# =====================================================================================
def build_bulwark(m):
    root = C.empty("Bulwark")
    # ---------------- pelvis + abdomen (static) ----------------
    P = []
    P.append(H.loft("Pelvis", [
        H.zring(0.84, 0.3, 0.22, 2.8),
        H.zring(0.93, 0.37, 0.27, 3.0),
        H.zring(1.03, 0.34, 0.25, 2.9),
        H.zring(1.09, 0.29, 0.21, 2.7),
    ], seg=34, material=m["gun"], uv_tile=0.8, subsurf=1))
    P.append(H.loft("Belt", [
        H.zring(1.02, 0.36, 0.265, 3.0),
        H.zring(1.06, 0.37, 0.27, 3.0),
        H.zring(1.095, 0.34, 0.245, 2.9),
    ], seg=34, material=m["armor"], uv_tile=0.6))
    P.append(H.plate("Buckle", H.rounded_rect(0.17, 0.13, 0.035), 0.05, loc=(0, 0.262, 1.06), rot=(math.radians(86), 0, 0), material=m["steel"], bevel=0.012))
    P.append(H.plate("BuckleGlow", H.rounded_rect(0.07, 0.035, 0.01), 0.02, loc=(0, 0.292, 1.06), rot=(math.radians(86), 0, 0), material=m["eye_orange"], bevel=0.005))
    P.append(H.plate("CodPlate", H.rounded_rect(0.24, 0.24, 0.07), 0.05, loc=(0, 0.22, 0.86), rot=(math.radians(78), 0, 0), material=m["armor"], bevel=0.014, uv_tile=0.6))
    for sx, tag in ((-1, "L"), (1, "R")):
        P.append(H.plate(f"HipGuard{tag}", H.rounded_rect(0.34, 0.36, 0.09), 0.055, loc=(sx * 0.36, 0.0, 0.95), rot=(0, math.radians(sx * 74), 0), material=m["armor"], bevel=0.016, uv_tile=0.7))
        P.append(H.plate(f"HipStripe{tag}", H.rounded_rect(0.26, 0.06, 0.02), 0.02, loc=(sx * 0.39, 0.0, 1.0), rot=(0, math.radians(sx * 74), 0), material=m["yellow"], bevel=0.005))
    P.append(H.loft("Abdomen", [
        H.zring(1.06, 0.26, 0.19, 2.7),
        H.zring(1.16, 0.24, 0.18, 2.5),
        H.zring(1.26, 0.29, 0.21, 2.7),
        H.zring(1.34, 0.36, 0.25, 2.8),
    ], seg=32, material=m["char"], uv_tile=0.55))
    for i, zz in enumerate((1.12, 1.17, 1.22)):
        P.append(H.loft(f"AbRib{i}", [
            H.zring(zz - 0.012, 0.252 - i * 0.004, 0.19, 2.5),
            H.zring(zz + 0.012, 0.252 - i * 0.004, 0.19, 2.5),
        ], seg=30, material=m["rubber"], cap_start=False, cap_end=False))

    # ---------------- torso (pivot at waist 1.10) ----------------
    T = []
    T.append(H.loft("Chest", [
        H.zring(1.30, 0.40, 0.29, 2.9, y=0.0),
        H.zring(1.42, 0.53, 0.36, 3.1, y=0.02),
        H.zring(1.60, 0.62, 0.41, 3.2, y=0.04),
        H.zring(1.80, 0.62, 0.42, 3.2, y=0.03),
        H.zring(1.98, 0.52, 0.38, 3.0, y=0.0),
        H.zring(2.12, 0.38, 0.30, 2.8, y=-0.03),
        H.zring(2.20, 0.26, 0.23, 2.5, y=-0.04),
    ], seg=44, material=m["gun"], uv_tile=0.95, subsurf=1))
    # ceramic chest plates
    T.append(H.loft("ChestPlate", [
        H.zring(1.44, 0.50, 0.385, 3.3, y=0.03),
        H.zring(1.58, 0.60, 0.435, 3.4, y=0.05),
        H.zring(1.78, 0.605, 0.445, 3.4, y=0.04),
        H.zring(1.93, 0.51, 0.395, 3.1, y=0.02),
    ], seg=44, material=m["armor"], uv_tile=0.85, subsurf=1, cap_start=False, cap_end=False))
    T.append(H.plate("Sternum", H.rounded_rect(0.3, 0.5, 0.08), 0.07, loc=(0, 0.47, 1.72), rot=(math.radians(80), 0, 0), material=m["gun"], bevel=0.02, uv_tile=0.7))
    T.append(H.plate("SternumGlow", H.rounded_rect(0.07, 0.26, 0.025), 0.03, loc=(0, 0.515, 1.74), rot=(math.radians(80), 0, 0), material=m["eye_orange"], bevel=0.008))
    for sx, tag in ((-1, "L"), (1, "R")):
        T.append(H.plate(f"ChestSlash{tag}", H.rounded_rect(0.22, 0.065, 0.02), 0.028, loc=(sx * 0.31, 0.435, 1.86), rot=(math.radians(80), 0, math.radians(-sx * 22)), material=m["yellow"], bevel=0.008))
        T.append(H.plate(f"PecPlate{tag}", H.rounded_rect(0.22, 0.26, 0.06), 0.05, loc=(sx * 0.30, 0.43, 1.62), rot=(math.radians(78), 0, math.radians(-sx * 16)), material=m["ceramic"], bevel=0.014, uv_tile=0.7))
        # huge rounded pauldrons
        T.append(H.ellipsoid(f"Pauldron{tag}", (0.27, 0.30, 0.25), loc=(sx * 0.625, 0.0, 1.90), material=m["armor"], seg=34, rings=18, uv_tile=0.8))
        T.append(H.shell(f"PauldronCap{tag}", 1.0, 0.05, 0.95, math.radians(-75), math.radians(75), 0.04, seg_p=7, seg_t=18, material=m["gun"], loc=(sx * 0.625, 0.0, 1.90), scale=(0.288, 0.32, 0.268), rot=(0, math.radians(sx * 16), 0), uv_tile=0.8, subsurf=1))
        T.append(H.shell(f"PauldronBand{tag}", 1.0, 0.3, 0.55, math.radians(-72), math.radians(72), 0.02, seg_p=3, seg_t=18, material=m["orange"], loc=(sx * 0.625, 0.0, 1.90), scale=(0.303, 0.335, 0.283), rot=(0, math.radians(sx * 16), 0)))
        T.append(H.plate(f"PauldronSpikeA{tag}", [(0.0, 0.0), (0.06, 0.05), (0.045, 0.16), (0.0, 0.25), (-0.045, 0.16), (-0.06, 0.05)], 0.05, loc=(sx * 0.72, -0.08, 2.10), rot=(math.radians(-28), math.radians(sx * 26), 0), material=m["steel"], bevel=0.012))
        T.append(H.plate(f"PauldronSpikeB{tag}", [(0.0, 0.0), (0.05, 0.04), (0.035, 0.12), (0.0, 0.19), (-0.035, 0.12), (-0.05, 0.04)], 0.045, loc=(sx * 0.75, 0.06, 2.08), rot=(math.radians(22), math.radians(sx * 34), math.radians(sx * 18)), material=m["steel"], bevel=0.012))
    # collar & hunched armored hump around the back core
    T.append(H.loft("Collar", [
        H.zring(2.08, 0.36, 0.29, 2.6, y=0.03),
        H.zring(2.20, 0.33, 0.27, 2.5, y=0.03),
        H.zring(2.30, 0.27, 0.23, 2.4, y=0.04),
    ], seg=34, material=m["armor"], uv_tile=0.7, cap_start=False))
    T.append(H.ellipsoid("BackHump", (0.42, 0.28, 0.42), loc=(0, -0.32, 1.90), material=m["gun"], seg=34, rings=18, uv_tile=0.85))
    T.append(C.torus("CoreRing", 0.225, 0.065, loc=(0, -0.56, 2.0), rot=(math.radians(90), 0, 0), material=m["steel"], seg=34, ring=16))
    T.append(H.ellipsoid("BackCore", (0.185, 0.16, 0.185), loc=(0, -0.55, 2.0), material=m["core"], seg=28, rings=16))
    T.append(H.loft("CoreCage", [
        H.zring(1.55, 0.42, 0.32, 2.8, y=-0.22),
        H.zring(1.72, 0.5, 0.36, 3.0, y=-0.2),
        H.zring(1.86, 0.52, 0.37, 3.0, y=-0.2),
    ], seg=36, material=m["armor"], uv_tile=0.8, cap_start=False, cap_end=False))
    for sx, tag in ((-1, "L"), (1, "R")):
        T.append(H.plate(f"BackVent{tag}", H.rounded_rect(0.16, 0.34, 0.04), 0.05, loc=(sx * 0.33, -0.47, 1.9), rot=(0, 0, math.radians(-sx * 28)), material=m["armor"], bevel=0.012, uv_tile=0.6))
        T.append(H.plate(f"BackVentGlow{tag}", H.rounded_rect(0.05, 0.2, 0.02), 0.022, loc=(sx * 0.33, -0.505, 1.9), rot=(0, 0, math.radians(-sx * 28)), material=m["eye_orange"], bevel=0.006))
    # head (static on torso, animated via Head empty)
    HD = []
    HD.append(H.tube("Neck", [(0, 0.01, 2.2), (0, 0.05, 2.3), (0, 0.07, 2.37)], [0.17, 0.15, 0.14], seg=22, material=m["rubber"]))
    HD.append(H.loft("Helmet", [
        H.zring(2.28, 0.2, 0.23, 2.6, y=0.06),
        H.zring(2.36, 0.21, 0.25, 2.8, y=0.085),
        H.zring(2.46, 0.2, 0.24, 2.9, y=0.075),
        H.zring(2.54, 0.16, 0.2, 2.8, y=0.05),
        H.zring(2.585, 0.1, 0.13, 2.5, y=0.03),
    ], seg=32, material=m["gun"], uv_tile=0.6, subsurf=1))
    HD.append(H.shell("HeadBrow", 1.0, 0.72, 1.25, -1.0, 1.0, 0.035, seg_p=6, seg_t=16, material=m["armor"], loc=(0, 0.085, 2.43), scale=(0.225, 0.265, 0.2), uv_tile=0.5, subsurf=1))
    HD.append(H.shell("HeadVisor", 1.0, 1.2, 1.62, -0.62, 0.62, 0.02, seg_p=4, seg_t=14, material=m["eye_red"], loc=(0, 0.088, 2.43), scale=(0.203, 0.262, 0.175)))
    HD.append(H.shell("HeadVisorFrame", 1.0, 1.12, 1.7, -0.8, 0.8, 0.025, seg_p=5, seg_t=14, material=m["char"], loc=(0, 0.085, 2.43), scale=(0.212, 0.257, 0.2)))
    HD.append(H.ellipsoid("JawGuard", (0.15, 0.13, 0.09), loc=(0, 0.19, 2.32), material=m["char"], seg=22, rings=12))
    for sx, tag in ((-1, "L"), (1, "R")):
        HD.append(H.tube(f"Rebreather{tag}", [(sx * 0.09, 0.245, 2.31), (sx * 0.16, 0.27, 2.3), (sx * 0.21, 0.22, 2.32)], [0.042, 0.038, 0.036], seg=16, material=m["steel"]))
        HD.append(H.ellipsoid(f"CheekArmor{tag}", (0.06, 0.11, 0.11), loc=(sx * 0.2, 0.06, 2.39), material=m["armor"], seg=20, rings=12, uv_tile=0.45))
        HD.append(H.tube(f"Horn{tag}", [(sx * 0.17, 0.02, 2.52), (sx * 0.25, -0.02, 2.62), (sx * 0.31, -0.08, 2.74)], [0.05, 0.036, 0.012], seg=14, material=m["steel"], subsurf=1))
    HD.append(H.plate("HeadCrest", H.rounded_rect(0.11, 0.3, 0.035), 0.05, loc=(0, 0.06, 2.56), rot=(math.radians(-8), 0, 0), material=m["orange"], bevel=0.014, uv_tile=0.5))
    torso_e = mount(T, "Torso", (0, 0, 1.10), root)
    head_e = mount(HD, "Head", (0, 0.05, 2.26), torso_e, (0, 0, 1.10))

    # ---------------- tower shield (curved, front-left) ----------------
    SH = []
    sc = Vector((-0.78, -0.58, 1.56))
    SH.append(H.shell("ShieldRim", 1.0, 0.94, 2.16, -0.5, 0.5, 0.11, seg_p=14, seg_t=18, material=m["dark_steel"], loc=sc, scale=(1.16, 1.42, 1.56), uv_tile=0.9, subsurf=1))
    SH.append(H.shell("ShieldBody", 1.0, 1.0, 2.10, -0.44, 0.44, 0.07, seg_p=14, seg_t=18, material=m["armor"], loc=sc, scale=(1.15, 1.405, 1.545), uv_tile=0.8, subsurf=1))
    SH.append(H.shell("ShieldFace", 1.0, 1.12, 1.98, -0.25, 0.25, 0.04, seg_p=10, seg_t=14, material=m["gun"], loc=sc, scale=(1.161, 1.416, 1.557), uv_tile=0.75, subsurf=1))
    # glowing shield energy conduits (two horizontal + one vertical) following the curvature
    for i, (p0, p1) in enumerate(((1.16, 1.24), (1.86, 1.94))):
        SH.append(H.shell(f"ShieldGlowH{i}", 1.0, p0, p1, -0.27, 0.27, 0.03, seg_p=2, seg_t=14, material=m["shield"], loc=sc, scale=(1.174, 1.429, 1.571)))
    SH.append(H.shell("ShieldGlowV", 1.0, 1.28, 1.82, -0.045, 0.045, 0.03, seg_p=8, seg_t=3, material=m["shield"], loc=sc, scale=(1.176, 1.431, 1.573)))
    SH.append(H.ellipsoid("ShieldBoss", (0.14, 0.11, 0.21), loc=(-0.775, 0.84, 1.6), material=m["steel"], seg=26, rings=14))
    SH.append(H.ellipsoid("ShieldBossGlow", (0.07, 0.06, 0.11), loc=(-0.775, 0.935, 1.6), material=m["eye_orange"], seg=20, rings=10))
    for i in range(8):
        ang = -0.36 + (i % 4) * 0.24
        zz = (2.26 if i < 4 else 0.9)
        ph = 1.06 if i < 4 else 2.04
        SH.append(H.ellipsoid(f"ShieldBolt{i}", (0.034, 0.034, 0.034), loc=(-0.78 + 1.166 * math.sin(ph) * math.sin(ang), -0.58 + 1.421 * math.sin(ph) * math.cos(ang), zz), material=m["steel"], seg=12, rings=8))
    shield_e = mount(SH, "Shield", (-0.78, -0.25, 1.56), root)

    # ---------------- right arm cannon (Cannon node, pivot at shoulder) ----------------
    cn_piv = Vector((0.58, 0.0, 1.93))
    CN = []
    CN.append(H.ellipsoid("CannonShoulder", (0.24, 0.27, 0.24), loc=cn_piv, material=m["char"], seg=28, rings=16))
    CN.append(H.tube("CannonUpperArm", [cn_piv, Vector((0.72, 0.12, 1.82)), Vector((0.84, 0.26, 1.76))], [(0.17, 0.18), (0.16, 0.17), (0.14, 0.15)], seg=24, material=m["gun"], uv_tile=0.65, subsurf=1))
    CN.append(H.ellipsoid("CannonElbow", (0.15, 0.16, 0.15), loc=(0.85, 0.28, 1.76), material=m["rubber"], seg=24, rings=14))
    CN.append(H.loft("CannonHousing", [
        H.yring(0.24, 0.17, 0.17, 2.9, x=0.86, z=1.78),
        H.yring(0.40, 0.185, 0.18, 3.0, x=0.86, z=1.78),
        H.yring(0.62, 0.165, 0.16, 3.0, x=0.86, z=1.78),
        H.yring(0.78, 0.12, 0.12, 2.8, x=0.86, z=1.78),
    ], seg=28, material=m["armor"], uv_tile=0.6, subsurf=1))
    CN.append(H.plate("CannonTop", H.rounded_rect(0.22, 0.36, 0.05), 0.05, loc=(0.86, 0.46, 1.94), material=m["gun"], bevel=0.014, uv_tile=0.55))
    CN.append(H.plate("CannonStripe", H.rounded_rect(0.2, 0.06, 0.02), 0.03, loc=(0.86, 0.38, 1.968), material=m["yellow"], bevel=0.008))
    CN.append(H.tube("CannonBarrel", [(0.86, 0.72, 1.78), (0.86, 1.0, 1.78), (0.86, 1.24, 1.78), (0.86, 1.36, 1.78)], [(0.115, 0.115), (0.09, 0.09), (0.085, 0.085), (0.105, 0.105)], seg=24, material=m["steel"], subsurf=1))
    for i, yy in enumerate((0.80, 0.92, 1.04)):
        CN.append(H.loft(f"CannonCoil{i}", [
            H.yring(yy - 0.03, 0.125, 0.125, 2.2, x=0.86, z=1.78),
            H.yring(yy + 0.03, 0.125, 0.125, 2.2, x=0.86, z=1.78),
        ], seg=24, material=m["eye_red"]))
        CN.append(H.loft(f"CannonCoilRimA{i}", [
            H.yring(yy - 0.045, 0.135, 0.135, 2.4, x=0.86, z=1.78),
            H.yring(yy - 0.032, 0.135, 0.135, 2.4, x=0.86, z=1.78),
        ], seg=24, material=m["gun"]))
        CN.append(H.loft(f"CannonCoilRimB{i}", [
            H.yring(yy + 0.032, 0.135, 0.135, 2.4, x=0.86, z=1.78),
            H.yring(yy + 0.045, 0.135, 0.135, 2.4, x=0.86, z=1.78),
        ], seg=24, material=m["gun"]))
    CN.append(H.loft("MuzzleBrake", [
        H.yring(1.30, 0.11, 0.11, 2.4, x=0.86, z=1.78),
        H.yring(1.36, 0.135, 0.135, 2.4, x=0.86, z=1.78),
        H.yring(1.43, 0.135, 0.135, 2.4, x=0.86, z=1.78),
        H.yring(1.46, 0.1, 0.1, 2.4, x=0.86, z=1.78),
    ], seg=26, material=m["dark_steel"], cap_end=True))
    # ammo drum under the cannon
    CN.append(H.cyl("AmmoDrum", 0.14, 0.16, loc=(0.86, 0.42, 1.58), material=m["gun"], verts=24, uv_tile=0.4, uv_around=2.0))
    CN.append(H.cyl("AmmoDrumGlow", 0.06, 0.17, loc=(0.86, 0.42, 1.58), material=m["eye_orange"], verts=18))
    cannon_e = mount(CN, "Cannon", cn_piv, root)
    C.empty("Muzzle", loc=(0.86, 1.48, 1.78), parent=cannon_e)

    # ---------------- legs: Thigh -> Shin -> Foot ----------------
    for sx, tag in ((-1, "L"), (1, "R")):
        px = sx * 0.37
        hip = Vector((px, 0.0, 0.94))
        knee = Vector((px + sx * 0.02, 0.06, 0.54))
        ankle = Vector((px + sx * 0.02, 0.0, 0.17))
        TH = []
        TH.append(H.tube(f"Thigh{tag}", [hip + Vector((0, 0, 0.02)), hip.lerp(knee, 0.5), knee], [(0.18, 0.21), (0.17, 0.2), (0.13, 0.15)], seg=24, material=m["gun"], uv_tile=0.75, subsurf=1))
        TH.append(H.tube(f"ThighPlate{tag}", [hip.lerp(knee, 0.12) + Vector((sx * 0.02, 0.115, 0.0)), hip.lerp(knee, 0.82) + Vector((sx * 0.02, 0.105, 0.0))], [(0.14, 0.07), (0.115, 0.06)], seg=22, material=m["armor"], uv_tile=0.65, subsurf=1))
        TH.append(H.plate(f"ThighStripe{tag}", H.rounded_rect(0.12, 0.05, 0.015), 0.025, loc=hip.lerp(knee, 0.35) + Vector((sx * 0.02, 0.17, 0.0)), rot=(math.radians(84), 0, 0), material=m["yellow"], bevel=0.006))
        SH2 = []
        SH2.append(H.ellipsoid(f"Knee{tag}", (0.14, 0.15, 0.14), loc=knee, material=m["rubber"], seg=24, rings=14))
        SH2.append(H.plate(f"KneeGuard{tag}", H.rounded_rect(0.23, 0.26, 0.07), 0.065, loc=knee + Vector((0, 0.145, 0.01)), rot=(math.radians(84), 0, 0), material=m["armor"], bevel=0.018, uv_tile=0.6))
        SH2.append(H.plate(f"KneeGlow{tag}", H.rounded_rect(0.11, 0.045, 0.015), 0.025, loc=knee + Vector((0, 0.185, 0.02)), rot=(math.radians(84), 0, 0), material=m["eye_orange"], bevel=0.006))
        SH2.append(H.tube(f"Shin{tag}", [knee + Vector((0, -0.02, -0.02)), knee.lerp(ankle, 0.35) + Vector((0, -0.05, 0)), knee.lerp(ankle, 0.72) + Vector((0, -0.01, 0)), ankle], [(0.13, 0.155), (0.14, 0.175), (0.11, 0.13), (0.1, 0.115)], seg=24, material=m["gun"], uv_tile=0.75, subsurf=1))
        SH2.append(H.tube(f"ShinGuard{tag}", [knee.lerp(ankle, 0.14) + Vector((0, 0.115, 0)), knee.lerp(ankle, 0.84) + Vector((0, 0.09, 0))], [(0.11, 0.065), (0.09, 0.055)], seg=20, material=m["armor"], uv_tile=0.6, subsurf=1))
        SH2.append(H.cyl(f"LegPiston{tag}", 0.035, 0.34, loc=knee.lerp(ankle, 0.5) + Vector((sx * 0.11, -0.1, 0)), rot=(math.radians(4), 0, 0), material=m["steel"], verts=16))
        FT = []
        FT.append(H.loft(f"Foot{tag}", [
            H.yring(-0.19, 0.105, 0.105, 2.9, x=ankle.x, z=0.12),
            H.yring(-0.09, 0.135, 0.135, 3.0, x=ankle.x, z=0.13),
            H.yring(0.05, 0.145, 0.115, 3.1, x=ankle.x, z=0.1),
            H.yring(0.2, 0.135, 0.09, 3.0, x=ankle.x, z=0.08),
            H.yring(0.32, 0.11, 0.065, 2.8, x=ankle.x, z=0.065),
            H.yring(0.38, 0.075, 0.04, 2.5, x=ankle.x, z=0.06),
        ], seg=28, material=m["gun"], uv_tile=0.7, subsurf=1))
        FT.append(H.loft(f"Sole{tag}", [
            H.yring(-0.2, 0.1, 0.03, 3.6, x=ankle.x, z=0.03),
            H.yring(0.05, 0.148, 0.032, 3.8, x=ankle.x, z=0.03),
            H.yring(0.24, 0.13, 0.03, 3.6, x=ankle.x, z=0.03),
            H.yring(0.39, 0.07, 0.022, 3.0, x=ankle.x, z=0.028),
        ], seg=26, material=m["rubber"], uv_tile=0.4))
        FT.append(H.plate(f"ToeArmor{tag}", H.rounded_rect(0.2, 0.14, 0.045), 0.05, loc=(ankle.x, 0.29, 0.095), rot=(math.radians(64), 0, 0), material=m["armor"], bevel=0.014, uv_tile=0.5))
        FT.append(H.plate(f"ToeGlow{tag}", H.rounded_rect(0.09, 0.03, 0.01), 0.02, loc=(ankle.x, 0.345, 0.08), rot=(math.radians(58), 0, 0), material=m["eye_orange"], bevel=0.005))
        leg_e = mount(TH, f"Thigh{tag}", hip, root)
        shin_e = mount(SH2, f"Shin{tag}", knee, leg_e, hip)
        mount(FT, f"Foot{tag}", ankle, shin_e, knee)
    return root


# =====================================================================================
# WARDEN — hovering sentinel drone: armoured core eye, three orbiting wing shards, thruster
# =====================================================================================
def build_warden(m):
    root = C.empty("Warden")
    W = []
    # central core + armour caps
    W.append(H.ellipsoid("Core", (0.4, 0.42, 0.3), loc=(0, 0, 0), material=m["gun"], seg=30, rings=18, uv_tile=0.55))
    W.append(H.loft("TopCap", [
        H.zring(0.05, 0.41, 0.43, 2.4), H.zring(0.18, 0.36, 0.38, 2.4), H.zring(0.3, 0.24, 0.26, 2.4), H.zring(0.37, 0.1, 0.11, 2.4),
    ], seg=30, material=m["armor"], uv_tile=0.5, subsurf=1, cap_start=False))
    W.append(H.loft("BottomCap", [
        H.zring(-0.05, 0.41, 0.43, 2.3), H.zring(-0.16, 0.35, 0.37, 2.3), H.zring(-0.25, 0.25, 0.27, 2.3), H.zring(-0.31, 0.16, 0.17, 2.3),
    ], seg=30, material=m["gun"], uv_tile=0.5, subsurf=1, cap_end=False))
    W.append(H.loft("BeltGlow", [
        H.zring(-0.035, 0.425, 0.445, 2.3), H.zring(0.035, 0.425, 0.445, 2.3),
    ], seg=30, material=m["eye_orange"], cap_start=False, cap_end=False))
    # eye assembly on the front (+Y)
    W.append(H.ellipsoid("EyeHousing", (0.24, 0.13, 0.2), loc=(0, 0.36, 0.02), material=m["char"], seg=26, rings=14))
    W.append(H.ellipsoid("EyeLens", (0.17, 0.1, 0.14), loc=(0, 0.44, 0.02), material=m["lens"], seg=26, rings=14))
    W.append(H.ellipsoid("EyeIris", (0.1, 0.06, 0.085), loc=(0, 0.49, 0.02), material=m["eye_red"], seg=22, rings=12))
    W.append(H.shell("EyeBrow", 1.0, 0.5, 1.15, -1.05, 1.05, 0.035, seg_p=6, seg_t=16, material=m["armor"], loc=(0, 0.3, 0.04), scale=(0.3, 0.27, 0.26), uv_tile=0.5, subsurf=1))
    W.append(H.shell("EyeJaw", 1.0, 1.7, 2.25, -0.95, 0.95, 0.03, seg_p=5, seg_t=16, material=m["gun"], loc=(0, 0.3, 0.0), scale=(0.28, 0.25, 0.24), uv_tile=0.5, subsurf=1))
    for sx, tag in ((-1, "L"), (1, "R")):
        W.append(H.ellipsoid(f"Sensor{tag}", (0.055, 0.05, 0.055), loc=(sx * 0.22, 0.3, 0.12), material=m["eye_orange"], seg=16, rings=10))
        W.append(H.tube(f"Antenna{tag}", [(sx * 0.14, -0.12, 0.32), (sx * 0.2, -0.2, 0.52), (sx * 0.24, -0.3, 0.6)], [0.02, 0.014, 0.006], seg=10, material=m["steel"]))
        W.append(H.tube(f"ArmorStrut{tag}", [(sx * 0.4, 0.12, 0.0), (sx * 0.48, 0.1, 0.06), (sx * 0.5, 0.0, 0.1)], [0.05, 0.04, 0.03], seg=12, material=m["steel"]))
    # bottom thruster ring + glow
    W.append(H.loft("Thruster", [
        H.zring(-0.31, 0.15, 0.16, 2.2), H.zring(-0.38, 0.19, 0.2, 2.2), H.zring(-0.43, 0.17, 0.18, 2.2),
    ], seg=26, material=m["dark_steel"], cap_start=False))
    W.append(H.cyl("ThrusterGlow", 0.15, 0.03, loc=(0, 0, -0.435), material=m["eye_cyan"], verts=24))
    # three orbiting wing shards on their own pivots (vertical blades)
    for tag, ang in (("WingL", math.radians(130)), ("WingR", math.radians(-130)), ("WingB", math.radians(180))):
        e = C.empty(tag, loc=(0.36 * math.sin(ang), 0.36 * math.cos(ang), 0.04), parent=root)
        e.rotation_euler = (0.0, 0.0, math.pi * 0.5 - ang)
        shard_pts = [(0.0, 0.0), (0.22, -0.05), (0.62, -0.16), (0.86, -0.06), (0.72, 0.08), (0.42, 0.2), (0.16, 0.16)]
        glow_pts = [(0.18, 0.01), (0.5, -0.1), (0.8, -0.02), (0.76, 0.05), (0.5, 0.02), (0.22, 0.09)]
        H.plate(f"Shard{tag}", shard_pts, 0.05, loc=(0, 0, 0), rot=(math.radians(90), 0, 0), material=m["armor"], parent=e, bevel=0.014, uv_tile=0.5, center=False)
        H.plate(f"ShardGlow{tag}", glow_pts, 0.062, loc=(0, 0, 0), rot=(math.radians(90), 0, 0), material=m["eye_orange"], parent=e, bevel=0.008, center=False)
        H.ellipsoid(f"ShardHub{tag}", (0.085, 0.085, 0.085), loc=(0, 0, 0), material=m["steel"], parent=e, seg=18, rings=10)
    C.empty("Muzzle", loc=(0, 0.52, 0.02), parent=root)
    return root


def merge_rig_parts():
    """Joins the many decorative mesh children of every animated pivot empty into one
    multi-material mesh per pivot. Pivot empties (BotBase.PART_NAMES) are untouched, so
    animation/hide logic is identical while draw calls per bot drop ~2x (v3.0 open-world
    atoll fights need <900 draws with 5+ bots on screen)."""
    import bpy
    if bpy.context.object is not None and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    groups = {}
    for o in list(bpy.context.scene.objects):
        if o.type != "MESH":
            continue
        p = o.parent
        while p is not None and p.type == "MESH":
            p = p.parent
        groups.setdefault(p, []).append(o)
    for p, objs in groups.items():
        if not objs:
            continue
        # normalise UV layers (name + single layer) so joined meshes export clean glTF primitives
        for o in objs:
            if o.data is None:
                continue
            while len(o.data.uv_layers) > 1:
                o.data.uv_layers.remove(o.data.uv_layers[-1])
            if len(o.data.uv_layers) == 1:
                o.data.uv_layers[0].name = "UVMap"
        if len(objs) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                o.select_set(True)
            active = objs[0]
            bpy.context.view_layer.objects.active = active
            bpy.ops.object.join()
            # drop unused material slots (duplicate datablocks from joined meshes)
            bpy.ops.object.material_slot_remove_unused()
        else:
            active = objs[0]
        if p is not None:
            active.name = p.name + "_Mesh"
            active.data.name = p.name + "_Mesh"


def fix_glb_texcoord(path):
    """Post-export GLB JSON fix: Blender's glTF exporter occasionally emits `texCoord: -1`
    on material texture refs of merged multi-material meshes (KHR validator error)."""
    import json as _json
    import struct as _struct

    data = open(path, "rb").read()
    _magic, _ver, total = _struct.unpack("<III", data[:12])
    off = 12
    chunks = []
    while off < total:
        clen, ctype = _struct.unpack("<II", data[off : off + 8])
        chunks.append((ctype, data[off + 8 : off + 8 + clen]))
        off += 8 + clen
    js = _json.loads(chunks[0][1].decode("utf-8"))
    fixed = 0
    for mat in js.get("materials", []):
        for key in ("normalTexture", "occlusionTexture", "emissiveTexture"):
            if key in mat and mat[key].get("texCoord") == -1:
                mat[key]["texCoord"] = 0
                fixed += 1
        pbr = mat.get("pbrMetallicRoughness", {})
        for key in ("baseColorTexture", "metallicRoughnessTexture"):
            if key in pbr and pbr[key].get("texCoord") == -1:
                pbr[key]["texCoord"] = 0
                fixed += 1
    if fixed == 0:
        return
    new_json = _json.dumps(js, separators=(",", ":")).encode("utf-8")
    new_json += b" " * ((4 - len(new_json) % 4) % 4)
    bin_chunk = chunks[1][1] if len(chunks) > 1 else b""
    total_len = 12 + 8 + len(new_json) + (8 + len(bin_chunk) if bin_chunk else 0)
    out = b"glTF" + _struct.pack("<II", 2, total_len)
    out += _struct.pack("<II", len(new_json), 0x4E4F534A) + new_json
    if bin_chunk:
        out += _struct.pack("<II", len(bin_chunk), 0x004E4942) + bin_chunk
    open(path, "wb").write(out)


def build_all():
    for name, fn in (("trooper", build_trooper), ("stinger", build_stinger), ("sapper", build_sapper), ("bulwark", build_bulwark), ("warden", build_warden)):
        C.reset_scene()
        m = mats()
        fn(m)
        merge_rig_parts()
        C.save_blend(os.path.join(BLEND, f"{name}.blend"))
        glb_path = os.path.join(OUT, f"{name}.glb")
        C.export_glb(glb_path)
        fix_glb_texcoord(glb_path)


if __name__ == "__main__":
    build_all()
