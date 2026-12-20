#!/home/vn4k/.local/share/game-dev/venv/bin/python
"""Validate a .glb against the Khronos glTF validator and print asset stats/budgets.

Usage:
    tools/validate_glb.py path/to/asset.glb [--max-tris N] [--strict] [--json]

Exit code: 0 ok, 1 validator errors / budget exceeded, 2 could not read the file.
Requires the dev venv (trimesh, pygltflib) and `gltf_validator` on PATH (~/.local/bin).
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path


def run_validator(glb: Path) -> dict:
    exe = shutil.which("gltf_validator") or str(Path.home() / ".local/bin/gltf_validator")
    if not Path(exe).exists():
        return {"available": False}
    proc = subprocess.run([exe, "-o", str(glb)], capture_output=True, text=True)
    out = {"available": True, "returncode": proc.returncode}
    try:
        data = json.loads(proc.stdout)
        issues = data.get("issues", {})
        out.update(
            numErrors=issues.get("numErrors", 0),
            numWarnings=issues.get("numWarnings", 0),
            numInfos=issues.get("numInfos", 0),
            numHints=issues.get("numHints", 0),
            messages=[m.get("message", "") for m in issues.get("messages", []) if m.get("severity", 0) <= 1][:20],
        )
    except Exception as exc:  # validator output unreadable
        out.update(error=f"validator output unreadable: {exc}", stderr=proc.stderr[-500:])
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("glb", type=Path)
    ap.add_argument("--max-tris", type=int, default=0, help="triangle budget for a single prop (0 = no budget)")
    ap.add_argument("--strict", action="store_true", help="treat validator warnings as failures")
    ap.add_argument("--json", action="store_true", help="print the full report as JSON")
    args = ap.parse_args()

    glb = args.glb.resolve()
    if not glb.is_file():
        print(f"validate_glb: file not found: {glb}", file=sys.stderr)
        return 2

    import trimesh
    from pygltflib import GLTF2

    report: dict = {"file": str(glb), "size_kb": round(glb.stat().st_size / 1024, 1)}
    gltf = GLTF2().load_binary(str(glb))
    report["generator"] = gltf.asset.generator
    report["counts"] = {
        "scenes": len(gltf.scenes or []),
        "nodes": len(gltf.nodes or []),
        "meshes": len(gltf.meshes or []),
        "materials": len(gltf.materials or []),
        "textures": len(gltf.textures or []),
        "images": len(gltf.images or []),
        "animations": len(gltf.animations or []),
        "skins": len(gltf.skins or []),
    }
    report["extensions_used"] = gltf.extensionsUsed or []

    try:
        scene = trimesh.load(str(glb), force="scene")
        geoms = list(scene.geometry.values())
        report["triangles"] = int(sum(len(g.faces) for g in geoms))
        report["vertices"] = int(sum(len(g.vertices) for g in geoms))
        if geoms:
            bounds = scene.bounds  # [[minx,miny,minz],[maxx,maxy,maxz]] in glTF space (+Y up)
            size = bounds[1] - bounds[0]
            report["bbox_min"] = [round(float(v), 3) for v in bounds[0]]
            report["bbox_max"] = [round(float(v), 3) for v in bounds[1]]
            report["size_xyz"] = [round(float(v), 3) for v in size]
            report["on_ground"] = bool(abs(float(bounds[0][1])) <= 0.02)
            report["centered_xz"] = bool(abs(float(bounds[0][0] + bounds[1][0]) / 2) <= 0.05 and abs(float(bounds[0][2] + bounds[1][2]) / 2) <= 0.05)
    except Exception as exc:
        report["mesh_stats_error"] = str(exc)

    report["validator"] = run_validator(glb)

    problems: list[str] = []
    v = report["validator"]
    if v.get("available"):
        if v.get("numErrors", 0) > 0:
            problems.append(f"{v['numErrors']} glTF validation error(s)")
        if args.strict and v.get("numWarnings", 0) > 0:
            problems.append(f"{v['numWarnings']} glTF validation warning(s) (strict)")
    if args.max_tris and report.get("triangles", 0) > args.max_tris:
        problems.append(f"triangle budget exceeded: {report['triangles']} > {args.max_tris}")
    report["problems"] = problems
    report["ok"] = not problems

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        c = report["counts"]
        print(f"{glb.name}: {report['size_kb']} KiB | tris {report.get('triangles', '?')} verts {report.get('vertices', '?')} | size {report.get('size_xyz', '?')} m | nodes {c['nodes']} meshes {c['meshes']} materials {c['materials']} textures {c['textures']} images {c['images']} anims {c['animations']}")
        if report.get("triangles") is not None:
            print(f"  on_ground={report.get('on_ground')} centered_xz={report.get('centered_xz')} generator={report.get('generator')}")
        if v.get("available"):
            print(f"  validator: errors={v.get('numErrors')} warnings={v.get('numWarnings')} infos={v.get('numInfos')}")
            for m in v.get("messages", [])[:5]:
                print(f"    ! {m}")
        else:
            print("  validator: NOT AVAILABLE (install gltf_validator)")
        print("  OK" if report["ok"] else "  PROBLEMS: " + "; ".join(problems))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
