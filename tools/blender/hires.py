"""High-resolution procedural modeling helpers (smooth lofts, tubes, shells, plates).

Everything builds real bmesh geometry (superellipse lofts, parallel-transport tubes,
spherical shells, extruded plates) with smooth shading, UVs and optional Subsurf /
Solidify / Bevel modifiers that are applied by the glTF exporter.
"""
from __future__ import annotations

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import common as C


def _link(name, bm, material=None, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), smooth=True, subsurf=0, edge_split=0.0, recalc=True):
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    if material is not None:
        obj.data.materials.append(material)
    obj.location = Vector(loc)
    obj.rotation_euler = rot
    if parent is not None:
        obj.parent = parent
    if subsurf > 0:
        m = obj.modifiers.new("Subsurf", "SUBSURF")
        m.levels = subsurf
        m.render_levels = subsurf
    if edge_split > 0:
        m = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        m.split_angle = math.radians(edge_split)
        m.use_edge_angle = True
    return obj


def add_subsurf(obj, levels=1):
    m = obj.modifiers.new("Subsurf", "SUBSURF")
    m.levels = levels
    m.render_levels = levels
    return obj


def add_bevel(obj, width, segments=2, angle=40.0):
    m = obj.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    return obj


def _superellipse(t, n):
    ct, st = math.cos(t), math.sin(t)
    e = 2.0 / max(n, 0.2)
    x = math.copysign(abs(ct) ** e, ct)
    y = math.copysign(abs(st) ** e, st)
    return x, y


def zring(z, rx, ry=None, n=2.0, x=0.0, y=0.0, twist=0.0):
    """Ring in the XY plane at height z (u = +X, v = +Y)."""
    return {"c": Vector((x, y, z)), "u": Vector((1, 0, 0)), "v": Vector((0, 1, 0)), "rx": rx, "ry": rx if ry is None else ry, "n": n, "twist": twist}


def yring(y, rx, rz=None, n=2.0, x=0.0, z=0.0, twist=0.0):
    """Ring in the XZ plane at depth y (u = +X, v = +Z) - for limbs / bodies along Blender +Y."""
    return {"c": Vector((x, y, z)), "u": Vector((1, 0, 0)), "v": Vector((0, 0, 1)), "rx": rx, "ry": rx if rz is None else rz, "n": n, "twist": twist}


def xring(x, ry, rz=None, n=2.0, y=0.0, z=0.0, twist=0.0):
    """Ring in the YZ plane at x (u = +Y, v = +Z)."""
    return {"c": Vector((x, y, z)), "u": Vector((0, 1, 0)), "v": Vector((0, 0, 1)), "rx": ry, "ry": ry if rz is None else rz, "n": n, "twist": twist}


