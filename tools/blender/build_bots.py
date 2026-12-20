"""Builds enemy robot models (facing +Y in Blender -> -Z forward in Godot, origin at ground)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "bots")
BLEND = os.path.join(ROOT, "art", "blender", "bots")


def part_box(name, size, pivot, offset=(0, 0, 0), material=None, parent=None, bevel=0.02, segments=1, rot=(0, 0, 0)):
    o = C.box(name, size, loc=(0, 0, 0), material=material, parent=parent, bevel=bevel, segments=segments)
    off = Vector(offset)
    for v in o.data.vertices:
        v.co += off
    o.location = Vector(pivot)
    o.rotation_euler = rot
    return o


def part_cyl(name, radius, depth, pivot, offset=(0, 0, 0), material=None, parent=None, verts=12, axis="z", rot=(0, 0, 0)):
    o = C.cyl(name, radius, depth, loc=(0, 0, 0), material=material, parent=parent, verts=verts, axis=axis)
    off = Vector(offset)
    for v in o.data.vertices:
        v.co += off
    o.location = Vector(pivot)
    o.rotation_euler = rot
    return o


def mats():
    return {
        "gun": C.mat("BotGunmetal", (0.07, 0.075, 0.085), 0.88, 0.38),
        "armor": C.mat("BotArmor", (0.11, 0.12, 0.14), 0.55, 0.52),
        "char": C.mat("BotCharcoal", (0.032, 0.033, 0.038), 0.35, 0.58),
        "steel": C.mat("BotSteel", (0.36, 0.37, 0.40), 0.95, 0.26),
        "orange": C.mat("BotOrange", (0.72, 0.30, 0.05), 0.25, 0.55),
        "yellow": C.mat("BotHazard", (0.80, 0.58, 0.07), 0.2, 0.55),
        "rust": C.mat("BotRustRed", (0.46, 0.11, 0.045), 0.55, 0.5),
        "eye_red": C.mat("BotEyeRed", (1.0, 0.16, 0.05), 0.0, 0.4, emission=(1.0, 0.16, 0.05), emission_strength=6.0),
        "eye_orange": C.mat("BotEyeOrange", (1.0, 0.45, 0.06), 0.0, 0.4, emission=(1.0, 0.45, 0.06), emission_strength=6.0),
        "shield": C.mat("BotShieldGlow", (0.15, 0.65, 1.0), 0.0, 0.4, emission=(0.15, 0.65, 1.0), emission_strength=5.0),
        "core": C.mat("BotCoreGlow", (1.0, 0.5, 0.08), 0.0, 0.4, emission=(1.0, 0.5, 0.08), emission_strength=7.0),
    }


def build_trooper(m):
    root = C.empty("Trooper")
    # torso
    C.box("Body", (0.46, 0.28, 0.42), loc=(0, 0, 1.33), material=m["gun"], parent=root, bevel=0.035, segments=2)
    C.box("ChestPlate", (0.30, 0.07, 0.22), loc=(0, 0.155, 1.37), material=m["orange"], parent=root, bevel=0.02, segments=1)
    C.box("ChestCore", (0.07, 0.02, 0.05), loc=(0, 0.195, 1.40), material=m["eye_red"], parent=root)
    C.box("Backpack", (0.34, 0.16, 0.34), loc=(0, -0.20, 1.34), material=m["armor"], parent=root, bevel=0.03, segments=1)
    C.box("BackVent", (0.22, 0.03, 0.10), loc=(0, -0.285, 1.42), material=m["steel"], parent=root, bevel=0.01, segments=1)
    C.box("Waist", (0.30, 0.22, 0.16), loc=(0, 0, 1.06), material=m["armor"], parent=root, bevel=0.025, segments=1)
    C.box("Pelvis", (0.36, 0.25, 0.18), loc=(0, 0, 0.95), material=m["gun"], parent=root, bevel=0.03, segments=1)
    # head (pivot at neck)
    part_cyl("Neck", 0.06, 0.10, (0, 0, 1.56), (0, 0, 0.05), m["armor"], root)
    C.box("Head", (0.23, 0.25, 0.21), loc=(0, 0.01, 1.73), material=m["gun"], parent=root, bevel=0.035, segments=2)
    C.box("Visor", (0.18, 0.035, 0.05), loc=(0, 0.125, 1.75), material=m["eye_red"], parent=root, bevel=0.01, segments=1)
    C.box("HeadTop", (0.14, 0.17, 0.035), loc=(0, -0.01, 1.845), material=m["armor"], parent=root, bevel=0.012, segments=1)
    C.cyl("Antenna", 0.008, 0.20, loc=(-0.09, -0.06, 1.94), material=m["steel"], parent=root, verts=6)
    # arms (pivots at shoulders)
    part_box("ArmL", (0.11, 0.13, 0.34), (-0.30, 0, 1.48), (-0.035, 0, -0.19), m["armor"], root, 0.025, 2)
    part_box("ForearmL", (0.095, 0.115, 0.30), (-0.30, 0, 1.48), (-0.035, 0.05, -0.47), m["gun"], root, 0.025, 1)
    part_box("ShoulderL", (0.18, 0.24, 0.16), (-0.30, 0, 1.48), (-0.05, 0, 0.03), m["gun"], root, 0.035, 2)
    part_box("ShoulderStripeL", (0.185, 0.06, 0.035), (-0.30, 0, 1.48), (-0.05, 0, 0.095), m["orange"], root, 0.008, 1)
    part_box("ArmR", (0.11, 0.13, 0.34), (0.30, 0, 1.48), (0.035, 0.02, -0.17), m["armor"], root, 0.025, 2)
    part_box("ShoulderR", (0.18, 0.24, 0.16), (0.30, 0, 1.48), (0.05, 0, 0.03), m["gun"], root, 0.035, 2)
    part_box("ShoulderStripeR", (0.185, 0.06, 0.035), (0.30, 0, 1.48), (0.05, 0, 0.095), m["orange"], root, 0.008, 1)
    # legs (pivots at hips)
    for side, sx in (("L", -0.13), ("R", 0.13)):
        part_box(f"Leg{side}", (0.155, 0.19, 0.44), (sx, 0, 0.92), (0, 0, -0.22), m["armor"], root, 0.03, 2)
        part_box(f"Shin{side}", (0.125, 0.15, 0.40), (sx, 0, 0.92), (0, 0.015, -0.60), m["gun"], root, 0.025, 1)
        part_box(f"Foot{side}", (0.15, 0.30, 0.10), (sx, 0, 0.92), (0, 0.055, -0.84), m["gun"], root, 0.025, 1)
        part_box(f"Knee{side}", (0.13, 0.06, 0.10), (sx, 0, 0.92), (0, 0.09, -0.42), m["orange"], root, 0.02, 1)
    # rifle
    C.box("Gun", (0.065, 0.56, 0.12), loc=(0.35, 0.30, 1.27), material=m["gun"], parent=root, bevel=0.02, segments=1)
    C.cyl("GunBarrel", 0.022, 0.34, loc=(0.35, 0.66, 1.29), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, verts=10)
    C.box("GunGlow", (0.03, 0.26, 0.02), loc=(0.35, 0.46, 1.335), material=m["eye_red"], parent=root)
    C.box("GunMag", (0.045, 0.09, 0.18), loc=(0.35, 0.26, 1.17), rot=(C.rad(10), 0, 0), material=m["armor"], parent=root, bevel=0.012, segments=1)
    C.empty("Muzzle", loc=(0.35, 0.86, 1.29), parent=root)
    return root


def build_stinger(m):
    root = C.empty("Stinger")
    C.box("Body", (0.46, 0.72, 0.30), loc=(0, 0, 0.58), material=m["char"], parent=root, bevel=0.06, segments=2)
    C.box("BackPlate", (0.36, 0.36, 0.07), loc=(0, -0.06, 0.735), material=m["armor"], parent=root, bevel=0.025, segments=1)
    C.box("Hazard", (0.24, 0.16, 0.02), loc=(0, -0.06, 0.778), material=m["yellow"], parent=root, bevel=0.005, segments=1)
    C.box("Tail", (0.10, 0.44, 0.09), loc=(0, -0.54, 0.63), rot=(C.rad(-20), 0, 0), material=m["gun"], parent=root, bevel=0.025, segments=1)
    C.box("TailTip", (0.07, 0.10, 0.07), loc=(0, -0.73, 0.70), rot=(C.rad(-20), 0, 0), material=m["steel"], parent=root, bevel=0.02, segments=1)
    # head
    C.box("Neck", (0.20, 0.22, 0.18), loc=(0, 0.44, 0.62), material=m["gun"], parent=root, bevel=0.03, segments=1)
    C.box("Head", (0.27, 0.27, 0.21), loc=(0, 0.63, 0.67), material=m["gun"], parent=root, bevel=0.045, segments=2)
    C.box("Visor", (0.23, 0.035, 0.05), loc=(0, 0.765, 0.70), material=m["eye_red"], parent=root, bevel=0.01, segments=1)
    C.box("Crest", (0.06, 0.24, 0.06), loc=(0, 0.60, 0.80), material=m["orange"], parent=root, bevel=0.015, segments=1)
    for s in (-1, 1):
        C.box(f"Fang{s}", (0.04, 0.26, 0.07), loc=(s * 0.095, 0.86, 0.62), rot=(C.rad(18), 0, 0), material=m["steel"], parent=root, bevel=0.012, segments=1)
    # scythe forelimbs (pivots at shoulders)
    for side, sx in (("L", -1), ("R", 1)):
        piv = (sx * 0.27, 0.27, 0.54)
        part_box(f"BladeArm{side}", (0.07, 0.12, 0.40), piv, (sx * 0.05, 0.06, -0.14), m["char"], root, 0.02, 1, rot=(C.rad(-28), 0, 0))
        part_box(f"Blade{side}", (0.05, 0.66, 0.11), piv, (sx * 0.075, 0.40, -0.30), m["steel"], root, 0.02, 2, rot=(C.rad(-38), C.rad(sx * -6), 0))
        part_box(f"BladeGlow{side}", (0.052, 0.30, 0.03), piv, (sx * 0.075, 0.52, -0.185), m["eye_red"], root, 0.005, 1, rot=(C.rad(-38), C.rad(sx * -6), 0))
    # legs (pivots at hips, geometry hangs down)
    for side, sx, sy in (("FL", -1, 0.25), ("FR", 1, 0.25), ("BL", -1, -0.25), ("BR", 1, -0.25)):
        piv = (sx * 0.24, sy, 0.50)
        part_box(f"Leg{side}", (0.085, 0.12, 0.48), piv, (sx * 0.05, 0, -0.25), m["gun"], root, 0.02, 2, rot=(0, C.rad(sx * 16), 0))
        part_box(f"Foot{side}", (0.11, 0.20, 0.07), piv, (sx * 0.115, 0.03, -0.485), m["steel"], root, 0.02, 1, rot=(0, C.rad(sx * 16), 0))
    C.empty("Muzzle", loc=(0, 0.95, 0.62), parent=root)
    return root


def build_sapper(m):
    root = C.empty("Sapper")
    zc = 0.62
    C.sphere("Core", 0.27, loc=(0, 0, zc), material=m["rust"], parent=root, segments=20, rings=12)
    C.torus("BandH", 0.275, 0.05, loc=(0, 0, zc), material=m["gun"], parent=root, seg=24, ring=8)
    C.torus("BandV", 0.275, 0.045, loc=(0, 0, zc), rot=(C.rad(90), 0, 0), material=m["armor"], parent=root, seg=24, ring=8)
    C.box("Belt", (0.10, 0.10, 0.58), loc=(0, -0.16, zc), material=m["armor"], parent=root, bevel=0.02, segments=1)
    # eye
    C.box("EyeFrame", (0.28, 0.06, 0.14), loc=(0, 0.255, zc + 0.03), material=m["gun"], parent=root, bevel=0.02, segments=1)
    C.box("Eye", (0.20, 0.035, 0.065), loc=(0, 0.29, zc + 0.03), material=m["eye_red"], parent=root, bevel=0.01, segments=1)
    # beacon
    C.cyl("BeaconBase", 0.075, 0.07, loc=(0, 0, zc + 0.33), material=m["gun"], parent=root, verts=12)
    C.sphere("Beacon", 0.055, loc=(0, 0, zc + 0.39), material=m["eye_orange"], parent=root, segments=12, rings=8)
    # hazard plates
    for s in (-1, 1):
        C.box(f"Plate{s}", (0.05, 0.26, 0.18), loc=(s * 0.27, -0.02, zc), material=m["yellow"], parent=root, bevel=0.012, segments=1)
    # stubby legs
    for sx in (-1, 1):
        for sy in (-1, 1):
            C.box(f"Leg{sx}{sy}", (0.065, 0.065, 0.26), loc=(sx * 0.21, sy * 0.19, zc - 0.30), rot=(C.rad(sy * 18), C.rad(sx * 26), 0), material=m["gun"], parent=root, bevel=0.018, segments=1)
            C.box(f"Claw{sx}{sy}", (0.09, 0.09, 0.06), loc=(sx * 0.27, sy * 0.24, zc - 0.44), rot=(C.rad(sy * 18), C.rad(sx * 26), 0), material=m["steel"], parent=root, bevel=0.015, segments=1)
    C.empty("Muzzle", loc=(0, 0.3, zc), parent=root)
    return root


def build_bulwark(m):
    root = C.empty("Bulwark")
    # torso stack
    C.box("Body", (1.05, 0.68, 0.86), loc=(0, 0, 1.86), material=m["gun"], parent=root, bevel=0.07, segments=2)
    C.box("ChestPlate", (0.80, 0.10, 0.56), loc=(0, 0.38, 1.92), material=m["armor"], parent=root, bevel=0.04, segments=2)
    C.box("ChestStripe", (0.60, 0.03, 0.08), loc=(0, 0.435, 2.10), material=m["yellow"], parent=root, bevel=0.01, segments=1)
    C.box("Collar", (0.86, 0.56, 0.14), loc=(0, 0, 2.34), material=m["armor"], parent=root, bevel=0.04, segments=1)
    C.box("Abdomen", (0.56, 0.46, 0.38), loc=(0, 0, 1.28), material=m["armor"], parent=root, bevel=0.05, segments=1)
    C.box("Pelvis", (0.74, 0.52, 0.30), loc=(0, 0, 0.98), material=m["gun"], parent=root, bevel=0.05, segments=2)
    # head
    C.box("Head", (0.28, 0.30, 0.24), loc=(0, 0.10, 2.50), material=m["gun"], parent=root, bevel=0.04, segments=2)
    C.box("Visor", (0.22, 0.035, 0.055), loc=(0, 0.255, 2.52), material=m["eye_red"], parent=root, bevel=0.01, segments=1)
    # back weakpoint
    C.torus("CoreRing", 0.21, 0.055, loc=(0, -0.385, 1.98), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=20, ring=8)
    C.cyl("BackCore", 0.17, 0.16, loc=(0, -0.43, 1.98), rot=(C.rad(90), 0, 0), material=m["core"], parent=root, verts=16)
    C.box("BackVentTop", (0.50, 0.10, 0.08), loc=(0, -0.385, 2.24), material=m["armor"], parent=root, bevel=0.02, segments=1)
    C.box("BackVentLow", (0.42, 0.10, 0.08), loc=(0, -0.385, 1.56), material=m["armor"], parent=root, bevel=0.02, segments=1)
    # tower shield (front-left)
    sx0 = -0.74
    C.box("Shield", (0.88, 0.11, 1.80), loc=(sx0, 0.50, 1.66), material=m["armor"], parent=root, bevel=0.045, segments=2)
    C.box("ShieldFace", (0.70, 0.05, 1.56), loc=(sx0, 0.575, 1.66), material=m["char"], parent=root, bevel=0.02, segments=1)
    C.box("ShieldBtn", (0.10, 0.05, 0.24), loc=(sx0, 0.60, 1.66), material=m["steel"], parent=root, bevel=0.02, segments=1)
    for i, (dx, dz, w, h) in enumerate(((0.0, 0.74, 0.74, 0.045), (0.0, -0.74, 0.74, 0.045), (0.36, 0.0, 0.045, 1.44), (-0.36, 0.0, 0.045, 1.44))):
        C.box(f"ShieldGlow{i}", (w, 0.035, h), loc=(sx0 + dx, 0.615, 1.66 + dz), material=m["shield"], parent=root)
    for i, z in enumerate((1.15, 2.15)):
        C.box(f"ShieldBrace{i}", (0.30, 0.34, 0.12), loc=(-0.48, 0.30, z), material=m["gun"], parent=root, bevel=0.03, segments=1)
    # cannon arm (right)
    C.box("ShoulderR", (0.42, 0.46, 0.42), loc=(0.70, 0.02, 2.10), material=m["gun"], parent=root, bevel=0.05, segments=2)
    C.box("ShoulderStripeR", (0.43, 0.10, 0.05), loc=(0.70, 0.02, 2.32), material=m["yellow"], parent=root, bevel=0.01, segments=1)
    C.box("CannonHousing", (0.28, 0.78, 0.30), loc=(0.86, 0.44, 1.80), material=m["armor"], parent=root, bevel=0.04, segments=2)
    C.cyl("CannonBarrel", 0.075, 0.60, loc=(0.86, 0.98, 1.76), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, verts=14)
    C.cyl("CannonBrake", 0.10, 0.14, loc=(0.86, 1.28, 1.76), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=14)
    C.box("CannonGlow", (0.05, 0.40, 0.03), loc=(0.86, 0.50, 1.96), material=m["eye_red"], parent=root)
    C.empty("Muzzle", loc=(0.86, 1.40, 1.76), parent=root)
    # legs
    for side, sx in (("L", -0.34), ("R", 0.34)):
        part_box(f"Thigh{side}", (0.30, 0.38, 0.54), (sx, 0, 0.92), (0, 0, -0.27), m["gun"], root, 0.045, 2)
        part_box(f"Shin{side}", (0.25, 0.30, 0.44), (sx, 0, 0.92), (0, 0.02, -0.68), m["armor"], root, 0.04, 1)
        part_box(f"Foot{side}", (0.32, 0.56, 0.13), (sx, 0, 0.92), (0, 0.07, -0.855), m["gun"], root, 0.035, 1)
        part_box(f"Knee{side}", (0.20, 0.10, 0.18), (sx, 0, 0.92), (0, 0.17, -0.50), m["yellow"], root, 0.03, 1)
    return root


def build_all():
    for name, fn in (("trooper", build_trooper), ("stinger", build_stinger), ("sapper", build_sapper), ("bulwark", build_bulwark)):
        C.reset_scene()
        m = mats()
        fn(m)
        C.save_blend(os.path.join(BLEND, f"{name}.blend"))
        C.export_glb(os.path.join(OUT, f"{name}.glb"))


if __name__ == "__main__":
    build_all()
