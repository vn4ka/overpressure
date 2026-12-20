"""Renders studio preview images of .glb/.blend assets with Cycles (CPU) for visual review.

Usage:
    blender --background --python tools/blender/preview.py -- assets/models/bots/trooper.glb dev/previews/trooper --views front,back,side
"""
import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
src = argv[0]
out_prefix = argv[1]
views_arg = argv[2] if len(argv) > 2 else "front,back"
res = argv[3] if len(argv) > 3 else "720x900"
samples = int(argv[4]) if len(argv) > 4 else 40

bpy.ops.wm.read_factory_settings(use_empty=True)
if src.endswith(".blend"):
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(src))
    # keep only objects + world; drop existing cameras/lights
    for o in list(bpy.data.objects):
        if o.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(o)
else:
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(src))

scene = bpy.context.scene
# ---- bounds of all meshes ----
mn = Vector((1e9, 1e9, 1e9))
mx = Vector((-1e9, -1e9, -1e9))
deps = bpy.context.evaluated_depsgraph_get()
for o in scene.objects:
    if o.type != "MESH":
        continue
    ev = o.evaluated_get(deps)
    for c in ev.bound_box:
        w = ev.matrix_world @ Vector(c)
        for i in range(3):
            mn[i] = min(mn[i], w[i])
            mx[i] = max(mx[i], w[i])
center = (mn + mx) * 0.5
size = mx - mn
maxd = max(size.x, size.y, size.z, 0.5)

# ---- studio ----
world = bpy.data.worlds.new("Studio")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg is not None:
    bg.inputs[0].default_value = (0.035, 0.042, 0.06, 1.0)
    bg.inputs[1].default_value = 0.55

# floor
bpy.ops.mesh.primitive_plane_add(size=maxd * 14.0, location=(center.x, center.y, mn.z - 0.001))
floor = bpy.context.active_object
fm = bpy.data.materials.new("Floor")
fm.use_nodes = True
fb = next(n for n in fm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
fb.inputs["Base Color"].default_value = (0.08, 0.085, 0.095, 1)
fb.inputs["Roughness"].default_value = 0.42
fb.inputs["Metallic"].default_value = 0.2
floor.data.materials.append(fm)


def add_area(name, loc, energy, color, sz):
    ld = bpy.data.lights.new(name, "AREA")
    ld.energy = energy
    ld.color = color
    ld.size = sz
    lo = bpy.data.objects.new(name, ld)
    scene.collection.objects.link(lo)
    lo.location = loc
    d = (center - Vector(loc))
    lo.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return lo


S = maxd
add_area("Key", center + Vector((S * 1.6, S * 2.2, S * 1.9)), 260.0 * S * S, (1.0, 0.93, 0.85), S * 1.6)
add_area("Fill", center + Vector((-S * 2.4, S * 1.2, S * 0.6)), 110.0 * S * S, (0.55, 0.72, 1.0), S * 2.2)
add_area("Rim", center + Vector((-S * 0.8, -S * 2.4, S * 1.8)), 320.0 * S * S, (0.45, 0.8, 1.0), S * 1.4)
add_area("Warm", center + Vector((S * 2.0, -S * 1.4, S * 0.5)), 120.0 * S * S, (1.0, 0.45, 0.2), S * 1.2)

cam_d = bpy.data.cameras.new("Cam")
cam_d.lens = 62.0
cam = bpy.data.objects.new("Cam", cam_d)
scene.collection.objects.link(cam)
scene.camera = cam

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = samples
scene.cycles.use_denoising = True
w, h = [int(v) for v in res.split("x")]
scene.render.resolution_x = w
scene.render.resolution_y = h
scene.render.film_transparent = False
scene.view_settings.view_transform = "Filmic" if "Filmic" in [e.identifier for e in bpy.types.ColorManagedViewSettings.bl_rna.properties["view_transform"].enum_items] else scene.view_settings.view_transform
scene.view_settings.look = "None"

VIEWS = {
    # (azimuth from +Y front, elevation deg, distance multiplier)
    "front": (28.0, 8.0, 1.0),
    "back": (150.0, 10.0, 1.0),
    "side": (88.0, 6.0, 1.0),
    "top": (25.0, 42.0, 1.05),
    "low": (-32.0, -4.0, 1.0),
    "hero": (35.0, 12.0, 0.92),
}
os.makedirs(os.path.dirname(os.path.abspath(out_prefix)), exist_ok=True)
dist = maxd * 2.55 + 0.35
for v in views_arg.split(","):
    az, el, dm = VIEWS.get(v, VIEWS["front"])
    a = math.radians(az)
    e = math.radians(el)
    # az=0 looks at the FRONT (+Y side) of the model, moving toward +X
    dirv = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = center + dirv * dist * dm
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = f"{out_prefix}_{v}.png"
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)