def loft(name, rings, seg=24, material=None, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), cap_start=True, cap_end=True,
         subsurf=0, edge_split=0.0, uv_tile=0.0, uv_around=None, smooth=True, phase=0.0):
    """Lofts a closed tube through a list of rings (see zring / yring / xring)."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    rows = []
    centers = []
    for r in rings:
        c, u, v = r["c"], r["u"], r["v"]
        rx, ry, n = r["rx"], r["ry"], r.get("n", 2.0)
        tw = r.get("twist", 0.0)
        ct, st = math.cos(tw), math.sin(tw)
        uu = u * ct + v * st
        vv = -u * st + v * ct
        row = []
        for i in range(seg):
            t = phase + 2.0 * math.pi * i / seg
            sx, sy = _superellipse(t, n)
            row.append(bm.verts.new(c + uu * (sx * rx) + vv * (sy * ry)))
        rows.append(row)
        centers.append(c.copy())
    # arc length along the centres for V coordinate
    arc = [0.0]
    for i in range(1, len(centers)):
        arc.append(arc[-1] + (centers[i] - centers[i - 1]).length)
    circ = 0.0
    if rings:
        r0 = rings[0]
        circ = math.pi * (r0["rx"] + r0["ry"])
    for ri in range(len(rows) - 1):
        a, b = rows[ri], rows[ri + 1]
        for i in range(seg):
            j = (i + 1) % seg
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            if uv_tile > 0:
                u0, u1 = float(i) / seg, float(i + 1) / seg
                v0, v1 = arc[ri] / uv_tile, arc[ri + 1] / uv_tile
                au = (circ / uv_tile) if uv_around is None else uv_around
                for loop, (uu_, vv_) in zip(f.loops, ((u0 * au, v0), (u1 * au, v0), (u1 * au, v1), (u0 * au, v1))):
                    loop[uv].uv = (uu_, vv_)
    if cap_start and rows:
        c0 = bm.verts.new(centers[0])
        row = rows[0]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((c0, row[j], row[i]))
    if cap_end and rows:
        c1 = bm.verts.new(centers[-1])
        row = rows[-1]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((c1, row[i], row[j]))
    return _link(name, bm, material, parent, loc, rot, smooth, subsurf, edge_split)


def tube(name, points, radii, seg=14, material=None, parent=None, loc=(0, 0, 0), rot=(0, 0, 0), cap_start=True,
         cap_end=True, subsurf=0, uv_tile=0.0, smooth=True, edge_split=0.0, up=(0, 0, 1), n=2.0, loc_offsets=False):
    """Sweeps a circular/elliptical profile along a 3D polyline using parallel-transport frames.
    radii: one float or (rx, ry) per point. loc_offsets=True treats points as pivot-relative
    geometry (pivot = `loc`)."""
    pts = [Vector(p) for p in points]
    if loc_offsets:
        # shift geometry by -loc and place the object at loc (so the node pivot is `loc`)
        piv = Vector(loc)
        pts = [p - piv for p in pts]
    m = len(pts)
    tans = []
    for i in range(m):
        if i == 0:
            t = pts[1] - pts[0]
        elif i == m - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[i + 1] - pts[i - 1]
        if t.length < 1e-6:
            t = Vector((0, 0, 1))
        tans.append(t.normalized())
    upv = Vector(up)
    u0 = upv.cross(tans[0])
    if u0.length < 1e-4:
        u0 = Vector((1, 0, 0)).cross(tans[0])
    u0.normalize()
    us = [u0]
    for i in range(1, m):
        prev = us[-1]
        t = tans[i]
        u = prev - t * prev.dot(t)
        if u.length < 1e-5:
            u = Vector((1, 0, 0)).cross(t)
        us.append(u.normalized())
    rings = []
    for i in range(m):
        rr = radii[i] if isinstance(radii, (list, tuple)) else radii
        if isinstance(rr, (list, tuple)):
            rx, ry = rr
        else:
            rx = ry = float(rr)
        t = tans[i]
        u = us[i]
        v = t.cross(u).normalized()
        rings.append({"c": pts[i], "u": u, "v": v, "rx": rx, "ry": ry, "n": n})
    return loft(name, rings, seg=seg, material=material, parent=parent, loc=loc, rot=rot, cap_start=cap_start,
                cap_end=cap_end, subsurf=subsurf, uv_tile=uv_tile, smooth=smooth, edge_split=edge_split)


def ellipsoid(name, radii, loc=(0, 0, 0), rot=(0, 0, 0), material=None, parent=None, seg=24, rings=14, uv_tile=0.0, smooth=True, subsurf=0):
    """UV sphere scaled to an ellipsoid."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    rx, ry, rz = radii
    top = bm.verts.new((0, 0, rz))
    bot = bm.verts.new((0, 0, -rz))
    rows = []
    for j in range(1, rings):
        phi = math.pi * j / rings
        row = []
        for i in range(seg):
            th = 2.0 * math.pi * i / seg
            row.append(bm.verts.new((rx * math.sin(phi) * math.cos(th), ry * math.sin(phi) * math.sin(th), rz * math.cos(phi))))
        rows.append(row)
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((top, rows[0][i], rows[0][j]))
        bm.faces.new((bot, rows[-1][j], rows[-1][i]))
    for r in range(len(rows) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((rows[r][i], rows[r + 1][i], rows[r + 1][j], rows[r][j]))
    if uv_tile > 0:
        for f in bm.faces:
            for loop in f.loops:
                co = loop.vert.co
                uu = (math.atan2(co.y / max(ry, 1e-4), co.x / max(rx, 1e-4)) / (2 * math.pi) + 0.5) * (math.pi * (rx + ry) / uv_tile)
                vv = (co.z / uv_tile)
                loop[uv].uv = (uu, vv)
    return _link(name, bm, material, parent, loc, rot, smooth, subsurf)


def shell(name, radius, phi0, phi1, th0, th1, thick=0.02, seg_p=8, seg_t=14, material=None, parent=None,
          loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1), subsurf=0, uv_tile=0.0, smooth=True, flip=False, surf=None):
    """Spherical shell patch (ellipsoid radii = radius * scale). phi: polar 0..pi from +Z,
    th: azimuth around Z measured from +Y toward +X (0 = front). Solidified inward.
    surf(phi, th) -> Vector lets callers deform the patch."""
    bm = bmesh.new()
    rows = []
    for j in range(seg_p + 1):
        phi = phi0 + (phi1 - phi0) * j / seg_p
        row = []
        for i in range(seg_t + 1):
            th = th0 + (th1 - th0) * i / seg_t
            if surf is not None:
                p = Vector(surf(phi, th))
            else:
                p = Vector((radius * scale[0] * math.sin(phi) * math.sin(th), radius * scale[1] * math.sin(phi) * math.cos(th), radius * scale[2] * math.cos(phi)))
            row.append(bm.verts.new(p))
        rows.append(row)
    for j in range(seg_p):
        for i in range(seg_t):
            a, b, c, d = rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]
            if flip:
                bm.faces.new((a, d, c, b))
            else:
                bm.faces.new((a, b, c, d))
    _ut = uv_tile if uv_tile > 0 else 0.5
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (math.atan2(co.y, co.x) * radius / _ut, math.acos(max(-1.0, min(1.0, co.z / max(radius * scale[2], 1e-4)))) * radius / _ut)
    obj = _link(name, bm, material, parent, loc, rot, smooth, 0, 0.0, recalc=False)
    m = obj.modifiers.new("Solidify", "SOLIDIFY")
    m.thickness = thick
    m.offset = -1.0
    if subsurf > 0:
        ms = obj.modifiers.new("Subsurf", "SUBSURF")
        ms.levels = subsurf
        ms.render_levels = subsurf
    return obj


