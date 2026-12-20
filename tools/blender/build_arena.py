"""Builds the OVERPRESSURE arena (arena.glb) from tools/blender/layout.py + emits arena_layout.gd."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common as C
import layout as L

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "models", "arena", "arena.glb")
BLEND = os.path.join(ROOT, "art", "blender", "arena", "arena.blend")
GD = os.path.join(ROOT, "scripts", "data", "arena_layout.gd")


def gpos(cx, cz, u, d, t, n):
    return (cx + t[0] * u + n[0] * d, cz + t[1] * u + n[1] * d)


def gbox(name, cx, cz, sx, sz, h, y0=0.0, yaw=0.0, material=None, bevel=0.0, segments=1, uv_tile=0.0, uv_offset=(0.0, 0.0)):
    return C.box(name, (sx, sz, h), loc=(cx, -cz, y0), rot=(0, 0, C.rad(yaw)), material=material,
                 bevel=bevel, segments=segments, uv_tile=uv_tile, uv_offset=uv_offset, anchor="bottom")


def build():
    C.reset_scene()
    floor_m = C.tex_mat("ConcreteFloor", "env/concrete_floor_albedo.png", "env/concrete_floor_normal.png", roughness=0.86)
    wall_m = C.tex_mat("MetalPanel", "env/metal_panel_albedo.png", "env/metal_panel_normal.png", roughness=0.62, metallic=0.35)
    cont_o = C.tex_mat("ContainerOrange", "env/container_orange_albedo.png", "env/container_orange_normal.png", roughness=0.62, metallic=0.3)
    cont_t = C.tex_mat("ContainerTeal", "env/container_teal_albedo.png", "env/container_teal_normal.png", roughness=0.62, metallic=0.3)
    hazard_m = C.tex_mat("Hazard", "env/hazard_stripes.png", roughness=0.62)
    crate_m = C.tex_mat("CrateMetal", "env/crate_metal_albedo.png", "env/crate_metal_normal.png", roughness=0.62, metallic=0.35)
    rust_m = C.tex_mat("RustySteel", "env/rusty_steel_albedo.png", roughness=0.66, metallic=0.5)
    tread_m = C.tex_mat("TreadPlate", "env/tread_plate_albedo.png", "env/tread_plate_normal.png", roughness=0.5, metallic=0.65)
    dark_m = C.mat("DarkMetal", (0.05, 0.05, 0.055), 0.7, 0.5)
    lamp_glow = C.mat("LampGlow", (1.0, 0.62, 0.25), 0.0, 0.4, emission=(1.0, 0.6, 0.25), emission_strength=9.0)
    gate_glow = C.mat("GateGlow", (1.0, 0.4, 0.1), 0.0, 0.4, emission=(1.0, 0.42, 0.1), emission_strength=5.0)
    teal_glow = C.mat("TealGlow", (0.2, 0.8, 1.0), 0.0, 0.4, emission=(0.2, 0.8, 1.0), emission_strength=6.0)
    H = L.HALF

    # --- floor ---
    gbox("Floor", 0, 0, 52, 52, 0.6, y0=-0.6, material=floor_m, uv_tile=4.0)

    # --- perimeter walls ---
    gbox("Wall_N", 0, -(H + 0.5), 2 * H + 2, 1.0, 9.2, material=wall_m, uv_tile=3.0, bevel=0.05, segments=1)
    gbox("Wall_S", 0, (H + 0.5), 2 * H + 2, 1.0, 9.2, material=wall_m, uv_tile=3.0, bevel=0.05, segments=1)
    gbox("Wall_E", (H + 0.5), 0, 1.0, 2 * H + 2, 9.2, material=wall_m, uv_tile=3.0, bevel=0.05, segments=1)
    gbox("Wall_W", -(H + 0.5), 0, 1.0, 2 * H + 2, 9.2, material=wall_m, uv_tile=3.0, bevel=0.05, segments=1)
    # skirting + top caps
    gbox("Skirt_N", 0, -(H - 0.12), 2 * H, 0.26, 0.7, material=rust_m, uv_tile=2.0, bevel=0.03, segments=1)
    gbox("Skirt_S", 0, (H - 0.12), 2 * H, 0.26, 0.7, material=rust_m, uv_tile=2.0, bevel=0.03, segments=1)
    gbox("Skirt_E", (H - 0.12), 0, 0.26, 2 * H, 0.7, material=rust_m, uv_tile=2.0, bevel=0.03, segments=1)
    gbox("Skirt_W", -(H - 0.12), 0, 0.26, 2 * H, 0.7, material=rust_m, uv_tile=2.0, bevel=0.03, segments=1)
    gbox("Cap_N", 0, -(H + 0.45), 2 * H + 2.3, 1.35, 0.24, y0=9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
    gbox("Cap_S", 0, (H + 0.45), 2 * H + 2.3, 1.35, 0.24, y0=9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
    gbox("Cap_E", (H + 0.45), 0, 1.35, 2 * H + 2.3, 0.24, y0=9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
    gbox("Cap_W", -(H + 0.45), 0, 1.35, 2 * H + 2.3, 0.24, y0=9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
    # buttresses
    for i, x in enumerate((-16.0, -8.0, 8.0, 16.0)):
        gbox(f"Buttress_N{i}", x, -(H - 0.28), 0.55, 0.56, 9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
        gbox(f"Buttress_S{i}", x, (H - 0.28), 0.55, 0.56, 9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
        gbox(f"Buttress_E{i}", (H - 0.28), x, 0.56, 0.55, 9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
        gbox(f"Buttress_W{i}", -(H - 0.28), x, 0.56, 0.55, 9.2, material=rust_m, uv_tile=2.0, bevel=0.04, segments=1)
    # pipes along the north/south walls (high up)
    C.cyl("Pipe_N", 0.15, 47.0, loc=(0, (H - 0.2), 6.9), axis="x", material=rust_m, verts=10, uv_tile=2.0)
    C.cyl("Pipe_S", 0.15, 47.0, loc=(0, -(H - 0.2), 6.9), axis="x", material=rust_m, verts=10, uv_tile=2.0)
    C.cyl("Pipe_N2", 0.09, 47.0, loc=(0, (H - 0.14), 6.35), axis="x", material=rust_m, verts=8, uv_tile=2.0)
    C.cyl("Pipe_S2", 0.09, 47.0, loc=(0, -(H - 0.14), 6.35), axis="x", material=rust_m, verts=8, uv_tile=2.0)

    # --- central platform + hazard ring ---
    C.cyl("CenterPlatform", L.CENTER_RADIUS, L.CENTER_HEIGHT, loc=(0, 0, 0), material=tread_m, verts=28, uv_tile=2.2, anchor="bottom")
    for i in range(14):
        a = 2 * math.pi * i / 14
        r = 4.15
        gbox(f"MarkRing_{i}", r * math.sin(a), -r * math.cos(a), 1.2, 0.26, 0.012, y0=0.002, yaw=-math.degrees(a), material=hazard_m, uv_tile=0.9)

    # --- containers ---
    csx, csz, ch = L.CONTAINER_SIZE
    for i, (x, z, yaw, variant) in enumerate(L.CONTAINERS):
        material = cont_o if variant == "orange" else cont_t
        gbox(f"Container_{i+1}", x, z, csx, csz, ch, yaw=yaw, material=material, uv_tile=3.6, uv_offset=(i * 0.31, 0.04 + i * 0.07), bevel=0.05, segments=2)
        cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        for ci, (lx, lz) in enumerate(((-(csx / 2 - 0.1), -(csz / 2 - 0.05)), ((csx / 2 - 0.1), -(csz / 2 - 0.05)), (-(csx / 2 - 0.1), (csz / 2 - 0.05)), ((csx / 2 - 0.1), (csz / 2 - 0.05)))):
            wx = x + lx * cy + lz * sy
            wz = z - lx * sy + lz * cy
            for top_y, tag in ((0.02, "b"), (ch - 0.28, "t")):
                gbox(f"ContainerCorner_{i+1}_{tag}{ci}", wx, wz, 0.30, 0.22, 0.26, y0=top_y, yaw=yaw, material=rust_m, uv_tile=0.8, bevel=0.025, segments=1)

    # --- barriers ---
    bsx, bsz, bh = L.BARRIER_SIZE
    for i, (x, z, yaw) in enumerate(L.BARRIERS):
        gbox(f"Barrier_{i+1}", x, z, bsx, bsz, bh - 0.14, yaw=yaw, material=floor_m, uv_tile=2.0, uv_offset=(0.2 * i, 0.1 * i), bevel=0.05, segments=2)
        gbox(f"BarrierTop_{i+1}", x, z, bsx + 0.04, bsz + 0.04, 0.14, y0=bh - 0.14, yaw=yaw, material=hazard_m, uv_tile=1.1, bevel=0.025, segments=1)

    # --- crates ---
    for i, (x, z, yaw, sc) in enumerate(L.CRATES):
        s = L.CRATE_SIZE * sc
        gbox(f"Crate_{i+1}", x, z, s, s, s, yaw=yaw, material=crate_m, uv_tile=s, uv_offset=(0.13 * i, 0.07 * i), bevel=0.035, segments=2)

    # --- pillars ---
    for i, (x, z) in enumerate(L.PILLARS):
        gbox(f"PillarBase_{i+1}", x, z, 1.4, 1.4, 0.65, material=floor_m, uv_tile=1.6, uv_offset=(i * 0.3, 0.1), bevel=0.045, segments=2)
        gbox(f"Pillar_{i+1}", x, z, 1.0, 1.0, 9.2, material=rust_m, uv_tile=2.0, uv_offset=(0.1 * i, 0.2 * i), bevel=0.045, segments=1)

    # --- raised platforms ---
    for pi, (px, pz, sx, sz, top) in enumerate(L.PLATFORMS):
        gbox(f"Platform_{pi+1}", px, pz, sx, sz, L.PLATFORM_THICK, y0=top - L.PLATFORM_THICK, material=tread_m, uv_tile=2.0, bevel=0.03, segments=1)
        for e in (-1, 1):
            gbox(f"PlatformEdge_{pi+1}_{e}", px, pz + e * (sz / 2 - 0.14), sx - 0.12, 0.22, 0.014, y0=top + 0.001, material=hazard_m, uv_tile=1.0)
        col_h = top - L.PLATFORM_THICK
        cs = L.PLATFORM_COLUMN
        for ci, (dx, dz) in enumerate(((-(sx / 2 - 0.45), -(sz / 2 - 0.35)), (sx / 2 - 0.45, -(sz / 2 - 0.35)), (-(sx / 2 - 0.45), sz / 2 - 0.35), (sx / 2 - 0.45, sz / 2 - 0.35))):
            gbox(f"PlatformCol_{pi+1}_{ci+1}", px + dx, pz + dz, cs, cs, col_h, material=rust_m, uv_tile=1.5, bevel=0.03, segments=1)

    # --- gates ---
    inward = {"x": (0.0, 1.0), "z": (1.0, 0.0)}
    for g in L.GATES:
        gid = g["id"]
        wx, wz = g["wall"]
        axis = g["axis"]
        if axis == "x":
            n = (0.0, 1.0 if wz < 0 else -1.0)   # into arena
            t = (1.0, 0.0)
            yaw = 0.0
        else:
            n = (1.0 if wx < 0 else -1.0, 0.0)
            t = (0.0, 1.0)
            yaw = 90.0
        def gp(u, d):
            return gpos(wx, wz, u, d, t, n)
        # jambs
        for side, u in (("L", -2.35), ("R", 2.35)):
            px, pz = gp(u, 0.17)
            gbox(f"GateFrame_{gid}_{side}", px, pz, 0.55, 0.36, 4.6, yaw=yaw, material=hazard_m, uv_tile=1.1, bevel=0.035, segments=2)
        px, pz = gp(0, 0.19)
        gbox(f"GateFrame_{gid}_top", px, pz, 5.4, 0.42, 0.62, y0=4.6, yaw=yaw, material=rust_m, uv_tile=1.6, bevel=0.04, segments=1)
        gbox(f"GateFrame_{gid}_hazard", px, pz, 5.46, 0.46, 0.2, y0=5.22, yaw=yaw, material=hazard_m, uv_tile=1.1, bevel=0.02, segments=1)
        px, pz = gp(0, 0.40)
        gbox(f"GateGlow_{gid}", px, pz, 3.9, 0.06, 0.26, y0=4.25, yaw=yaw, material=gate_glow)
        px, pz = gp(0, 1.75)
        gbox(f"MarkGate_{gid}", px, pz, 4.2, 0.42, 0.012, y0=0.002, yaw=yaw, material=hazard_m, uv_tile=1.0)

    # --- corner lamp masts ---
    for i, l in enumerate(L.LAMPS):
        lx, lz = l["x"], l["z"]
        C.cyl(f"LampPole_{i}", 0.11, 7.3, loc=(lx, -lz, 0.0), material=rust_m, verts=10, uv_tile=1.5, anchor="bottom")
        gbox(f"LampBase_{i}", lx, lz, 0.46, 0.46, 0.5, material=dark_m, bevel=0.04, segments=1)
        dx, dz = -lx, -lz
        dl = math.hypot(dx, dz)
        dx, dz = dx / dl, dz / dl
        yaw = math.degrees(math.atan2(dx, dz))
        ax, az = lx + dx * 0.5, lz + dz * 0.5
        gbox(f"LampArm_{i}", ax, az, 0.13, 1.1, 0.13, y0=7.08, yaw=yaw, material=dark_m, bevel=0.025, segments=1)
        hx, hz = lx + dx * 1.0, lz + dz * 1.0
        gbox(f"LampHead_{i}", hx, hz, 0.62, 0.42, 0.2, y0=7.02, yaw=yaw, material=dark_m, bevel=0.04, segments=1)
        gbox(f"LampGlass_{i}", hx, hz, 0.52, 0.34, 0.06, y0=6.97, yaw=yaw, material=lamp_glow)

    # --- wall accent glow strips ---
    for i, wl in enumerate(L.WALL_LIGHTS):
        zw = -(H - 0.07) if wl["z"] < 0 else (H - 0.07)
        gbox(f"WallGlow_{i}", wl["x"], zw, 2.8, 0.08, 0.3, y0=wl["y"] - 0.15, material=teal_glow)

    # remove default camera/light junk (none, factory empty) and export
    C.save_blend(BLEND)
    C.export_glb(OUT)
    L.emit_gdscript(GD)


if __name__ == "__main__":
    build()
