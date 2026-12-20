#!/usr/bin/env python3
"""Measure audio loudness/peaks (EBU R128 via ffmpeg) against game-audio targets.

Usage:
    tools/audio/measure.py FILE [FILE ...] [--target lufs]
    tools/audio/measure.py --dir assets/audio/sfx --target -18

Targets used by the project (see AGENTS.md):
  * SFX one-shots: true peak <= -1 dBTP, integrated roughly -20..-14 LUFS (short sounds vary)
  * Voice lines:   integrated about -18 LUFS, true peak <= -1.5 dBTP
  * Music loops:   integrated about -16 LUFS (menu/ambient -18), true peak <= -1 dBTP

Exit code 1 if any file exceeds the true-peak ceiling or misses the LUFS window (+-2.5 LU).
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

SUMMARY_RE = re.compile(r"Integrated loudness:\s*\n\s*I:\s*(-?[\d.]+) LUFS\s*\n\s*Threshold:\s*(-?[\d.]+) LUFS", re.M)
PEAK_RE = re.compile(r"True peak:\s*\n\s*Peak:\s*(-?[\d.]+) dBFS", re.M)
LRA_RE = re.compile(r"Loudness range:\s*\n\s*LRA:\s*([\d.]+) LU", re.M)


def measure(path: Path) -> dict:
    proc = subprocess.run(
        ["ffmpeg", "-hide_banner", "-nostats", "-i", str(path), "-filter_complex", "ebur128=peak=true:framelog=quiet", "-f", "null", "-"],
        capture_output=True, text=True,
    )
    text = proc.stderr
    out: dict = {"file": str(path)}
    tail = text[text.rfind("Summary:"):] if "Summary:" in text else text
    m = SUMMARY_RE.search(tail)
    if m:
        out["integrated_lufs"] = float(m.group(1))
    m = PEAK_RE.search(tail)
    if m:
        out["true_peak_dbfs"] = float(m.group(1))
    m = LRA_RE.search(tail)
    if m:
        out["lra_lu"] = float(m.group(1))
    dur = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)], capture_output=True, text=True).stdout.strip()
    try:
        out["duration_sec"] = round(float(dur), 2)
    except ValueError:
        pass
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="*", type=Path)
    ap.add_argument("--dir", type=Path, default=None, help="measure every audio file in this directory")
    ap.add_argument("--target", type=float, default=None, help="target integrated LUFS (tolerance +-2.5 LU)")
    ap.add_argument("--peak-ceiling", type=float, default=-1.0, help="max true peak in dBTP (default -1.0)")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()
    files = list(args.files)
    if args.dir:
        files += sorted(p for p in args.dir.iterdir() if p.suffix.lower() in (".wav", ".ogg", ".mp3", ".flac"))
    if not files:
        ap.error("no files given")
    rows = []
    bad = False
    for f in files:
        r = measure(f)
        problems = []
        if "true_peak_dbfs" in r and r["true_peak_dbfs"] > args.peak_ceiling:
            problems.append(f"true peak {r['true_peak_dbfs']} > {args.peak_ceiling} dBTP")
        if args.target is not None and "integrated_lufs" in r and abs(r["integrated_lufs"] - args.target) > 2.5:
            problems.append(f"integrated {r['integrated_lufs']} outside {args.target}±2.5 LUFS")
        r["problems"] = problems
        if problems:
            bad = True
        rows.append(r)
        if not args.json:
            dur = f"{r.get('duration_sec', '?')}s"
            i = f"{r['integrated_lufs']:.1f} LUFS" if "integrated_lufs" in r else "I=?"
            tp = f"{r['true_peak_dbfs']:.1f} dBTP" if "true_peak_dbfs" in r else "TP=?"
            status = "OK " if not problems else "BAD"
            print(f"{status} {f.name:<28} {dur:>7}  {i:>14}  {tp:>14}" + ("  <- " + "; ".join(problems) if problems else ""))
    if args.json:
        print(json.dumps(rows, indent=2))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