def plate(name, pts, thick=0.03, loc=(0, 0, 0), rot=(0, 0, 0), material=None, parent=None, bevel=0.008, subsurf=0, uv_tile=0.0, center=True):
    """Extrudes a 2D polygon (XY plane) by `thick` along +Z, with bevel + smooth shading.
    Points are centred around the origin when center=True."""
    pts2 = [(float(p[0]), float(p[1])) for p in pts]
    if center:
        cx = sum(p[0] for p in pts2) / len(pts2)
        cy = sum(p[1] for p in pts2) / len(pts2)
        pts2 = [(p[0] - cx, p[1] - cy) for p in pts2]
    bm = bmesh.new()
    front = [bm.verts.new((x, y, thick * 0.5)) for x, y in pts2]
    back = [bm.verts.new((x, y, -thick * 0.5)) for x, y in pts2]
    n = len(pts2)
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], back[i], back[j], front[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if True:
        _ut = uv_tile if uv_tile > 0 else 0.5
        uv = bm.loops.layers.uv.verify()
        for f in bm.faces:
            fn = f.normal
            ax = max(range(3), key=lambda k: abs(fn[k]))
            for loop in f.loops:
                co = loop.vert.co
                if ax == 2:
                    uu, vv = co.x, co.y
                elif ax == 0:
                    uu, vv = co.y, co.z
                else:
                    uu, vv = co.x, co.z
                loop[uv].uv = (uu / _ut, vv / _ut)
    obj = _link(name, bm, material, parent, loc, rot, True, 0, 0.0, recalc=False)
    if bevel > 0:
        b = obj.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(50)
    if subsurf > 0:
        ms = obj.modifiers.new("Subsurf", "SUBSURF")
        ms.levels = subsurf
        ms.render_levels = subsurf
    return obj


def rounded_rect(w, h, r=0.05, n=4):
    """2D rounded-rectangle outline (CCW) for `plate`."""
    pts = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0.0), (-w / 2 + r, h / 2 - r, 90.0), (-w / 2 + r, -h / 2 + r, 180.0), (w / 2 - r, -h / 2 + r, 270.0)):
        for k in range(n + 1):
            a = math.radians(a0 + 90.0 * k / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def capsule_pts(p0, p1, radius, n=3, scale=(1.0, 1.0)):
    """Points + radii for a limb segment with rounded ends (p0..p1), returns (pts, radii)."""
    a, b = Vector(p0), Vector(p1)
    d = (b - a)
    pts, radii = [], []
    rr = lambda r: (r * scale[0], r * scale[1])
    pts.append(a - d.normalized() * radius * 0.55 if d.length > 1e-5 else a)
    radii.append(rr(radius * 0.62))
    for k in range(1, n + 1):
        pts.append(a + d * (k / (n + 1.0)))
        radii.append(rr(radius))
    pts.append(b + d.normalized() * radius * 0.55 if d.length > 1e-5 else b)
    radii.append(rr(radius * 0.62))
    return pts, radii


def bolt(name, pos, radius=0.012, depth=0.012, material=None, parent=None, rot=(0, 0, 0), seg=8):
    """Small fastener stud."""
    return C.cyl(name, radius, depth, loc=pos, rot=rot, material=material, parent=parent, verts=seg)


# convenience aliases to the primitive helpers in common.py
box = C.box
cyl = C.cyl
sphere = C.sphere
torus = C.torus
empty = C.empty
