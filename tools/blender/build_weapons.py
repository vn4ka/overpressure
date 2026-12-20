"""Builds the five high-res first-person viewmodels (barrel along +Y -> Godot -Z forward).

Smooth lofts, tubes, shells and plates with PBR armor textures, emissive energy details and
separate animated parts: Breacher `Pump`, `Muzzle` on every weapon, `EjectPort`, `Backblast`.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import hires as H

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "weapons")
BLEND = os.path.join(ROOT, "art", "blender", "weapons")


def mats():
    A = "env/bot_armor_albedo.png"
    N = "env/bot_armor_normal.png"
    return {
        "gun": C.tex_mat("Gunmetal", A, N, 0.38, 0.82, 0.8, tint=(0.22, 0.25, 0.32)),
        "gun_light": C.tex_mat("Titanium", A, N, 0.34, 0.74, 0.75, tint=(0.62, 0.66, 0.78)),
        "white": C.tex_mat("CeramicPanel", A, N, 0.3, 0.35, 0.7, tint=(1.35, 1.36, 1.42)),
        "poly": C.mat("Polymer", (0.032, 0.034, 0.04), 0.0, 0.78),
        "rubber": C.mat("RubberGrip", (0.018, 0.018, 0.022), 0.0, 0.92),
        "steel": C.mat("Steel", (0.55, 0.57, 0.62), 0.95, 0.22),
        "dark": C.mat("DarkSteel", (0.055, 0.06, 0.068), 0.88, 0.36),
        "copper": C.mat("CoilCopper", (0.72, 0.38, 0.13), 0.95, 0.26),
        "accent": C.tex_mat("AccentOrange", A, N, 0.45, 0.3, 0.6, tint=(1.7, 0.5, 0.07)),
        "yellow": C.tex_mat("HazardYellow", A, N, 0.45, 0.3, 0.6, tint=(1.6, 1.1, 0.12)),
        "olive": C.tex_mat("OliveTube", A, N, 0.5, 0.5, 0.7, tint=(0.26, 0.32, 0.2)),
        "green": C.mat("SightGreen", (0.2, 1.0, 0.4), 0.0, 0.4, emission=(0.2, 1.0, 0.4), emission_strength=5.0),
        "cyan": C.mat("CoilCyan", (0.15, 0.8, 1.0), 0.0, 0.4, emission=(0.15, 0.8, 1.0), emission_strength=5.0),
        "cyan_dim": C.mat("CellCyan", (0.08, 0.45, 0.65), 0.2, 0.4, emission=(0.12, 0.65, 0.95), emission_strength=1.8),
        "red": C.mat("SightRed", (1.0, 0.16, 0.06), 0.0, 0.4, emission=(1.0, 0.16, 0.06), emission_strength=5.0),
        "orange_glow": C.mat("PlasmaOrange", (1.0, 0.42, 0.08), 0.0, 0.4, emission=(1.0, 0.42, 0.08), emission_strength=5.0),
        "orange_dim": C.mat("PlasmaOrangeDim", (0.55, 0.22, 0.05), 0.2, 0.45, emission=(1.0, 0.4, 0.08), emission_strength=2.0),
        "lens": C.mat("Lens", (0.012, 0.025, 0.04), 0.9, 0.06),
        "tank": C.tex_mat("TankPaint", A, N, 0.42, 0.35, 0.6, tint=(1.5, 0.55, 0.08)),
    }


def rbox_rings(y0, y1, r0, r1, n0=3.0, n1=3.0, x=0.0, z=0.0, z1=None, mid_bulge=0.0, steps=4, x1=None):
    """Rings for a rounded-box loft along Y from y0 to y1 (rx, rz interpolated)."""
    zz1 = z if z1 is None else z1
    xx1 = x if x1 is None else x1
    out = []
    for i in range(steps + 1):
        t = i / steps
        e = t * t * (3 - 2 * t)
        rx = r0[0] + (r1[0] - r0[0]) * t
        rz = r0[1] + (r1[1] - r0[1]) * t
        if mid_bulge > 0.0:
            b = math.sin(t * math.pi) * mid_bulge
            rx += b
            rz += b
        n = n0 + (n1 - n0) * e
        out.append(H.yring(y0 + (y1 - y0) * t, rx, rz, n, x=x + (xx1 - x) * t, z=z + (zz1 - z) * t))
    return out


def hband(y, r, depth, x=0.0, z=0.0, n=2.0, material=None, parent=None, name="Band", seg=26, rx=None, rz=None):
    """Short lofted band around the Y axis."""
    ax = r if rx is None else rx
    az = r if rz is None else rz
    return H.loft(name, [
        H.yring(y - depth * 0.5, ax * 0.94, az * 0.94, n, x=x, z=z),
        H.yring(y - depth * 0.2, ax, az, n, x=x, z=z),
        H.yring(y + depth * 0.2, ax, az, n, x=x, z=z),
        H.yring(y + depth * 0.5, ax * 0.94, az * 0.94, n, x=x, z=z),
    ], seg=seg, material=material, parent=parent, cap_start=True, cap_end=True)


def side_plate(name, y, z, w, h, x, rot_y=90.0, thick=0.012, material=None, bevel=0.004, r=0.02, parent=None, rot_x=0.0):
    """Rounded plate facing sideways (+/-X) at x; outline w along Y, h along Z."""
    return H.plate(name, H.rounded_rect(h, w, r), thick, loc=(x, y, z), rot=(math.radians(rot_x), math.radians(rot_y), 0), material=material, parent=parent, bevel=bevel)


# =====================================================================================
# 1. BREACHER — close-quarters shock shotgun with energy-fed drum and ribbed pump
# =====================================================================================
def build_breacher(m):
    root = C.empty("Breacher")
    # rear stock block + pad
    H.loft("StockBlock", rbox_rings(-0.36, -0.12, (0.028, 0.07), (0.04, 0.082), 3.0, 3.2, z=0.0, z1=0.008, mid_bulge=0.004), seg=24, material=m["gun"], parent=root, uv_tile=0.3, subsurf=1)
    H.plate("StockPad", H.rounded_rect(0.05, 0.15, 0.02), 0.035, loc=(0, -0.375, -0.005), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, bevel=0.01)
    H.plate("StockCheek", H.rounded_rect(0.2, 0.035, 0.012), 0.026, loc=(0, -0.25, 0.082), material=m["white"], parent=root, bevel=0.008)
    side_plate("StockAccentL", -0.27, 0.012, 0.13, 0.026, -0.041, material=m["accent"], parent=root, bevel=0.005)
    # main receiver
    H.loft("Receiver", rbox_rings(-0.14, 0.20, (0.044, 0.086), (0.046, 0.088), 3.2, 3.4, z=0.022, z1=0.028, mid_bulge=0.005), seg=28, material=m["gun"], parent=root, uv_tile=0.32, subsurf=1)
    H.loft("ReceiverTop", rbox_rings(-0.08, 0.17, (0.032, 0.028), (0.034, 0.026), 3.0, 3.0, z=0.108, z1=0.11), seg=22, material=m["gun_light"], parent=root, uv_tile=0.3, subsurf=1)
    side_plate("ReceiverPanelL", 0.03, 0.03, 0.2, 0.095, -0.049, material=m["gun_light"], parent=root, bevel=0.008, r=0.028)
    side_plate("ReceiverPanelR", 0.03, 0.03, 0.2, 0.095, 0.049, rot_y=-90, material=m["gun_light"], parent=root, bevel=0.008, r=0.028)
    side_plate("ReceiverGlowL", 0.04, 0.045, 0.13, 0.016, -0.058, material=m["cyan"], parent=root, bevel=0.003, r=0.006)
    side_plate("ReceiverAccentL", -0.045, 0.062, 0.07, 0.02, -0.057, material=m["accent"], parent=root, bevel=0.004, r=0.006)
    side_plate("LogoPlateL", 0.05, -0.012, 0.09, 0.032, -0.058, material=m["yellow"], parent=root, bevel=0.004, r=0.008)
    # ejection port + glowing chamber
    H.plate("EjectPort", H.rounded_rect(0.085, 0.036, 0.01), 0.02, loc=(0.048, 0.09, 0.062), rot=(math.radians(90), math.radians(-90), 0), material=m["dark"], parent=root, bevel=0.004)
    H.plate("ChamberGlow", H.rounded_rect(0.03, 0.014, 0.005), 0.012, loc=(0.06, 0.09, 0.062), rot=(math.radians(90), math.radians(-90), 0), material=m["orange_glow"], parent=root, bevel=0.003)
    # trigger guard + grip
    H.loft("Grip", rbox_rings(-0.062, -0.03, (0.024, 0.036), (0.024, 0.032), 3.0, 3.0, z=-0.055, z1=-0.125, steps=4), seg=18, material=m["rubber"], parent=root, uv_tile=0.2, subsurf=1)
    H.plate("TriggerGuard", H.rounded_rect(0.1, 0.012, 0.005), 0.016, loc=(0, 0.0, -0.058), rot=(math.radians(78), 0, 0), material=m["dark"], parent=root, bevel=0.004)
    H.plate("Trigger", H.rounded_rect(0.018, 0.034, 0.007), 0.012, loc=(0, 0.025, -0.035), rot=(math.radians(16), 0, 0), material=m["steel"], parent=root, bevel=0.003)
    # top rail + holo sight + front sight
    H.loft("TopRail", rbox_rings(-0.07, 0.3, (0.022, 0.012), (0.022, 0.012), 3.6, 3.6, z=0.137, z1=0.137, steps=2), seg=16, material=m["dark"], parent=root)
    for i in range(8):
        H.plate(f"RailSlot{i}", H.rounded_rect(0.02, 0.03, 0.005), 0.012, loc=(0, 0.0 + i * 0.03, 0.148), material=m["poly"], parent=root, bevel=0.002)
    H.loft("HoloHousing", rbox_rings(-0.03, 0.045, (0.032, 0.022), (0.028, 0.02), 3.0, 3.0, z=0.172, z1=0.172, steps=2), seg=18, material=m["gun"], parent=root, uv_tile=0.2, subsurf=1)
    H.plate("HoloScreen", H.rounded_rect(0.045, 0.003, 0.001), 0.022, loc=(0, 0.048, 0.172), rot=(math.radians(90), 0, 0), material=m["cyan_dim"], parent=root, bevel=0.002)
    H.plate("HoloReticle", H.rounded_rect(0.01, 0.002, 0.0005), 0.026, loc=(0, 0.049, 0.172), rot=(math.radians(90), 0, 0), material=m["green"], parent=root, bevel=0.001)
    # heat shield / fore shroud with vents
    H.loft("Shroud", rbox_rings(0.19, 0.60, (0.046, 0.06), (0.04, 0.052), 3.2, 3.2, z=0.046, z1=0.046, mid_bulge=0.005, steps=5), seg=28, material=m["gun_light"], parent=root, uv_tile=0.32, subsurf=1)
    for i in range(4):
        yy = 0.28 + i * 0.07
        side_plate(f"VentL{i}", yy, 0.058, 0.042, 0.02, -0.049, material=m["dark"], parent=root, bevel=0.004, r=0.006)
        side_plate(f"VentR{i}", yy, 0.058, 0.042, 0.02, 0.049, rot_y=-90, material=m["dark"], parent=root, bevel=0.004, r=0.006)
    side_plate("ShroudAccentL", 0.52, 0.062, 0.11, 0.018, -0.047, material=m["accent"], parent=root, bevel=0.004, r=0.006)
    # shell drum magazine under receiver
    H.loft("ShellDrum", rbox_rings(0.13, 0.25, (0.036, 0.044), (0.036, 0.044), 2.2, 2.2, z=-0.012, z1=-0.012, mid_bulge=0.006, steps=3), seg=22, material=m["dark"], parent=root, uv_tile=0.25, subsurf=1)
    for i in range(3):
        H.cyl(f"DrumShell{i}", 0.0125, 0.05, loc=(-0.04, 0.15 + i * 0.035, -0.02), rot=(0, 0, 0), material=m["orange_glow"] if i == 0 else m["accent"], parent=root, verts=12, uv_tile=0.2, uv_around=1.0)
    # barrel + magazine tube
    H.tube("Barrel", [(0, 0.58, 0.058), (0, 0.70, 0.056), (0, 0.80, 0.054)], [0.019, 0.017, 0.017], seg=18, material=m["steel"], parent=root)
    H.loft("Choke", rbox_rings(0.72, 0.80, (0.026, 0.026), (0.03, 0.03), 2.3, 2.3, z=0.055, z1=0.055, steps=2), seg=20, material=m["dark"], parent=root, subsurf=1)
    for i in range(3):
        a = i * 2.094
        H.plate(f"ChokePort{i}", H.rounded_rect(0.022, 0.009, 0.003), 0.014, loc=(0.031 * math.cos(a), 0.75, 0.055 + 0.031 * math.sin(a)), rot=(0, math.radians(90 - math.degrees(a)), 0), material=m["poly"], parent=root, bevel=0.002)
    H.tube("MagTube", [(0, 0.42, 0.012), (0, 0.72, 0.012)], [0.017, 0.017], seg=16, material=m["gun_light"], parent=root)
    H.cyl("MagCap", 0.022, 0.035, loc=(0, 0.745, 0.012), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=18)
    # pump forend (animated node)
    pump = C.empty("Pump", loc=(0, 0.40, 0.0), parent=root)
    P = []
    P.append(H.loft("PumpBody", rbox_rings(0.31, 0.47, (0.045, 0.05), (0.045, 0.05), 3.0, 3.0, z=0.026, z1=0.026, mid_bulge=0.008, steps=4), seg=24, material=m["poly"], uv_tile=0.25, subsurf=1))
    for i in range(5):
        yy = 0.33 + i * 0.028
        P.append(H.loft(f"PumpRib{i}", [
            H.yring(yy - 0.006, 0.05, 0.058, 3.2, z=0.026),
            H.yring(yy, 0.058, 0.066, 3.2, z=0.026),
            H.yring(yy + 0.006, 0.05, 0.058, 3.2, z=0.026),
        ], seg=22, material=m["gun_light"], cap_start=False, cap_end=False))
    P.append(H.plate("PumpAccent", H.rounded_rect(0.11, 0.02, 0.007), 0.02, loc=(-0.058, 0.39, 0.03), rot=(0, math.radians(90), 0), material=m["orange_glow"], bevel=0.005))
    for p in P:
        M = p.matrix_world.copy() if p.parent is not None else None
        # re-base geometry onto the Pump empty (root-space geometry -> local to (0,0.40,0))
        M2 = __import__("mathutils").Matrix.Translation(p.location) @ p.rotation_euler.to_matrix().to_4x4()
        p.data.transform(M2)
        p.data.transform(__import__("mathutils").Matrix.Translation((0.0, -0.40, 0.0)))
        p.location = (0, 0, 0)
        p.rotation_euler = (0, 0, 0)
        p.parent = pump
    H.loft("BarrelClamp", rbox_rings(0.555, 0.595, (0.05, 0.058), (0.05, 0.058), 3.0, 3.0, z=0.038, z1=0.038, steps=2), seg=22, material=m["dark"], parent=root, subsurf=1)
    H.plate("ClampAccent", H.rounded_rect(0.03, 0.02, 0.006), 0.02, loc=(-0.052, 0.575, 0.048), rot=(0, math.radians(90), 0), material=m["yellow"], parent=root, bevel=0.004)
    C.empty("Muzzle", loc=(0, 0.81, 0.055), parent=root)
    C.empty("EjectPort", loc=(0.045, 0.09, 0.045), parent=root)
    return root


# =====================================================================================
# 2. LANCE — rail accelerator: twin rails, copper coils, capacitor bank, long scope
# =====================================================================================
def build_lance(m):
    root = C.empty("Lance")
    # stock + cheek rest + pad
    H.loft("Stock", rbox_rings(-0.46, -0.20, (0.03, 0.062), (0.036, 0.07), 3.0, 3.2, z=-0.02, z1=-0.004, steps=4), seg=24, material=m["gun"], parent=root, uv_tile=0.3, subsurf=1)
    H.plate("StockPad", H.rounded_rect(0.055, 0.135, 0.02), 0.03, loc=(0, -0.475, -0.025), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, bevel=0.01)
    H.loft("CheekRest", rbox_rings(-0.40, -0.24, (0.026, 0.02), (0.026, 0.02), 2.6, 2.6, z=0.072, z1=0.08, steps=3), seg=18, material=m["poly"], parent=root, subsurf=1)
    side_plate("StockGlowL", -0.33, -0.01, 0.1, 0.012, -0.036, material=m["cyan"], parent=root, bevel=0.003, r=0.004)
    side_plate("StockAccentL", -0.27, 0.035, 0.07, 0.016, -0.038, material=m["accent"], parent=root, bevel=0.004, r=0.005)
    # chassis / body
    H.loft("Body", rbox_rings(-0.22, 0.26, (0.04, 0.074), (0.036, 0.066), 3.3, 3.3, z=0.0, z1=0.012, mid_bulge=0.004, steps=5), seg=28, material=m["gun"], parent=root, uv_tile=0.32, subsurf=1)
    side_plate("BodyPanelL", -0.02, 0.004, 0.3, 0.09, -0.043, material=m["gun_light"], parent=root, bevel=0.008, r=0.025)
    side_plate("BodyPanelR", -0.02, 0.004, 0.3, 0.09, 0.043, rot_y=-90, material=m["gun_light"], parent=root, bevel=0.008, r=0.025)
    side_plate("ChargeGaugeL", -0.05, 0.03, 0.17, 0.014, -0.052, material=m["cyan"], parent=root, bevel=0.003, r=0.005)
    side_plate("BodyAccentL", 0.09, 0.036, 0.06, 0.018, -0.053, material=m["accent"], parent=root, bevel=0.004, r=0.005)
    side_plate("BodyHazardL", 0.09, -0.03, 0.06, 0.03, -0.052, material=m["yellow"], parent=root, bevel=0.004, r=0.006)
    # capacitor cells (left & right banks)
    for sx in (-1, 1):
        for i in range(2):
            yy = -0.06 + i * 0.17
            H.cyl(f"Cell{sx}_{i}", 0.019, 0.14, loc=(sx * 0.056, yy, -0.022), rot=(math.radians(90), 0, 0), material=m["cyan_dim"], parent=root, verts=18)
            for e in (-1, 1):
                H.cyl(f"CellCap{sx}_{i}_{e}", 0.024, 0.018, loc=(sx * 0.056, yy + e * 0.075, -0.022), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=18)
        H.plate(f"CellCradle{sx}", H.rounded_rect(0.3, 0.022, 0.008), 0.02, loc=(sx * 0.05, 0.03, -0.058), material=m["gun"], parent=root, bevel=0.005)
    # grip, trigger, foregrip
    H.loft("Grip", rbox_rings(-0.12, -0.085, (0.024, 0.034), (0.024, 0.03), 3.0, 3.0, z=-0.06, z1=-0.135, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.plate("TriggerGuard", H.rounded_rect(0.11, 0.012, 0.005), 0.016, loc=(0, -0.055, -0.058), rot=(math.radians(78), 0, 0), material=m["dark"], parent=root, bevel=0.004)
    H.plate("Trigger", H.rounded_rect(0.018, 0.034, 0.007), 0.012, loc=(0, -0.035, -0.035), rot=(math.radians(16), 0, 0), material=m["steel"], parent=root, bevel=0.003)
    H.loft("Foregrip", rbox_rings(0.22, 0.285, (0.024, 0.034), (0.024, 0.03), 3.0, 3.0, z=-0.072, z1=-0.135, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    # twin rails + support struts
    for sx in (-1, 1):
        H.loft(f"Rail{sx}", rbox_rings(0.2, 0.86, (0.011, 0.016), (0.008, 0.011), 3.4, 3.2, x=sx * 0.026, z=0.042, z1=0.042, steps=5), seg=18, material=m["steel"], parent=root, subsurf=1)
        H.loft(f"RailBase{sx}", rbox_rings(0.2, 0.5, (0.015, 0.026), (0.014, 0.02), 3.2, 3.2, x=sx * 0.026, z=0.03, z1=0.034, steps=3), seg=18, material=m["gun"], parent=root, uv_tile=0.25, subsurf=1)
        for i in range(3):
            H.cyl(f"RailClamp{sx}_{i}", 0.027, 0.022, loc=(sx * 0.0, 0.56 + i * 0.12, 0.042), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=16) if False else None
    # accelerator coils (5) with glow rings
    for i in range(5):
        yy = 0.25 + i * 0.112
        C.torus(f"Coil{i}", 0.052, 0.014, loc=(0, yy, 0.042), rot=(C.rad(90), 0, 0), material=m["copper"], parent=root, seg=28, ring=10)
        C.torus(f"CoilRimA{i}", 0.066, 0.008, loc=(0, yy - 0.022, 0.042), rot=(C.rad(90), 0, 0), material=m["gun_light"], parent=root, seg=24, ring=8)
        C.torus(f"CoilRimB{i}", 0.066, 0.008, loc=(0, yy + 0.022, 0.042), rot=(C.rad(90), 0, 0), material=m["gun_light"], parent=root, seg=24, ring=8)
        C.torus(f"CoilGlow{i}", 0.038, 0.007, loc=(0, yy, 0.042), rot=(C.rad(90), 0, 0), material=m["cyan"], parent=root, seg=22, ring=8)
    # central spine rail between rails
    H.loft("SpineRail", rbox_rings(0.2, 0.86, (0.014, 0.02), (0.009, 0.012), 3.4, 3.2, z=0.042, z1=0.042, steps=4), seg=16, material=m["dark"], parent=root, subsurf=1)
    # muzzle tuning fork tips + glow
    for sx in (-1, 1):
        H.plate(f"MuzzleFork{sx}", [(0.0, 0.0), (0.03, 0.012), (0.06, 0.02), (0.03, 0.034), (0.0, 0.03)], 0.016, loc=(sx * 0.026, 0.855, 0.042), rot=(math.radians(90), 0, math.radians(sx * 0)), material=m["gun_light"], parent=root, bevel=0.004) if False else None
    H.plate("MuzzleGlow", H.rounded_rect(0.05, 0.014, 0.006), 0.03, loc=(0, 0.80, 0.042), rot=(math.radians(90), 0, 0), material=m["cyan"], parent=root, bevel=0.002)
    H.loft("MuzzleBlock", rbox_rings(0.78, 0.86, (0.045, 0.034), (0.04, 0.026), 3.2, 3.0, z=0.042, z1=0.042, steps=3), seg=22, material=m["gun"], parent=root, uv_tile=0.25, subsurf=1)
    # long scope with hooded lens + mounts
    H.tube("ScopeTube", [(0, -0.04, 0.118), (0, 0.06, 0.12), (0, 0.26, 0.12)], [0.026, 0.03, 0.029], seg=22, material=m["gun"], parent=root, uv_tile=0.2, subsurf=1)
    H.tube("ScopeFront", [(0, 0.26, 0.12), (0, 0.32, 0.12), (0, 0.345, 0.12)], [0.029, 0.036, 0.038], seg=22, material=m["gun_light"], parent=root, uv_tile=0.2, subsurf=1)
    H.cyl("ScopeHood", 0.039, 0.03, loc=(0, 0.33, 0.12), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=24)
    H.cyl("ScopeLens", 0.031, 0.008, loc=(0, 0.348, 0.12), rot=(math.radians(90), 0, 0), material=m["cyan_dim"], parent=root, verts=24)
    H.cyl("ScopeLensGlow", 0.012, 0.009, loc=(0, 0.35, 0.12), rot=(math.radians(90), 0, 0), material=m["cyan"], parent=root, verts=18)
    H.cyl("ScopeEye", 0.028, 0.03, loc=(0, -0.055, 0.118), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, verts=22)
    H.cyl("ScopeKnobTop", 0.016, 0.028, loc=(0, 0.12, 0.152), material=m["steel"], parent=root, verts=16)
    H.cyl("ScopeKnobSide", 0.016, 0.028, loc=(0.036, 0.12, 0.12), rot=(0, math.radians(90), 0), material=m["steel"], parent=root, verts=16)
    for i, yy in enumerate((0.06, 0.2)):
        H.plate(f"ScopeMount{i}", H.rounded_rect(0.03, 0.045, 0.008), 0.04, loc=(0, yy, 0.092), material=m["dark"], parent=root, bevel=0.006)
    # cooling fins on top rear
    for i in range(4):
        H.plate(f"Fin{i}", H.rounded_rect(0.016, 0.05, 0.004), 0.05, loc=(0, -0.15 + i * 0.03, 0.082), material=m["gun_light"], parent=root, bevel=0.003)
    C.empty("Muzzle", loc=(0, 0.87, 0.042), parent=root)
    return root


# =====================================================================================
# 3. TREMOR — rocket launcher: armored tube, revolver rocket drum, carry handle, warhead
# =====================================================================================
def build_tremor(m):
    root = C.empty("Tremor")
    # main tube (flared slightly at both ends)
    H.loft("Tube", [
        H.yring(-0.36, 0.07, 0.07, 2.1, z=0.03),
        H.yring(-0.3, 0.062, 0.062, 2.1, z=0.03),
        H.yring(0.0, 0.06, 0.06, 2.1, z=0.03),
        H.yring(0.4, 0.06, 0.06, 2.1, z=0.03),
        H.yring(0.66, 0.064, 0.064, 2.1, z=0.03),
        H.yring(0.74, 0.078, 0.078, 2.1, z=0.03),
    ], seg=28, material=m["olive"], parent=root, uv_tile=0.45, subsurf=1)
    # flared bell + rim + glow
    H.loft("Bell", [
        H.yring(0.68, 0.064, 0.064, 2.2, z=0.03),
        H.yring(0.76, 0.082, 0.082, 2.2, z=0.03),
        H.yring(0.82, 0.096, 0.096, 2.2, z=0.03),
    ], seg=30, material=m["gun"], parent=root, cap_start=False, cap_end=False, subsurf=1)
    C.torus("BellRim", 0.096, 0.014, loc=(0, 0.825, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=30, ring=10)
    C.torus("BellGlow", 0.078, 0.008, loc=(0, 0.80, 0.03), rot=(C.rad(90), 0, 0), material=m["orange_glow"], parent=root, seg=26, ring=8)
    # armored shroud bands (gunmetal) with bolts
    for i, yy in enumerate((-0.22, 0.06, 0.32)):
        H.loft(f"Shroud{i}", [
            H.yring(yy - 0.05, 0.07, 0.07, 2.5, z=0.03),
            H.yring(yy - 0.03, 0.076, 0.076, 2.6, z=0.03),
            H.yring(yy + 0.03, 0.076, 0.076, 2.6, z=0.03),
            H.yring(yy + 0.05, 0.07, 0.07, 2.5, z=0.03),
        ], seg=28, material=m["gun"], parent=root, uv_tile=0.3, subsurf=1)
        for sx in (-1, 1):
            H.ellipsoid(f"ShroudBolt{i}_{sx}", (0.012, 0.012, 0.012), loc=(sx * 0.05, yy, 0.085), material=m["steel"], parent=root, seg=12, rings=8)
            H.ellipsoid(f"ShroudBoltLow{i}_{sx}", (0.012, 0.012, 0.012), loc=(sx * 0.05, yy, -0.025), material=m["steel"], parent=root, seg=12, rings=8)
    # hazard band
    H.loft("HazardBand", [
        H.yring(0.41, 0.063, 0.063, 2.2, z=0.03),
        H.yring(0.42, 0.066, 0.066, 2.2, z=0.03),
        H.yring(0.48, 0.066, 0.066, 2.2, z=0.03),
        H.yring(0.49, 0.063, 0.063, 2.2, z=0.03),
    ], seg=28, material=m["yellow"], parent=root)
    # rocket drum (revolver cylinder) under tube
    H.cyl("Drum", 0.072, 0.2, loc=(0, 0.12, -0.045), rot=(0, math.radians(90), 0), material=m["gun"], parent=root, verts=26, uv_tile=0.3, uv_around=2.0)
    for sx in (-1, 1):
        H.cyl(f"DrumCap{sx}", 0.076, 0.022, loc=(sx * 0.1, 0.12, -0.045), rot=(0, math.radians(90), 0), material=m["dark"], parent=root, verts=26)
    for i in range(4):
        a = i * math.pi * 0.5 + 0.4
        H.cyl(f"DrumCell{i}", 0.017, 0.2, loc=(0.078 * math.cos(a), 0.12, -0.045 + 0.078 * math.sin(a)), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=14) if False else None
        H.ellipsoid(f"DrumTip{i}", (0.016, 0.016, 0.016), loc=(sx0 := -0.104, 0.12 + 0.045 * math.cos(a), -0.045 + 0.045 * math.sin(a)), material=m["accent"] if i % 2 == 0 else m["red"], parent=root, seg=14, rings=8)
    # backblast ring + vent core
    H.loft("Breech", [
        H.yring(-0.37, 0.072, 0.072, 2.3, z=0.03),
        H.yring(-0.42, 0.086, 0.086, 2.3, z=0.03),
        H.yring(-0.45, 0.08, 0.08, 2.3, z=0.03),
    ], seg=28, material=m["dark"], parent=root, uv_tile=0.25, subsurf=1)
    C.torus("ExhaustRing", 0.07, 0.012, loc=(0, -0.455, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=26, ring=10)
    H.cyl("ExhaustGlow", 0.052, 0.02, loc=(0, -0.44, 0.03), rot=(math.radians(90), 0, 0), material=m["orange_dim"], parent=root, verts=22)
    # shoulder rest pad
    H.plate("ShoulderPad", H.rounded_rect(0.16, 0.21, 0.055), 0.055, loc=(0, -0.415, 0.035), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, bevel=0.012)
    H.plate("ShoulderPadTrim", H.rounded_rect(0.17, 0.03, 0.01), 0.02, loc=(0, -0.39, 0.125), material=m["accent"], parent=root, bevel=0.006)
    # carry handle + sight
    H.loft("Handle", [
        H.yring(0.0, 0.016, 0.016, 2.6, z=0.168),
        H.yring(0.04, 0.014, 0.014, 2.6, z=0.19),
        H.yring(0.12, 0.014, 0.014, 2.6, z=0.19),
        H.yring(0.16, 0.016, 0.016, 2.6, z=0.168),
    ], seg=16, material=m["gun"], parent=root, uv_tile=0.2, subsurf=1)
    H.plate("HandleMountA", H.rounded_rect(0.05, 0.03, 0.008), 0.04, loc=(0, 0.0, 0.105), material=m["dark"], parent=root, bevel=0.006)
    H.plate("HandleMountB", H.rounded_rect(0.05, 0.03, 0.008), 0.04, loc=(0, 0.16, 0.105), material=m["dark"], parent=root, bevel=0.006)
    H.loft("SightBase", rbox_rings(0.24, 0.34, (0.024, 0.02, ), (0.024, 0.02), 3.0, 3.0, z=0.128, z1=0.128, steps=2), seg=18, material=m["gun"], parent=root, subsurf=1)
    H.plate("SightHood", H.rounded_rect(0.06, 0.012, 0.004), 0.022, loc=(0, 0.345, 0.155), material=m["dark"], parent=root, bevel=0.005)
    H.ellipsoid("SightDot", (0.006, 0.006, 0.006), loc=(0, 0.29, 0.153), material=m["red"], parent=root, seg=12, rings=8)
    # side cable conduit + tube
    H.tube("SideTube", [(0.063, 0.2, -0.01), (0.066, 0.2, 0.03), (0.066, -0.24, 0.03), (0.066, -0.24, 0.07)], [0.011] * 4, seg=12, material=m["dark"], parent=root)
    H.tube("Cable", [(0.07, 0.16, -0.07), (0.055, 0.22, -0.085), (0.0, 0.3, -0.05)], [0.012, 0.012, 0.012], seg=12, material=m["rubber"], parent=root)
    # grips
    H.loft("Grip", rbox_rings(-0.04, -0.005, (0.024, 0.034), (0.024, 0.03), 3.0, 3.0, z=-0.075, z1=-0.15, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.loft("Foregrip", rbox_rings(0.3, 0.365, (0.024, 0.034), (0.024, 0.03), 3.0, 3.0, z=-0.06, z1=-0.135, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.plate("TriggerGuard", H.rounded_rect(0.1, 0.012, 0.005), 0.016, loc=(0, 0.02, -0.07), rot=(math.radians(78), 0, 0), material=m["dark"], parent=root, bevel=0.004)
    # arming lights
    for i in range(3):
        H.ellipsoid(f"ArmLed{i}", (0.011, 0.011, 0.011), loc=(-0.06, 0.12 + i * 0.06, 0.065), material=[m["green"], m["yellow"], m["red"]][i], parent=root, seg=12, rings=8)
    C.empty("Muzzle", loc=(0, 0.84, 0.03), parent=root)
    C.empty("Backblast", loc=(0, -0.47, 0.03), parent=root)
    return root


# =====================================================================================
# 4. REAVER — plasma cleaver: curved blade, emissive edge, spine teeth, wrapped hilt
# =====================================================================================
def build_reaver(m):
    root = C.empty("Reaver")
    # --- blade in the Y-Z plane (thin in X): build with a 2D outline in (Y, Z) then rotate flat
    # outline points as (y, z) mapped to plate XY -> rotate so Y stays forward, Z becomes up
    blade_pts = [
        (0.20, -0.02), (0.26, -0.055), (0.38, -0.07), (0.52, -0.072), (0.66, -0.058), (0.80, -0.02),
        (0.92, 0.045), (1.01, 0.12), (1.055, 0.205), (0.985, 0.19), (0.93, 0.24), (0.86, 0.235),
        (0.78, 0.26), (0.72, 0.228), (0.64, 0.25), (0.57, 0.222), (0.49, 0.235), (0.41, 0.212),
        (0.33, 0.21), (0.25, 0.165), (0.2, 0.11),
    ]
    # plate() builds in XY, extruded along Z. Map (y, z) -> (x=y, y=z) via rotating +90 deg about X:
    # local (x, y, z) -> world (x, -z, y)
    bl = H.plate("Blade", blade_pts, 0.026, loc=(0, 0, 0), rot=(math.radians(90), 0, math.radians(90)), material=m["dark"], parent=root, bevel=0.011, uv_tile=0.3, center=False)
    # spine armour overlay (slightly thicker, behind the cutting edge)
    spine_pts = [
        (0.22, 0.10), (0.245, 0.162), (0.33, 0.207), (0.41, 0.21), (0.49, 0.233), (0.57, 0.22),
        (0.64, 0.248), (0.72, 0.226), (0.78, 0.258), (0.86, 0.233), (0.93, 0.238), (0.985, 0.188),
        (1.0, 0.15), (0.9, 0.12), (0.74, 0.125), (0.55, 0.135), (0.38, 0.14), (0.26, 0.14),
    ]
    H.plate("SpineArmor", spine_pts, 0.04, loc=(0, 0, 0), rot=(math.radians(90), 0, math.radians(90)), material=m["gun_light"], parent=root, bevel=0.012, uv_tile=0.28, center=False)
    # fuller groove plate + glowing plasma fuller line
    fuller_pts = [(0.30, 0.085), (0.33, 0.115), (0.5, 0.11), (0.68, 0.098), (0.84, 0.13), (0.95, 0.16), (0.86, 0.155), (0.68, 0.125), (0.5, 0.137), (0.33, 0.14)]
    H.plate("Fuller", fuller_pts, 0.05, loc=(0, 0, 0), rot=(math.radians(90), 0, math.radians(90)), material=m["dark"], parent=root, bevel=0.008, center=False)
    fuller_glow = [(0.34, 0.101), (0.5, 0.097), (0.68, 0.106), (0.84, 0.126), (0.9, 0.14), (0.84, 0.136), (0.68, 0.118), (0.5, 0.112), (0.34, 0.117)]
    H.plate("FullerGlow", fuller_glow, 0.056, loc=(0, 0, 0), rot=(math.radians(90), 0, math.radians(90)), material=m["orange_dim"], parent=root, bevel=0.004, center=False)
    # cutting edge plasma strips (segmented along the belly curve)
    edge_pts = [(0.26, -0.05), (0.38, -0.066), (0.52, -0.068), (0.66, -0.054), (0.80, -0.016), (0.92, 0.048), (1.01, 0.122), (1.06, 0.205)]
    for i in range(len(edge_pts) - 1):
        a, b = edge_pts[i], edge_pts[i + 1]
        # edge strip as a thin plate segment (quads via H.loft along the edge using a 2-point tube in the Y-Z plane)
        ya, za = a
        yb, zb = b
        pts = [(0, ya, za - 0.006), (0, yb, zb - 0.006)]
        H.tube(f"PlasmaEdge{i}", pts, [(0.019, 0.02), (0.019, 0.02)], seg=10, material=m["orange_glow"], parent=root, smooth=True)
    # spine teeth (curved steel fins along the top)
    for i, (yy, zz) in enumerate(((0.34, 0.205), (0.47, 0.23), (0.6, 0.218), (0.73, 0.226), (0.84, 0.236))):
        H.plate(f"Tooth{i}", [(0.0, 0.0), (0.06, 0.012), (0.075, 0.07), (0.03, 0.045), (-0.03, 0.04)], 0.03, loc=(0, yy, zz), rot=(math.radians(90), 0, math.radians(90)), material=m["steel"], parent=root, bevel=0.006)
    # hazard block near the base of the blade
    H.plate("BladeHazard", H.rounded_rect(0.055, 0.06, 0.012), 0.046, loc=(0, 0.285, 0.055), material=m["yellow"], parent=root, bevel=0.006)
    H.plate("BladeAccent", H.rounded_rect(0.12, 0.03, 0.01), 0.048, loc=(0, 0.36, 0.06), material=m["accent"], parent=root, bevel=0.006)
    # guard / emitter housing (source of the plasma edge)
    H.loft("Guard", rbox_rings(0.185, 0.27, (0.03, 0.075), (0.03, 0.085), 3.0, 3.2, z=0.03, z1=0.035, steps=3), seg=22, material=m["gun"], parent=root, uv_tile=0.25, subsurf=1)
    for sx in (-1, 1):
        H.ellipsoid(f"GuardNode{sx}", (0.02, 0.04, 0.048), loc=(sx * 0.036, 0.225, 0.035), material=m["steel"], parent=root, seg=18, rings=10)
        H.ellipsoid(f"GuardGlow{sx}", (0.012, 0.018, 0.018), loc=(sx * 0.055, 0.225, 0.04), material=m["orange_glow"], parent=root, seg=14, rings=8)
    H.plate("GuardTop", H.rounded_rect(0.11, 0.03, 0.01), 0.05, loc=(0, 0.225, 0.118), material=m["accent"], parent=root, bevel=0.007)
    # hilt: long wrapped sword grip along the blade axis, emitter cell, pommel
    H.loft("Hilt", rbox_rings(-0.13, 0.19, (0.026, 0.038), (0.03, 0.044), 3.0, 3.0, z=0.0, z1=0.02, steps=4), seg=20, material=m["gun"], parent=root, uv_tile=0.22, subsurf=1)
    for i in range(10):
        yy = -0.112 + i * 0.03
        zz = 0.0016 + i * 0.0021
        H.loft(f"Wrap{i}", [
            H.yring(yy - 0.009, 0.033, 0.046, 2.8, z=zz),
            H.yring(yy, 0.036, 0.049, 2.8, z=zz),
            H.yring(yy + 0.009, 0.033, 0.046, 2.8, z=zz),
        ], seg=18, material=m["rubber"], parent=root, cap_start=False, cap_end=False)
    side_plate("HiltPanelL", 0.115, 0.055, 0.075, 0.03, -0.032, material=m["gun_light"], parent=root, bevel=0.005)
    side_plate("HiltGlowL", 0.115, 0.055, 0.05, 0.009, -0.039, material=m["orange_glow"], parent=root, bevel=0.002)
    side_plate("HiltPanelR", 0.115, 0.055, 0.075, 0.03, 0.032, rot_y=-90, material=m["gun_light"], parent=root, bevel=0.005)
    side_plate("HiltGlowR", 0.115, 0.055, 0.05, 0.009, 0.039, rot_y=-90, material=m["orange_glow"], parent=root, bevel=0.002)
    H.loft("Pommel", rbox_rings(-0.2, -0.13, (0.032, 0.044), (0.036, 0.05), 2.8, 3.0, z=0.0, z1=0.0, steps=3), seg=20, material=m["gun"], parent=root, uv_tile=0.22, subsurf=1)
    H.ellipsoid("PommelGlow", (0.022, 0.02, 0.026), loc=(0, -0.208, 0.0), material=m["orange_glow"], parent=root, seg=16, rings=8)
    H.plate("PommelSpike", [(0.0, 0.0), (0.026, 0.012), (0.012, 0.085), (0.0, 0.11), (-0.012, 0.085), (-0.026, 0.012)], 0.03, loc=(0, -0.22, 0.0), rot=(math.radians(-90), 0, math.radians(90)), material=m["steel"], parent=root, bevel=0.006)
    H.tube("HiltCable", [(0.032, 0.18, 0.05), (0.05, 0.14, 0.068), (0.04, 0.075, 0.05)], [0.008, 0.008, 0.008], seg=10, material=m["rubber"], parent=root)
    H.plate("TriggerGuardBlade", [(0.0, 0.0), (0.08, 0.0), (0.11, -0.045), (0.095, -0.05), (0.065, -0.02), (0.0, -0.02)], 0.022, loc=(0, 0.03, -0.035), material=m["dark"], parent=root, bevel=0.005)
    C.empty("Muzzle", loc=(0, 1.06, 0.09), parent=root)
    return root


# =====================================================================================
# 5. THUMPER — kinetic shock projector: flared kinetic bell, pressure tank, coils, gauge
# =====================================================================================
def build_thumper(m):
    root = C.empty("Thumper")
    # main barrel + flared bell with segmented emitter petals
    H.loft("Barrel", [
        H.yring(0.22, 0.07, 0.07, 2.4, z=0.028),
        H.yring(0.5, 0.068, 0.068, 2.4, z=0.028),
        H.yring(0.6, 0.075, 0.075, 2.4, z=0.03),
    ], seg=28, material=m["gun"], parent=root, uv_tile=0.36, subsurf=1)
    H.loft("Bell", [
        H.yring(0.58, 0.078, 0.078, 2.3, z=0.03),
        H.yring(0.72, 0.115, 0.115, 2.2, z=0.03),
        H.yring(0.83, 0.15, 0.15, 2.1, z=0.03),
        H.yring(0.86, 0.158, 0.158, 2.1, z=0.03),
    ], seg=34, material=m["dark"], parent=root, cap_start=False, cap_end=False, subsurf=1)
    C.torus("BellRim", 0.152, 0.022, loc=(0, 0.855, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=34, ring=12)
    C.torus("BellGlowRing", 0.118, 0.01, loc=(0, 0.80, 0.03), rot=(C.rad(90), 0, 0), material=m["cyan"], parent=root, seg=30, ring=8)
    C.torus("BellBand", 0.104, 0.018, loc=(0, 0.70, 0.03), rot=(C.rad(90), 0, 0), material=m["yellow"], parent=root, seg=30, ring=10)
    # emitter core inside bell (glowing)
    H.ellipsoid("EmitterCore", (0.06, 0.035, 0.06), loc=(0, 0.7, 0.03), material=m["cyan"], parent=root, seg=22, rings=12)
    for i in range(6):
        a = i * math.pi / 3 + 0.26
        H.plate(f"BellPetals{i}", [(0.0, 0.0), (0.04, 0.02), (0.115, 0.05), (0.14, 0.012), (0.135, -0.035), (0.05, -0.03)], 0.033, loc=(0.152 * math.cos(a), 0.77, 0.03 + 0.152 * math.sin(a)), rot=(0, math.radians(90 - math.degrees(a)), math.radians(90)), material=m["armor"] if "armor" in m else m["gun"], parent=root, bevel=0.008) if False else None
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        px, pz = 0.137 * math.cos(a), 0.03 + 0.137 * math.sin(a)
        H.plate(f"BellFin{i}", [(0.0, -0.02), (0.03, 0.0), (0.09, 0.01), (0.12, -0.02), (0.0, -0.05)], 0.03, loc=(px, 0.71, pz), rot=(math.radians(90), 0, math.radians(math.degrees(a))), material=m["gun_light"], parent=root, bevel=0.006)
    # receiver housing
    H.loft("Housing", rbox_rings(0.04, 0.3, (0.066, 0.085), (0.062, 0.08), 3.0, 3.1, z=0.035, z1=0.032, mid_bulge=0.007, steps=4), seg=28, material=m["gun"], parent=root, uv_tile=0.34, subsurf=1)
    side_plate("HousingPanelL", 0.16, 0.045, 0.2, 0.1, -0.069, material=m["white"], parent=root, bevel=0.008, r=0.028)
    side_plate("HousingPanelR", 0.16, 0.045, 0.2, 0.1, 0.069, rot_y=-90, material=m["white"], parent=root, bevel=0.008, r=0.028)
    side_plate("HousingGlowL", 0.15, 0.03, 0.12, 0.014, -0.079, material=m["cyan"], parent=root, bevel=0.003, r=0.005)
    side_plate("HousingAccentL", 0.15, 0.072, 0.1, 0.02, -0.078, material=m["accent"], parent=root, bevel=0.004, r=0.006)
    side_plate("HousingHazardL", 0.22, -0.005, 0.06, 0.035, -0.077, material=m["yellow"], parent=root, bevel=0.004, r=0.006)
    for i in range(5):
        side_plate(f"VentL{i}", 0.09 + i * 0.022, 0.07, 0.011, 0.05, -0.083, material=m["dark"], parent=root, bevel=0.003, r=0.004)
    # pressure tank under barrel with bands + valve
    H.tube("Tank", [(0, 0.06, -0.07), (0, 0.2, -0.076), (0, 0.34, -0.07)], [0.052, 0.056, 0.052], seg=24, material=m["tank"], parent=root, uv_tile=0.32, subsurf=1)
    H.ellipsoid("TankEndA", (0.052, 0.04, 0.052), loc=(0, 0.045, -0.07), material=m["dark"], parent=root, seg=22, rings=12)
    H.ellipsoid("TankEndB", (0.052, 0.04, 0.052), loc=(0, 0.355, -0.07), material=m["dark"], parent=root, seg=22, rings=12)
    for i, yy in enumerate((0.1, 0.3)):
        C.torus(f"TankBand{i}", 0.056, 0.011, loc=(0, yy, -0.071), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=26, ring=10)
    H.cyl("Valve", 0.02, 0.05, loc=(0.0, 0.36, -0.03), rot=(math.radians(40), 0, 0), material=m["steel"], parent=root, verts=16)
    # braided hose from tank to bell
    H.tube("Hose", [(0.0, 0.39, -0.085), (0.0, 0.46, -0.1), (0.0, 0.53, -0.07), (0.0, 0.57, -0.01)], [0.02, 0.02, 0.02, 0.02], seg=14, material=m["rubber"], parent=root, subsurf=1)
    # energy coils around barrel
    for i, yy in enumerate((0.33, 0.42, 0.51)):
        C.torus(f"BarrelCoil{i}", 0.074, 0.012, loc=(0, yy, 0.028), rot=(C.rad(90), 0, 0), material=m["copper"], parent=root, seg=28, ring=10)
        C.torus(f"BarrelCoilGlow{i}", 0.076, 0.005, loc=(0, yy, 0.028), rot=(C.rad(90), 0, 0), material=m["cyan"], parent=root, seg=24, ring=8)
    # gauge on the left
    H.cyl("GaugeBody", 0.042, 0.034, loc=(-0.084, 0.15, 0.075), rot=(0, math.radians(90), 0), material=m["steel"], parent=root, verts=24)
    H.cyl("GaugeFace", 0.034, 0.008, loc=(-0.103, 0.15, 0.075), rot=(0, math.radians(90), 0), material=m["cyan_dim"], parent=root, verts=22)
    H.plate("GaugeNeedle", H.rounded_rect(0.005, 0.03, 0.002), 0.006, loc=(-0.108, 0.148, 0.083), rot=(math.radians(20), 0, 0), material=m["orange_glow"], parent=root, bevel=0.001)
    # top rail + sight + accent
    H.loft("TopRail", rbox_rings(0.06, 0.36, (0.026, 0.016), (0.026, 0.016), 3.4, 3.4, z=0.132, z1=0.132, steps=2), seg=18, material=m["dark"], parent=root)
    H.loft("SightBase", rbox_rings(0.2, 0.3, (0.026, 0.02), (0.026, 0.02), 3.0, 3.0, z=0.158, z1=0.158, steps=2), seg=18, material=m["gun"], parent=root, subsurf=1)
    H.plate("SightHood", H.rounded_rect(0.06, 0.012, 0.004), 0.022, loc=(0, 0.305, 0.185), material=m["dark"], parent=root, bevel=0.005)
    H.ellipsoid("SightDot", (0.007, 0.007, 0.007), loc=(0, 0.25, 0.184), material=m["red"], parent=root, seg=12, rings=8)
    # grips + shoulder pad
    H.loft("Grip", rbox_rings(-0.06, -0.02, (0.025, 0.036), (0.025, 0.032), 3.0, 3.0, z=-0.05, z1=-0.13, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.loft("Foregrip", rbox_rings(0.32, 0.39, (0.025, 0.036), (0.025, 0.032), 3.0, 3.0, z=-0.055, z1=-0.135, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.plate("TriggerGuard", H.rounded_rect(0.1, 0.012, 0.005), 0.016, loc=(0, 0.012, -0.048), rot=(math.radians(78), 0, 0), material=m["dark"], parent=root, bevel=0.004)
    H.plate("ShoulderPad", H.rounded_rect(0.15, 0.2, 0.05), 0.05, loc=(0, -0.115, 0.02), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, bevel=0.012)
    H.plate("ShoulderTrim", H.rounded_rect(0.16, 0.028, 0.009), 0.02, loc=(0, -0.09, 0.105), material=m["accent"], parent=root, bevel=0.006)
    H.loft("StockFrame", rbox_rings(-0.11, 0.05, (0.03, 0.05), (0.036, 0.06), 3.0, 3.1, z=0.01, z1=0.02, steps=3), seg=22, material=m["gun"], parent=root, uv_tile=0.28, subsurf=1)
    C.empty("Muzzle", loc=(0, 0.88, 0.03), parent=root)
    return root


def build_all():
    for name, fn in (("breacher", build_breacher), ("lance", build_lance), ("tremor", build_tremor), ("reaver", build_reaver), ("thumper", build_thumper)):
        C.reset_scene()
        m = mats()
        fn(m)
        C.save_blend(os.path.join(BLEND, f"viewmodel_{name}.blend"))
        C.export_glb(os.path.join(OUT, f"viewmodel_{name}.glb"))


if __name__ == "__main__":
    build_all()
