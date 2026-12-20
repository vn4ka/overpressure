"""Builds standalone props: explosive barrel (root 'Barrel', origin at base centre)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "props")
BLEND = os.path.join(ROOT, "art", "blender", "props")


def build_barrel():
    C.reset_scene()
    red = C.tex_mat("BarrelRed", "env/barrel_red_albedo.png", roughness=0.55, metallic=0.45)
    steel = C.tex_mat("BarrelSteel", "env/rusty_steel_albedo.png", roughness=0.5, metallic=0.6)
    dark = C.mat("BarrelDark", (0.04, 0.04, 0.045), 0.6, 0.5)
    root = C.empty("Barrel")
    r, h = 0.32, 1.02
    C.cyl("Body", r, h, loc=(0, 0, 0), material=red, parent=root, verts=20, uv_tile=1.08, uv_around=2.0, anchor="bottom")
    for i, z in enumerate((0.04, 0.34, 0.68, 0.98)):
        C.torus(f"Rib{i}", r + 0.006, 0.018, loc=(0, 0, z), material=steel, parent=root, seg=22, ring=6)
    C.cyl("Top", r - 0.03, 0.04, loc=(0, 0, h - 0.035), material=steel, parent=root, verts=20, anchor="bottom", uv_tile=0.6)
    C.cyl("TopInset", r - 0.09, 0.03, loc=(0, 0, h - 0.002), material=dark, parent=root, verts=18, anchor="bottom")
    C.cyl("Bung", 0.045, 0.05, loc=(0.13, 0.05, h), material=steel, parent=root, verts=10, anchor="bottom", uv_tile=0.3)
    C.box("LabelPlate", (0.16, 0.02, 0.12), loc=(0, -0.33, 0.52), material=dark, parent=root, bevel=0.008, segments=1)
    C.save_blend(os.path.join(BLEND, "barrel.blend"))
    C.export_glb(os.path.join(OUT, "barrel.glb"))


if __name__ == "__main__":
    build_barrel()
