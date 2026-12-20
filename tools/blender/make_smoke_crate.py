"""Builds the smoke-test prop (a wooden crate with metal bands) and saves .blend + .glb.

    blender --background --python tools/blender/make_smoke_crate.py -- \
        --blend art/blender/smoke/prop_crate.blend --glb assets/models/smoke/prop_crate.glb

Blender sources live under art/ (which has a .gdignore so Godot never imports .blend files);
only exported .glb files belong under assets/models/.
"""

from __future__ import annotations

import argparse
import os
import sys

import bpy


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--blend", required=True)
    ap.add_argument("--glb", required=True)
    return ap.parse_args(argv)


def make_material(name: str, color: tuple[float, float, float], roughness: float, metallic: float = 0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def add_box(name: str, size: tuple[float, float, float], center: tuple[float, float, float], mat, bevel: float = 0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    return obj


def main() -> None:
    args = parse_args()
    blend_path = os.path.abspath(args.blend)
    glb_path = os.path.abspath(args.glb)
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    wood = make_material("Crate_Wood", (0.42, 0.25, 0.11), 0.78)
    metal = make_material("Crate_Metal", (0.22, 0.23, 0.25), 0.38, metallic=0.85)

    root = bpy.data.objects.new("prop_crate", None)
    root.empty_display_size = 0.2
    bpy.context.scene.collection.objects.link(root)

    # Crate body: 1 m cube, base centre at the origin (z from 0 to 1).
    body = add_box("Crate_Body", (1.0, 1.0, 1.0), (0.0, 0.0, 0.5), wood, bevel=0.035)
    body.parent = root

    for band_name, z in (("Band_Low", 0.2), ("Band_High", 0.8)):
        band = add_box(band_name, (1.035, 1.035, 0.11), (0.0, 0.0, z), metal, bevel=0.012)
        band.parent = root

    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"make_smoke_crate: saved {blend_path}")

    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_extras=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"make_smoke_crate: wrote {glb_path} ({os.path.getsize(glb_path) / 1024:.1f} KiB)")


if __name__ == "__main__":
    main()
