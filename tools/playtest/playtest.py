#!/usr/bin/env python3
"""Run a scripted Godot playtest and collect screenshots, metrics and a report.

Usage:
    tools/playtest/playtest.py --scenario tests/playtest_smoke.json
    tools/playtest/playtest.py --scenario tests/playtest_smoke.json --out dev/playtests/smoke --scene res://scenes/main.tscn

Pipeline:
    godot --path <project> --resolution 1280x720 <scene> -- --playtest <scenario> --playtest-out <out>
    -> Dev autoload executes the steps, saves shots + report.json + metrics.json, quits with 0/1.
    -> this script adds run.log and fails on SCRIPT ERROR / Parse Error lines.

Exit code 0 only when the report exists, report.ok is true and the log has no script errors.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BAD_LOG_RE = re.compile(r"(SCRIPT ERROR|Parse Error|Failed to load script|res://.*\.gd:\d+ - Parse Error)")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--scenario", required=True, type=Path)
    ap.add_argument("--out", type=Path, default=None, help="artifact directory (default dev/playtests/<name>-<ts>)")
    ap.add_argument("--scene", default="", help="scene to run (default: project main scene)")
    ap.add_argument("--resolution", default="1280x720")
    ap.add_argument("--timeout", type=int, default=180, help="seconds before the run is killed")
    ap.add_argument("--overlay", action="store_true", help="keep the debug overlay visible in screenshots")
    ap.add_argument("--mute", action="store_true", help="mute audio for the run")
    ap.add_argument("--godot", default=shutil.which("godot") or "godot")
    ap.add_argument("--keep-open", action="store_true", help="do not pass --playtest-out defaults (debug)")
    args = ap.parse_args()

    scenario = args.scenario if args.scenario.is_absolute() else (Path.cwd() / args.scenario)
    scenario = scenario.resolve()
    if not scenario.is_file():
        print(f"playtest: scenario not found: {scenario}", file=sys.stderr)
        return 2
    name = scenario.stem
    out = args.out or (ROOT / "dev/playtests" / f"{name}-{time.strftime('%Y%m%d-%H%M%S')}")
    out = out if out.is_absolute() else (Path.cwd() / out)
    out = out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    # Clear stale artifacts so an old report can never be mistaken for a fresh one.
    for stale in ("report.json", "metrics.json", "run.log"):
        p = out / stale
        if p.exists():
            p.unlink()

    cmd: list[str] = [args.godot, "--path", str(ROOT), "--resolution", args.resolution]
    if args.scene:
        cmd.append(args.scene)
    cmd += ["--", "--playtest", str(scenario), "--playtest-out", str(out), "--no-mouselook", "--skip-transit", "--fresh-save"]
    if args.overlay:
        cmd.append("--overlay")
    if args.mute:
        cmd.append("--mute")

    print("playtest:", " ".join(cmd), flush=True)
    started = time.monotonic()
    timed_out = False
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, timeout=args.timeout, cwd=str(ROOT))
        stdout, stderr, code = proc.stdout, proc.stderr, proc.returncode
    except subprocess.TimeoutExpired as exc:
        timed_out = True
        stdout = exc.stdout.decode(errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
        stderr = exc.stderr.decode(errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or "")
        code = 124
    elapsed = time.monotonic() - started
    log_text = f"$ {' '.join(cmd)}\n--- exit {code} after {elapsed:.1f}s ---\n--- stdout ---\n{stdout}\n--- stderr ---\n{stderr}\n"
    (out / "run.log").write_text(log_text, encoding="utf-8")

    report_path = out / "report.json"
    report: dict = {}
    if report_path.is_file():
        try:
            report = json.loads(report_path.read_text(encoding="utf-8"))
        except Exception as exc:
            print(f"playtest: report.json unreadable: {exc}", file=sys.stderr)
    bad_lines = [ln for ln in (stdout + "\n" + stderr).splitlines() if BAD_LOG_RE.search(ln)]

    ok = (not timed_out) and code == 0 and bool(report.get("ok")) and not bad_lines
    print(f"artifact dir : {out}")
    print(f"exit code    : {code}{' (TIMEOUT)' if timed_out else ''}   elapsed {elapsed:.1f}s")
    if report:
        m = report.get("metrics", {})
        print(f"report       : ok={report.get('ok')} steps={report.get('step_count')} failed={report.get('failed_steps')} checks={len(report.get('checks', []))} shots={len(report.get('shots', []))}")
        if m.get("frames"):
            dc = m.get("draw_calls", {})
            print(f"metrics      : frames={m.get('frames')} avg_fps={m.get('avg_fps')} p95={m.get('p95_frame_ms')}ms p99={m.get('p99_frame_ms')}ms max={m.get('max_frame_ms')}ms draw_calls_avg={dc.get('avg')} adapter={m.get('adapter')}")
        for c in report.get("checks", []):
            print(f"  check {'PASS' if c.get('passed') else 'FAIL'}: {c.get('node')}.{c.get('property')} {c.get('op')} {c.get('expected')} (actual {c.get('actual')})")
        for c in report.get("calls", []):
            print(f"  call  {c.get('node')}.{c.get('method')} -> {c.get('value', c.get('error'))}")
    else:
        print("report       : MISSING (playtest did not finish)")
    if bad_lines:
        print(f"script errors: {len(bad_lines)}")
        for ln in bad_lines[:10]:
            print("  !", ln)
    if not ok:
        tail = "\n".join((stderr or stdout).splitlines()[-15:])
        print("--- last log lines ---\n" + tail)
    print("RESULT:", "PASS" if ok else "FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
