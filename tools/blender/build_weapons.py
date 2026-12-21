"""Builds the four high-res first-person viewmodels (barrel along +Y -> Godot -Z forward):
VULCAN plasma rifle, HAVOC rapid rocket launcher, REAVER plasma cleaver, THUMPER kinetic projector.

Smooth lofts, tubes, shells and plates with PBR armor textures, subtle emissive details and a
`Muzzle` empty on every weapon.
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
        "green": C.mat("SightGreen", (0.15, 0.9, 0.35), 0.0, 0.4, emission=(0.15, 0.9, 0.35), emission_strength=3.0),
        "cyan": C.mat("CoilCyan", (0.12, 0.7, 0.95), 0.0, 0.4, emission=(0.12, 0.7, 0.95), emission_strength=2.8),
        "cyan_dim": C.mat("CellCyan", (0.06, 0.36, 0.52), 0.25, 0.4, emission=(0.1, 0.55, 0.85), emission_strength=1.15),
        "red": C.mat("SightRed", (1.0, 0.12, 0.05), 0.0, 0.4, emission=(1.0, 0.12, 0.05), emission_strength=3.0),
        "orange_glow": C.mat("PlasmaOrange", (1.0, 0.36, 0.07), 0.0, 0.4, emission=(1.0, 0.36, 0.07), emission_strength=3.2),
        "orange_dim": C.mat("PlasmaOrangeDim", (0.45, 0.18, 0.05), 0.25, 0.45, emission=(1.0, 0.38, 0.07), emission_strength=0.85),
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
# 1. VULCAN — plasma assault rifle: angular receiver, vented shroud, energy cell, holo scope
# =====================================================================================
def build_vulcan(m):
    root = C.empty("Vulcan")
    # skeleton stock + pad + cheek plate
    H.loft("Stock", rbox_rings(-0.30, -0.055, (0.026, 0.048), (0.034, 0.066), 3.0, 3.2, z=0.008, z1=0.02, steps=4), seg=22, material=m["gun"], parent=root, uv_tile=0.3, subsurf=1)
    H.plate("StockPad", H.rounded_rect(0.052, 0.13, 0.02), 0.03, loc=(0, -0.315, 0.004), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, bevel=0.01)
    side_plate("StockPanelL", -0.19, 0.03, 0.13, 0.04, -0.036, material=m["white"], parent=root, bevel=0.006, r=0.012)
    side_plate("StockGlowL", -0.2, 0.03, 0.07, 0.009, -0.041, material=m["cyan"], parent=root, bevel=0.002, r=0.004)
    # receiver
    H.loft("Receiver", rbox_rings(-0.07, 0.25, (0.04, 0.07), (0.038, 0.064), 3.2, 3.3, z=0.018, z1=0.026, mid_bulge=0.004, steps=5), seg=26, material=m["gun"], parent=root, uv_tile=0.3, subsurf=1)
    side_plate("ReceiverPanelL", 0.07, 0.036, 0.2, 0.082, -0.046, material=m["white"], parent=root, bevel=0.008, r=0.022)
    side_plate("ReceiverPanelR", 0.07, 0.036, 0.2, 0.082, 0.046, rot_y=-90, material=m["white"], parent=root, bevel=0.008, r=0.022)
    side_plate("EnergyLineL", 0.09, 0.062, 0.15, 0.012, -0.055, material=m["cyan"], parent=root, bevel=0.003, r=0.005)
    side_plate("AccentL", -0.01, 0.0, 0.055, 0.03, -0.055, material=m["accent"], parent=root, bevel=0.004, r=0.007)
    side_plate("HazardL", 0.16, 0.004, 0.06, 0.028, -0.054, material=m["yellow"], parent=root, bevel=0.004, r=0.006)
    # ejection vent + glow
    H.plate("Vent", H.rounded_rect(0.07, 0.03, 0.008), 0.02, loc=(0.046, 0.07, 0.07), rot=(math.radians(90), math.radians(-90), 0), material=m["dark"], parent=root, bevel=0.004)
    H.plate("VentGlow", H.rounded_rect(0.03, 0.012, 0.004), 0.012, loc=(0.058, 0.07, 0.07), rot=(math.radians(90), math.radians(-90), 0), material=m["cyan"], parent=root, bevel=0.003)
    # vented front shroud + barrel + coils
    H.loft("Shroud", rbox_rings(0.23, 0.57, (0.037, 0.05), (0.029, 0.036), 3.2, 3.1, z=0.03, z1=0.034, steps=4), seg=24, material=m["gun_light"], parent=root, uv_tile=0.3, subsurf=1)
    for i in range(4):
        yy = 0.28 + i * 0.065
        side_plate(f"VentL{i}", yy, 0.046, 0.04, 0.018, -0.041, material=m["dark"], parent=root, bevel=0.003, r=0.005)
        side_plate(f"VentR{i}", yy, 0.046, 0.04, 0.018, 0.041, rot_y=-90, material=m["dark"], parent=root, bevel=0.003, r=0.005)
    for i, yy in enumerate((0.30, 0.40, 0.50)):
        C.torus(f"Coil{i}", 0.05, 0.009, loc=(0, yy, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=24, ring=8)
        C.torus(f"CoilGlow{i}", 0.051, 0.004, loc=(0, yy, 0.03), rot=(C.rad(90), 0, 0), material=m["cyan"], parent=root, seg=22, ring=6)
    H.tube("Barrel", [(0, 0.54, 0.038), (0, 0.68, 0.038), (0, 0.74, 0.038)], [0.017, 0.015, 0.015], seg=16, material=m["steel"], parent=root)
    H.loft("MuzzleBrake", rbox_rings(0.66, 0.77, (0.025, 0.025), (0.03, 0.03), 2.4, 2.4, z=0.038, z1=0.038, steps=3), seg=20, material=m["dark"], parent=root, subsurf=1)
    H.cyl("MuzzleGlow", 0.014, 0.012, loc=(0, 0.772, 0.038), rot=(math.radians(90), 0, 0), material=m["cyan_dim"], parent=root, verts=14)
    side_plate("ShroudAccentL", 0.5, 0.048, 0.07, 0.014, -0.033, material=m["accent"], parent=root, bevel=0.003, r=0.004)
    # under-barrel energy cell (glowing core in an armoured cradle)
    H.loft("CellCradle", rbox_rings(0.08, 0.28, (0.03, 0.034), (0.03, 0.034), 3.2, 3.2, z=-0.066, z1=-0.066, steps=3), seg=20, material=m["gun_light"], parent=root, uv_tile=0.25, subsurf=1)
    H.loft("CellGlow", rbox_rings(0.10, 0.26, (0.022, 0.03), (0.022, 0.03), 2.2, 2.2, z=-0.066, z1=-0.066, steps=3), seg=18, material=m["cyan_dim"], parent=root)
    H.loft("CellCap", rbox_rings(0.26, 0.3, (0.034, 0.038), (0.03, 0.034), 3.0, 3.0, z=-0.066, z1=-0.066, steps=2), seg=18, material=m["accent"], parent=root, subsurf=1)
    for i, yy in enumerate((0.13, 0.18, 0.23)):
        H.loft(f"CellBand{i}", [H.yring(yy - 0.008, 0.037, 0.041, 3.0, z=-0.066), H.yring(yy + 0.008, 0.037, 0.041, 3.0, z=-0.066)], seg=18, material=m["dark"], parent=root)
    # holo scope + rail
    H.loft("TopRail", rbox_rings(-0.03, 0.2, (0.022, 0.012), (0.022, 0.012), 3.4, 3.4, z=0.098, z1=0.098, steps=2), seg=16, material=m["dark"], parent=root)
    H.tube("ScopeTube", [(0, -0.02, 0.132), (0, 0.06, 0.136), (0, 0.2, 0.134)], [0.021, 0.025, 0.024], seg=20, material=m["gun"], parent=root, uv_tile=0.2, subsurf=1)
    H.tube("ScopeHood", [(0, 0.2, 0.134), (0, 0.235, 0.134)], [0.024, 0.029], seg=20, material=m["gun_light"], parent=root, subsurf=1)
    H.cyl("ScopeLens", 0.021, 0.01, loc=(0, 0.238, 0.134), rot=(math.radians(90), 0, 0), material=m["cyan_dim"], parent=root, verts=20)
    H.cyl("ScopeEye", 0.019, 0.02, loc=(0, -0.03, 0.132), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, verts=18)
    for i, yy in enumerate((0.03, 0.15)):
        H.plate(f"ScopeMount{i}", H.rounded_rect(0.03, 0.035, 0.008), 0.036, loc=(0, yy, 0.112), material=m["dark"], parent=root, bevel=0.005)
    # grip + trigger
    H.loft("Grip", rbox_rings(-0.085, -0.05, (0.024, 0.034), (0.024, 0.03), 3.0, 3.0, z=-0.03, z1=-0.115, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.plate("TriggerGuard", H.rounded_rect(0.095, 0.012, 0.005), 0.016, loc=(0, -0.02, -0.036), rot=(math.radians(78), 0, 0), material=m["dark"], parent=root, bevel=0.004)
    H.plate("Trigger", H.rounded_rect(0.016, 0.03, 0.006), 0.012, loc=(0, 0.004, -0.015), rot=(math.radians(16), 0, 0), material=m["steel"], parent=root, bevel=0.003)
    C.empty("Muzzle", loc=(0, 0.78, 0.038), parent=root)
    return root


# =====================================================================================
# 2. HAVOC — rapid rocket launcher: flared tube, side rocket drum, carry handle, hazard trim
# =====================================================================================
def build_havoc(m):
    root = C.empty("Havoc")
    # main launch tube
    H.loft("Tube", [
        H.yring(-0.16, 0.062, 0.062, 2.2, z=0.03), H.yring(-0.08, 0.07, 0.07, 2.2, z=0.03),
        H.yring(0.15, 0.072, 0.072, 2.2, z=0.03), H.yring(0.45, 0.07, 0.07, 2.2, z=0.03),
        H.yring(0.6, 0.078, 0.078, 2.2, z=0.03),
    ], seg=28, material=m["gun"], parent=root, uv_tile=0.4, subsurf=1)
    # flared muzzle bell + rim + glow ring
    H.loft("Bell", [
        H.yring(0.58, 0.078, 0.078, 2.2, z=0.03), H.yring(0.69, 0.098, 0.098, 2.2, z=0.03),
        H.yring(0.76, 0.118, 0.118, 2.2, z=0.03), H.yring(0.79, 0.122, 0.122, 2.2, z=0.03),
    ], seg=32, material=m["gun_light"], parent=root, cap_start=False, cap_end=False, subsurf=1)
    C.torus("BellRim", 0.122, 0.016, loc=(0, 0.79, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=32, ring=10)
    C.torus("BellGlow", 0.094, 0.011, loc=(0, 0.745, 0.03), rot=(C.rad(90), 0, 0), material=m["orange_glow"], parent=root, seg=28, ring=8)
    H.cyl("Bore", 0.092, 0.02, loc=(0, 0.765, 0.03), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=26)
    # armour bands + hazard ring
    for i, (y0, y1) in enumerate(((-0.1, -0.02), (0.1, 0.2), (0.38, 0.46))):
        H.loft(f"Band{i}", rbox_rings(y0, y1, (0.078, 0.078), (0.078, 0.078), 2.5, 2.5, z=0.03, z1=0.03, steps=2), seg=26, material=m["white"] if i == 1 else m["gun_light"], parent=root, uv_tile=0.35, subsurf=1)
    H.loft("HazardBand", [H.yring(0.5, 0.074, 0.074, 2.2, z=0.03), H.yring(0.505, 0.078, 0.078, 2.2, z=0.03), H.yring(0.555, 0.078, 0.078, 2.2, z=0.03), H.yring(0.56, 0.074, 0.074, 2.2, z=0.03)], seg=28, material=m["yellow"], parent=root)
    # side rocket drum on the left (visible from the player's view)
    H.cyl("Drum", 0.078, 0.25, loc=(-0.088, 0.12, -0.015), rot=(math.radians(90), 0, 0), material=m["gun_light"], parent=root, verts=26, uv_tile=0.32, uv_around=2.0, subsurf=1) if False else None
    H.tube("Drum", [(-0.088, 0.0, -0.015), (-0.088, 0.24, -0.015)], [0.08, 0.08], seg=26, material=m["gun_light"], parent=root, uv_tile=0.32, subsurf=1)
    for i, yy in enumerate((0.03, 0.12, 0.21)):
        C.torus(f"DrumBand{i}", 0.082, 0.011, loc=(-0.088, yy, -0.015), rot=(C.rad(90), 0, 0), material=m["copper"], parent=root, seg=26, ring=8)
        H.cyl(f"DrumTip{i}", 0.02, 0.02, loc=(-0.168, yy, -0.015), rot=(0, math.radians(90), 0), material=m["orange_glow"] if i == 1 else m["accent"], parent=root, verts=14, uv_tile=0.2, uv_around=1.0)
    H.cyl("DrumCapA", 0.086, 0.03, loc=(-0.088, 0.0, -0.015), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=26)
    H.cyl("DrumCapB", 0.086, 0.03, loc=(-0.088, 0.245, -0.015), rot=(math.radians(90), 0, 0), material=m["dark"], parent=root, verts=26)
    # carry handle + sight
    H.tube("Handle", [(0.0, 0.04, 0.1), (0.0, 0.07, 0.155), (0.0, 0.21, 0.155), (0.0, 0.24, 0.1)], [0.018, 0.016, 0.016, 0.018], seg=16, material=m["gun_light"], parent=root, subsurf=1)
    H.loft("SightBase", rbox_rings(0.3, 0.4, (0.026, 0.022), (0.026, 0.022), 3.0, 3.0, z=0.118, z1=0.118, steps=2), seg=18, material=m["gun"], parent=root, subsurf=1)
    H.plate("SightHood", H.rounded_rect(0.065, 0.012, 0.004), 0.024, loc=(0, 0.4, 0.15), material=m["dark"], parent=root, bevel=0.005)
    H.ellipsoid("SightDot", (0.007, 0.007, 0.007), loc=(0, 0.345, 0.148), material=m["red"], parent=root, seg=12, rings=8)
    # rear exhaust cone + shoulder rest
    H.loft("Exhaust", [H.yring(-0.15, 0.068, 0.068, 2.3, z=0.03), H.yring(-0.22, 0.082, 0.082, 2.3, z=0.03), H.yring(-0.26, 0.088, 0.088, 2.3, z=0.03)], seg=26, material=m["dark"], parent=root, uv_tile=0.28, subsurf=1, cap_start=False)
    C.torus("ExhaustRim", 0.088, 0.012, loc=(0, -0.262, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=26, ring=8)
    H.cyl("ExhaustGlow", 0.056, 0.02, loc=(0, -0.25, 0.03), rot=(math.radians(90), 0, 0), material=m["orange_dim"], parent=root, verts=22)
    H.plate("ShoulderPad", H.rounded_rect(0.16, 0.2, 0.055), 0.05, loc=(0, -0.21, 0.04), rot=(math.radians(90), 0, 0), material=m["rubber"], parent=root, bevel=0.012)
    H.plate("ShoulderTrim", H.rounded_rect(0.17, 0.028, 0.009), 0.02, loc=(0, -0.185, 0.125), material=m["accent"], parent=root, bevel=0.006)
    # under-barrel rail, grips, trigger guard
    H.loft("UnderRail", rbox_rings(0.02, 0.44, (0.03, 0.026), (0.03, 0.026), 3.0, 3.0, z=-0.035, z1=-0.035, steps=2), seg=18, material=m["gun_light"], parent=root, uv_tile=0.25, subsurf=1)
    H.loft("Grip", rbox_rings(-0.04, 0.0, (0.025, 0.036), (0.025, 0.032), 3.0, 3.0, z=-0.05, z1=-0.135, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.loft("Foregrip", rbox_rings(0.28, 0.34, (0.025, 0.036), (0.025, 0.032), 3.0, 3.0, z=-0.085, z1=-0.145, steps=4), seg=18, material=m["rubber"], parent=root, subsurf=1)
    H.plate("TriggerGuard", H.rounded_rect(0.1, 0.012, 0.005), 0.016, loc=(0, 0.02, -0.072), rot=(math.radians(78), 0, 0), material=m["dark"], parent=root, bevel=0.004)
    # side details: accent stripe + ammo LEDs
    side_plate("AccentL", 0.05, 0.04, 0.12, 0.022, -0.075, material=m["accent"], parent=root, bevel=0.004, r=0.006)
    side_plate("AccentR", 0.05, 0.04, 0.12, 0.022, 0.075, rot_y=-90, material=m["accent"], parent=root, bevel=0.004, r=0.006)
    for i in range(3):
        H.ellipsoid(f"Led{i}", (0.011, 0.011, 0.011), loc=(0.074, 0.3 + i * 0.045, 0.062), material=[m["green"], m["yellow"], m["red"]][i], parent=root, seg=12, rings=8)
    C.torus("TubeRingA", 0.073, 0.008, loc=(0, 0.26, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=26, ring=8)
    C.empty("Muzzle", loc=(0, 0.8, 0.03), parent=root)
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
    for name, fn in (("vulcan", build_vulcan), ("havoc", build_havoc), ("reaver", build_reaver), ("thumper", build_thumper)):
        C.reset_scene()
        m = mats()
        fn(m)
        C.save_blend(os.path.join(BLEND, f"viewmodel_{name}.blend"))
        C.export_glb(os.path.join(OUT, f"viewmodel_{name}.glb"))


if __name__ == "__main__":
    build_all()
