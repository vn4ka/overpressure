"""Export a .blend to a game-ready .glb with the project's conventions.

Run inside Blender (headless or GUI):

    blender --background path/to/asset.blend --python tools/blender/export_glb.py -- \
        --out path/to/asset.glb [--selected] [--collection NAME] [--no-anim] [--no-apply]

Conventions (see AGENTS.md):
  * +Y up in glTF (Blender's exporter converts Z-up -> Y-up), units are metres.
  * Origin at the base centre of the asset (sits on the ground at z=0 in Blender).
  * Materials export as glTF PBR; images are embedded in the .glb.
  * No cameras/lights in exported assets.
"""

from __future__ import annotations

import argparse
import os
import sys

import bpy


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser(description="Export .blend -> .glb")
    ap.add_argument("--out", required=True, help="output .glb path")
    ap.add_argument("--selected", action="store_true", help="export only selected objects")
    ap.add_argument("--collection", default="", help="export only this collection (by name)")
    ap.add_argument("--no-anim", action="store_true", help="skip animations")
    ap.add_argument("--no-apply", action="store_true", help="do not apply modifiers")
    return ap.parse_args(argv)


def select_collection(name: str) -> None:
    col = bpy.data.collections.get(name)
    if col is None:
        raise SystemExit(f"export_glb: collection '{name}' not found")
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    for obj in col.all_objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = col.all_objects[0] if col.all_objects else None


def main() -> None:
    args = parse_args()
    out_path = os.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    use_selection = bool(args.selected)
    use_active_collection = False
    if args.collection:
        select_collection(args.collection)
        use_selection = True

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=use_selection,
        use_active_collection=use_active_collection,
        export_apply=not args.no_apply,
        export_yup=True,
        export_animations=not args.no_anim,
        export_skins=True,
        export_morph=True,
        export_cameras=False,
        export_lights=False,
        export_extras=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=False,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_draco_mesh_compression_enable=False,
    )
    size = os.path.getsize(out_path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    tris = sum(sum(max(len(p.vertices) - 2, 1) for p in o.data.polygons) for o in meshes)
    print(f"export_glb: wrote {out_path} ({size / 1024:.1f} KiB, {len(meshes)} mesh objects, ~{tris} tris)")


if __name__ == "__main__":
    main()
