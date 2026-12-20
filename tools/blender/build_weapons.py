"""Builds the three first-person weapons in Blender (barrel along +Y -> Godot -Z forward)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "weapons")
BLEND = os.path.join(ROOT, "art", "blender", "weapons")


def mats():
    return {
        "gun": C.mat("Gunmetal", (0.075, 0.08, 0.09), 0.9, 0.36),
        "steel": C.mat("Steel", (0.20, 0.21, 0.23), 0.88, 0.42),
        "poly": C.mat("Polymer", (0.04, 0.045, 0.05), 0.0, 0.72),
        "accent": C.mat("AccentOrange", (0.75, 0.32, 0.05), 0.25, 0.5),
        "yellow": C.mat("HazardYellow", (0.80, 0.58, 0.07), 0.2, 0.55),
        "copper": C.mat("CoilCopper", (0.60, 0.34, 0.13), 0.92, 0.32),
        "green": C.mat("SightGreen", (0.25, 1.0, 0.45), 0.0, 0.4, emission=(0.25, 1.0, 0.45), emission_strength=5.0),
        "cyan": C.mat("CoilCyan", (0.2, 0.85, 1.0), 0.0, 0.4, emission=(0.2, 0.85, 1.0), emission_strength=6.0),
        "cyan_dim": C.mat("CellCyan", (0.1, 0.5, 0.7), 0.2, 0.4, emission=(0.15, 0.7, 0.95), emission_strength=1.6),
        "red": C.mat("SightRed", (1.0, 0.2, 0.1), 0.0, 0.4, emission=(1.0, 0.2, 0.1), emission_strength=5.0),
        "olive": C.mat("OliveTube", (0.10, 0.115, 0.085), 0.55, 0.52),
    }


def build_breacher(m):
    root = C.empty("Breacher")
    # receiver
    C.box("Receiver", (0.070, 0.30, 0.085), loc=(0, 0.05, 0.025), material=m["gun"], parent=root, bevel=0.007, segments=2)
    C.box("ReceiverTop", (0.050, 0.19, 0.02), loc=(0, 0.10, 0.075), material=m["gun"], parent=root, bevel=0.004, segments=1)
    # barrel + heat shield
    C.cyl("Barrel", 0.0165, 0.58, loc=(0, 0.47, 0.048), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, verts=12)
    C.box("Shroud", (0.052, 0.24, 0.052), loc=(0, 0.40, 0.046), material=m["gun"], parent=root, bevel=0.005, segments=1)
    for i in range(4):
        C.box(f"Vent{i}", (0.056, 0.018, 0.014), loc=(0, 0.31 + i * 0.055, 0.046), material=m["poly"], parent=root, bevel=0.002, segments=1)
    # magazine tube
    C.cyl("MagTube", 0.0155, 0.48, loc=(0, 0.42, 0.004), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, verts=12)
    C.cyl("MagCap", 0.019, 0.03, loc=(0, 0.675, 0.004), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=12)
    # pump forend (animated separately)
    pump = C.box("Pump", (0.064, 0.18, 0.062), loc=(0, 0.34, 0.012), material=m["poly"], parent=root, bevel=0.010, segments=2)
    for i in range(5):
        C.box(f"PumpRib{i}", (0.068, 0.012, 0.066), loc=(0, 0.275 + i * 0.032, 0.012), material=m["gun"], parent=pump, bevel=0.003, segments=1)
    # stock + grip
    C.box("Stock", (0.056, 0.27, 0.088), loc=(0, -0.205, 0.0), rot=(C.rad(-7), 0, 0), material=m["poly"], parent=root, bevel=0.012, segments=2)
    C.box("StockPad", (0.060, 0.03, 0.105), loc=(0, -0.345, -0.012), rot=(C.rad(-7), 0, 0), material=m["gun"], parent=root, bevel=0.008, segments=1)
    C.box("Grip", (0.046, 0.058, 0.115), loc=(0, -0.075, -0.062), rot=(C.rad(16), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("TriggerGuard", (0.014, 0.085, 0.008), loc=(0, -0.025, -0.03), material=m["gun"], parent=root, bevel=0.002, segments=1)
    # shell carrier with accent shells
    C.box("SideSaddle", (0.022, 0.13, 0.036), loc=(0.045, 0.035, 0.02), material=m["poly"], parent=root, bevel=0.004, segments=1)
    for i in range(3):
        C.cyl(f"Shell{i}", 0.0115, 0.06, loc=(0.060, -0.005 + i * 0.04, 0.02), material=m["accent"], parent=root, verts=10)
    # sights + clamp
    C.box("Clamp", (0.058, 0.024, 0.082), loc=(0, 0.655, 0.028), material=m["gun"], parent=root, bevel=0.004, segments=1)
    C.box("FrontSightBase", (0.016, 0.022, 0.03), loc=(0, 0.655, 0.086), material=m["gun"], parent=root, bevel=0.003, segments=1)
    C.box("FrontSightDot", (0.006, 0.006, 0.008), loc=(0, 0.655, 0.104), material=m["green"], parent=root)
    C.box("RearSight", (0.034, 0.018, 0.022), loc=(0, 0.03, 0.092), material=m["gun"], parent=root, bevel=0.003, segments=1)
    C.box("RearSightDot", (0.005, 0.005, 0.005), loc=(0, 0.024, 0.104), material=m["green"], parent=root)
    C.box("AccentStripe", (0.072, 0.03, 0.012), loc=(0, 0.16, 0.0), material=m["accent"], parent=root, bevel=0.002, segments=1)
    C.empty("Muzzle", loc=(0, 0.77, 0.048), parent=root)
    C.empty("EjectPort", loc=(0.045, 0.09, 0.045), parent=root)
    return root


def build_lance(m):
    root = C.empty("Lance")
    C.box("Body", (0.060, 0.36, 0.10), loc=(0, 0.02, 0.0), material=m["gun"], parent=root, bevel=0.008, segments=2)
    C.box("Chassis", (0.070, 0.20, 0.04), loc=(0, 0.05, -0.055), material=m["poly"], parent=root, bevel=0.006, segments=1)
    C.box("Stock", (0.05, 0.28, 0.10), loc=(0, -0.29, -0.012), material=m["poly"], parent=root, bevel=0.012, segments=2)
    C.box("CheekRest", (0.046, 0.15, 0.03), loc=(0, -0.24, 0.052), material=m["poly"], parent=root, bevel=0.008, segments=1)
    C.box("StockPad", (0.055, 0.028, 0.12), loc=(0, -0.44, -0.015), material=m["gun"], parent=root, bevel=0.008, segments=1)
    C.box("Grip", (0.046, 0.052, 0.11), loc=(0, -0.09, -0.095), rot=(C.rad(16), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("Foregrip", (0.042, 0.055, 0.10), loc=(0, 0.27, -0.095), rot=(C.rad(-8), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    # twin rails
    for s in (-1, 1):
        C.box(f"Rail{s}", (0.014, 0.66, 0.024), loc=(s * 0.026, 0.50, 0.028), material=m["steel"], parent=root, bevel=0.003, segments=1)
        C.box(f"RailBase{s}", (0.02, 0.30, 0.03), loc=(s * 0.026, 0.25, 0.022), material=m["gun"], parent=root, bevel=0.004, segments=1)
    # accelerator coils
    for i in range(5):
        y = 0.24 + i * 0.105
        C.torus(f"Coil{i}", 0.046, 0.013, loc=(0, y, 0.028), rot=(C.rad(90), 0, 0), material=m["copper"], parent=root)
        C.torus(f"CoilGlow{i}", 0.031, 0.006, loc=(0, y, 0.028), rot=(C.rad(90), 0, 0), material=m["cyan"], parent=root, seg=16, ring=6)
    # capacitor cells
    for s in (-1, 1):
        C.cyl(f"Cell{s}", 0.019, 0.16, loc=(s * 0.047, 0.03, -0.005), rot=(C.rad(90), 0, 0), material=m["cyan_dim"], parent=root, verts=12)
        C.cyl(f"CellCapA{s}", 0.022, 0.02, loc=(s * 0.047, 0.115, -0.005), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=12)
        C.cyl(f"CellCapB{s}", 0.022, 0.02, loc=(s * 0.047, -0.055, -0.005), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=12)
    # scope
    C.cyl("ScopeTube", 0.023, 0.24, loc=(0, 0.10, 0.105), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=14)
    C.cyl("ScopeFront", 0.028, 0.05, loc=(0, 0.225, 0.105), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=14)
    C.cyl("ScopeLens", 0.022, 0.004, loc=(0, 0.252, 0.105), rot=(C.rad(90), 0, 0), material=m["cyan_dim"], parent=root, verts=14)
    C.box("ScopeMountA", (0.03, 0.022, 0.05), loc=(0, 0.03, 0.07), material=m["gun"], parent=root, bevel=0.003, segments=1)
    C.box("ScopeMountB", (0.03, 0.022, 0.05), loc=(0, 0.17, 0.07), material=m["gun"], parent=root, bevel=0.003, segments=1)
    C.box("Accent", (0.064, 0.025, 0.014), loc=(0, 0.185, 0.0), material=m["accent"], parent=root, bevel=0.002, segments=1)
    C.empty("Muzzle", loc=(0, 0.83, 0.028), parent=root)
    return root


def build_tremor(m):
    root = C.empty("Tremor")
    C.cyl("Tube", 0.058, 0.98, loc=(0, 0.20, 0.03), rot=(C.rad(90), 0, 0), material=m["olive"], parent=root, verts=18)
    C.cyl("Flare", 0.074, 0.10, loc=(0, 0.72, 0.03), rot=(C.rad(90), 0, 0), material=m["olive"], parent=root, verts=18, radius2=0.060)
    C.cyl("Breech", 0.064, 0.08, loc=(0, -0.30, 0.03), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=18)
    C.torus("ExhaustRing", 0.062, 0.013, loc=(0, -0.335, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root)
    for i, y in enumerate((0.04, 0.30, 0.56)):
        C.torus(f"Band{i}", 0.061, 0.008, loc=(0, y, 0.03), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root)
    C.cyl("HazardBand", 0.0605, 0.075, loc=(0, 0.44, 0.03), rot=(C.rad(90), 0, 0), material=m["yellow"], parent=root, verts=18)
    C.box("TopRail", (0.03, 0.36, 0.02), loc=(0, 0.10, 0.096), material=m["gun"], parent=root, bevel=0.004, segments=1)
    C.box("Grip", (0.046, 0.055, 0.115), loc=(0, 0.02, -0.075), rot=(C.rad(14), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("Foregrip", (0.042, 0.055, 0.10), loc=(0, 0.33, -0.075), rot=(C.rad(-6), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("TriggerGuard", (0.014, 0.09, 0.01), loc=(0, 0.085, -0.035), material=m["gun"], parent=root, bevel=0.002, segments=1)
    C.box("ShoulderPad", (0.075, 0.035, 0.17), loc=(0, -0.345, 0.02), material=m["poly"], parent=root, bevel=0.012, segments=2)
    C.box("SightBase", (0.03, 0.08, 0.03), loc=(0, 0.2, 0.12), material=m["gun"], parent=root, bevel=0.004, segments=1)
    C.box("SightHood", (0.046, 0.012, 0.05), loc=(0, 0.245, 0.15), material=m["gun"], parent=root, bevel=0.003, segments=1)
    C.box("SightDot", (0.007, 0.007, 0.007), loc=(0, 0.2, 0.142), material=m["red"], parent=root)
    for s in (-1, 1):
        C.cyl(f"SideTube{s}", 0.012, 0.30, loc=(s * 0.062, 0.15, 0.0), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=10)
    C.empty("Muzzle", loc=(0, 0.79, 0.03), parent=root)
    C.empty("Backblast", loc=(0, -0.37, 0.03), parent=root)
    return root


def build_reaver(m):
    root = C.empty("Reaver")
    edge = C.mat("BladePlasma", (1.0, 0.45, 0.1), 0.0, 0.4, emission=(1.0, 0.42, 0.08), emission_strength=8.0)
    edge_dim = C.mat("BladePlasmaDim", (0.55, 0.22, 0.05), 0.2, 0.45, emission=(1.0, 0.4, 0.08), emission_strength=2.2)
    blade_steel = C.mat("BladeSteel", (0.30, 0.31, 0.34), 0.95, 0.24)
    C.box("Grip", (0.046, 0.058, 0.12), loc=(0, -0.07, -0.055), rot=(C.rad(14), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("Pommel", (0.055, 0.04, 0.07), loc=(0, -0.135, -0.085), rot=(C.rad(14), 0, 0), material=m["gun"], parent=root, bevel=0.012, segments=1)
    C.box("Hilt", (0.055, 0.26, 0.07), loc=(0, 0.09, 0.0), material=m["gun"], parent=root, bevel=0.012, segments=2)
    C.box("Guard", (0.17, 0.04, 0.11), loc=(0, 0.235, 0.015), material=m["steel"], parent=root, bevel=0.012, segments=1)
    C.box("GuardGlow", (0.175, 0.02, 0.03), loc=(0, 0.235, 0.062), material=edge_dim, parent=root)
    # main cleaver blade (flat faces sideways)
    C.box("Blade", (0.022, 0.62, 0.17), loc=(0, 0.56, 0.075), material=blade_steel, parent=root, bevel=0.012, segments=2)
    C.box("BladeTip", (0.022, 0.20, 0.15), loc=(0, 0.955, 0.10), rot=(C.rad(-22), 0, 0), material=blade_steel, parent=root, bevel=0.012, segments=2)
    C.box("Spine", (0.034, 0.56, 0.03), loc=(0, 0.55, 0.165), material=m["gun"], parent=root, bevel=0.008, segments=1)
    for i in range(5):
        C.box(f"Tooth{i}", (0.03, 0.045, 0.05), loc=(0, 0.34 + i * 0.11, 0.195), rot=(C.rad(-18), 0, 0), material=m["steel"], parent=root, bevel=0.006, segments=1)
    C.box("PlasmaEdge", (0.03, 0.62, 0.024), loc=(0, 0.565, -0.012), material=edge, parent=root)
    C.box("PlasmaTip", (0.03, 0.19, 0.024), loc=(0, 0.955, 0.028), rot=(C.rad(-22), 0, 0), material=edge, parent=root)
    C.box("Fuller", (0.028, 0.40, 0.02), loc=(0, 0.52, 0.085), material=edge_dim, parent=root)
    C.box("BladeHazard", (0.028, 0.075, 0.155), loc=(0, 0.30, 0.075), material=m["yellow"], parent=root)
    C.box("AccentGrip", (0.05, 0.07, 0.02), loc=(0, 0.02, 0.045), material=m["accent"], parent=root, bevel=0.005, segments=1)
    C.empty("Muzzle", loc=(0, 1.06, 0.07), parent=root)
    return root


def build_thumper(m):
    root = C.empty("Thumper")
    tank = C.mat("ThumperTank", (0.72, 0.36, 0.06), 0.35, 0.45)
    gauge = C.mat("ThumperGauge", (0.3, 0.85, 1.0), 0.0, 0.4, emission=(0.3, 0.85, 1.0), emission_strength=4.0)
    C.cyl("Barrel", 0.075, 0.42, loc=(0, 0.30, 0.025), rot=(C.rad(90), 0, 0), material=m["olive"], parent=root, verts=18)
    C.cyl("Bell", 0.155, 0.20, loc=(0, 0.60, 0.025), rot=(C.rad(90), 0, 0), material=m["gun"], parent=root, verts=18, radius2=0.08)
    C.torus("BellRim", 0.152, 0.024, loc=(0, 0.695, 0.025), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root)
    C.torus("BellBand", 0.10, 0.018, loc=(0, 0.535, 0.025), rot=(C.rad(90), 0, 0), material=m["yellow"], parent=root, seg=18, ring=6)
    C.box("Housing", (0.135, 0.24, 0.15), loc=(0, 0.14, 0.03), material=m["gun"], parent=root, bevel=0.022, segments=2)
    C.cyl("Tank", 0.056, 0.28, loc=(0, 0.17, -0.075), rot=(C.rad(90), 0, 0), material=tank, parent=root, verts=14)
    for i, y in enumerate((0.06, 0.28)):
        C.torus(f"TankBand{i}", 0.060, 0.010, loc=(0, y, -0.075), rot=(C.rad(90), 0, 0), material=m["steel"], parent=root, seg=14, ring=6)
    C.cyl("Hose", 0.022, 0.20, loc=(0, 0.46, -0.045), rot=(C.rad(78), 0, 0), material=m["poly"], parent=root, verts=8)
    C.box("Grip", (0.046, 0.058, 0.115), loc=(0, -0.02, -0.06), rot=(C.rad(14), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("Foregrip", (0.042, 0.055, 0.10), loc=(0, 0.33, -0.085), rot=(C.rad(-6), 0, 0), material=m["poly"], parent=root, bevel=0.010, segments=2)
    C.box("ShoulderPad", (0.075, 0.035, 0.17), loc=(0, -0.14, 0.02), material=m["poly"], parent=root, bevel=0.012, segments=2)
    C.box("TopRail", (0.03, 0.24, 0.02), loc=(0, 0.24, 0.115), material=m["gun"], parent=root, bevel=0.004, segments=1)
    C.cyl("Gauge", 0.035, 0.028, loc=(-0.085, 0.15, 0.075), rot=(0, C.rad(90), 0), material=m["gun"], parent=root, verts=14)
    C.cyl("GaugeFace", 0.026, 0.006, loc=(-0.10, 0.15, 0.075), rot=(0, C.rad(90), 0), material=gauge, parent=root, verts=14)
    C.box("Accent", (0.14, 0.03, 0.03), loc=(0, 0.24, 0.11), material=m["accent"], parent=root, bevel=0.005, segments=1)
    C.box("HazardBand", (0.16, 0.04, 0.165), loc=(0, 0.10, 0.03), material=m["yellow"], parent=root, bevel=0.008, segments=1)
    C.empty("Muzzle", loc=(0, 0.75, 0.025), parent=root)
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
