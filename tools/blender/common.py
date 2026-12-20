"""Shared Blender helpers for OVERPRESSURE asset scripts (Blender 5.x, headless-friendly)."""
from __future__ import annotations

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

TEX = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "textures")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, color=(0.5, 0.5, 0.5), metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


def tex_mat(name, albedo_rel, normal_rel=None, roughness=0.8, metallic=0.0, normal_strength=1.0, tint=(1, 1, 1), emission_rel=None, emission_strength=0.0):
    """Image-textured PBR material. Mesh UVs must already be scaled to tile counts.
    emission_rel (optional): path to an emissive texture multiplied by emission_strength."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_rel:
        eimg = bpy.data.images.load(os.path.join(TEX, emission_rel))
        etex = nt.nodes.new("ShaderNodeTexImage")
        etex.image = eimg
        etex.location = (-520, 480)
        nt.links.new(etex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    img = bpy.data.images.load(os.path.join(TEX, albedo_rel))
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.location = (-520, 200)
    if tuple(tint) != (1, 1, 1):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[6].default_value = (0, 0, 0, 1)
        mix.inputs[7].default_value = (*tint, 1)
        nt.links.new(tex.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if normal_rel:
        nimg = bpy.data.images.load(os.path.join(TEX, normal_rel))
        nimg.colorspace_settings.name = "Non-Color"
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = nimg
        ntex.location = (-520, -200)
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nmap.location = (-260, -200)
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def _finish(name, bm, material, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), coll=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(obj)
    if material is not None:
        obj.data.materials.append(material)
    obj.location = Vector(loc)
    obj.rotation_euler = rot
    if parent is not None:
        obj.parent = parent
    return obj


def bevel_bm(bm, width, segments=1):
    if width <= 0 or not bm.edges:
        return
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=width, offset_type="OFFSET", segments=segments, profile=0.5, affect="EDGES", clamp_overlap=True)


def box_uv(bm, tile=1.0, offset=(0.0, 0.0)):
    """World-scale box projection: UVs in tiles of `tile` metres."""
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for loop in f.loops:
            co = loop.vert.co
            if ax == 2:
                u, v = co.x, co.y
            elif ax == 0:
                u, v = co.y, co.z
            else:
                u, v = co.x, co.z
            loop[uv].uv = (u / tile + offset[0], v / tile + offset[1])


def box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), material=None, parent=None, bevel=0.0, segments=1, uv_tile=0.0, uv_offset=(0.0, 0.0), coll=None, anchor="center"):
    """Axis-aligned box of full dimensions `size`. anchor='bottom' puts local origin at base centre."""
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
        if anchor == "bottom":
            v.co.z += sz * 0.5
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bevel > 0:
        bevel_bm(bm, bevel, segments)
    if uv_tile > 0:
        box_uv(bm, uv_tile, uv_offset)
    return _finish(name, bm, material, parent, loc, rot, coll)


def cyl(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), material=None, parent=None, verts=16, radius2=None, uv_tile=0.0, uv_around=1.0, coll=None, anchor="center", axis="z"):
    bm = bmesh.new()
    r2 = radius if radius2 is None else radius2
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=radius, radius2=r2, depth=depth)
    if uv_tile > 0:
        uv = bm.loops.layers.uv.verify()
        bm.faces.ensure_lookup_table()
        for f in bm.faces:
            cap = abs(f.normal.z) > 0.9
            for loop in f.loops:
                co = loop.vert.co
                if cap:
                    loop[uv].uv = (co.x / uv_tile + 0.5, co.y / uv_tile + 0.5)
                else:
                    ang = math.atan2(co.y, co.x)
                    loop[uv].uv = (ang / (2 * math.pi) * uv_around, co.z / uv_tile + 0.5)
    if axis == "y":
        bmesh.ops.rotate(bm, verts=bm.verts[:], cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90), 3, "X"))
    elif axis == "x":
        bmesh.ops.rotate(bm, verts=bm.verts[:], cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"))
    if anchor == "bottom":
        for v in bm.verts:
            v.co.z += depth * 0.5
    return _finish(name, bm, material, parent, loc, rot, coll)


def sphere(name, radius, loc=(0, 0, 0), rot=(0, 0, 0), material=None, parent=None, segments=16, rings=10, coll=None, anchor="center"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius)
    if anchor == "bottom":
        for v in bm.verts:
            v.co.z += radius
    return _finish(name, bm, material, parent, loc, rot, coll)


def torus(name, major, minor, loc=(0, 0, 0), rot=(0, 0, 0), material=None, parent=None, seg=20, ring=8, coll=None):
    bm = bmesh.new()
    for i in range(seg):
        a = 2 * math.pi * i / seg
        pass
    # build via bmesh manually
    verts = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        ringv = []
        for j in range(ring):
            b = 2 * math.pi * j / ring
            r = major + minor * math.cos(b)
            ringv.append(bm.verts.new((r * math.cos(a), r * math.sin(a), minor * math.sin(b))))
        verts.append(ringv)
    uv = bm.loops.layers.uv.verify()
    for i in range(seg):
        for j in range(ring):
            a, b = verts[i][j], verts[(i + 1) % seg][j]
            c, d = verts[(i + 1) % seg][(j + 1) % ring], verts[i][(j + 1) % ring]
            f = bm.faces.new((a, b, c, d))
            u0, u1 = float(i) / seg, float(i + 1) / seg
            v0, v1 = float(j) / ring, float(j + 1) / ring
            for loop, (uu, vv) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                loop[uv].uv = (uu, vv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return _finish(name, bm, material, parent, loc, rot, coll)


def empty(name, loc=(0, 0, 0), rot=(0, 0, 0), parent=None, size=0.1, coll=None):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = size
    (coll or bpy.context.scene.collection).objects.link(e)
    e.location = Vector(loc)
    e.rotation_euler = rot
    if parent is not None:
        e.parent = parent
    return e


def collection(name):
    c = bpy.data.collections.get(name)
    if c is None:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def export_glb(path, selection=None, apply_modifiers=True):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    if selection is not None:
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        for o in selection:
            o.select_set(True)
        bpy.context.view_layer.objects.active = selection[0]
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(path),
        export_format="GLB",
        use_selection=selection is not None,
        export_apply=apply_modifiers,
        export_yup=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_extras=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"export_glb: {path} ({os.path.getsize(path) / 1024:.1f} KiB)")


def save_blend(path):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path))
    print(f"saved blend: {path}")


def rad(deg):
    return math.radians(deg)
