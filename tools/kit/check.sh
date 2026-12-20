#!/usr/bin/env bash
# Project health check: unit tests, GLB validation, scripted playtest, optional exports.
#
#   tools/kit/check.sh              # tests + assets + smoke playtest (skips playtest if headless)
#   tools/kit/check.sh --fast       # tests + assets only
#   tools/kit/check.sh --exports    # also export Linux / Windows / Web builds
#
# Run from anywhere; the script cd's to the project root.

set -uo pipefail
cd "$(dirname "$0")/../.."
ROOT="$PWD"
VENV_PY="$HOME/.local/share/game-dev/venv/bin/python"
FAST=0
EXPORTS=0
for arg in "$@"; do
	case "$arg" in
		--fast) FAST=1 ;;
		--exports) EXPORTS=1 ;;
		-h|--help) sed -n '2,9p' "$0"; exit 0 ;;
		*) echo "unknown option: $arg" >&2; exit 2 ;;
	esac
done

FAIL=0
step() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }
mark() { if [ "$1" -eq 0 ]; then echo "  -> OK"; else echo "  -> FAILED"; FAIL=1; fi; }

step "GDScript unit tests (headless)"
godot --headless --path "$ROOT" res://tests/test_runner.tscn 2>&1 | grep -v -E "^(Godot Engine|$)" | tail -60
mark "${PIPESTATUS[0]}"

step "Validate GLB assets"
shopt -s globstar nullglob
glbs=("$ROOT"/assets/models/**/*.glb)
if [ ${#glbs[@]} -eq 0 ]; then
	echo "  (no .glb files yet)"
else
	for f in "${glbs[@]}"; do
		"$VENV_PY" "$ROOT/tools/validate_glb.py" "$f"
		mark $?
	done
fi

if [ "$FAST" -eq 0 ]; then
	step "Scripted playtest (smoke)"
	if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
		python3 "$ROOT/tools/playtest/playtest.py" --scenario tests/playtest_smoke.json --out "$ROOT/dev/playtests/latest"
		mark $?
	else
		echo "  (no display: skipping windowed playtest)"
	fi
else
	echo; echo "(fast mode: playtest skipped)"
fi

if [ "$EXPORTS" -eq 1 ]; then
	step "Export builds"
	bash "$ROOT/tools/export/export_all.sh"
	mark $?
fi

echo
if [ "$FAIL" -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED"; fi
exit "$FAIL"
