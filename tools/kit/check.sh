#!/usr/bin/env bash
# Project health check: unit tests, GLB validation, scripted playtests, optional exports.
#
#   tools/kit/check.sh              # unit tests + GLB validation + core playtests (combat, arsenal, waves, features, title_ui, campaign, systems, hud, mechanics, worldgen)
#   tools/kit/check.sh --full       # + AI pressure test + showcase screenshots (slower)
#   tools/kit/check.sh --fast       # unit tests + GLB validation only
#   tools/kit/check.sh --exports    # also export Linux / Windows / Web builds
#
# Outputs land in dev/playtests/<scenario>/ (screenshots, report.json, metrics.json, run.log).

set -uo pipefail
cd "$(dirname "$0")/../.."
ROOT="$PWD"
VENV_PY="$HOME/.local/share/game-dev/venv/bin/python"
FAST=0
EXPORTS=0
FULL=0
for arg in "$@"; do
	case "$arg" in
		--fast) FAST=1 ;;
		--exports) EXPORTS=1 ;;
		--full) FULL=1 ;;
		-h|--help) sed -n '2,11p' "$0"; exit 0 ;;
		*) echo "unknown option: $arg" >&2; exit 2 ;;
	esac
done

FAIL=0
step() { printf '\n\033[1m== %s ==\033[0m\n' "$1"; }
mark() { if [ "$1" -eq 0 ]; then echo "  -> OK"; else echo "  -> FAILED"; FAIL=1; fi; }

step "GDScript unit tests (headless)"
godot --headless --path "$ROOT" res://tests/test_runner.tscn 2>&1 | grep -E "passed|FAIL|SCRIPT ERROR" | tail -5
mark "${PIPESTATUS[0]}"

step "Validate GLB assets"
shopt -s globstar nullglob
glbs=("$ROOT"/assets/models/**/*.glb)
if [ ${#glbs[@]} -eq 0 ]; then
	echo "  (no .glb files yet)"
else
	for f in "${glbs[@]}"; do
		"$VENV_PY" "$ROOT/tools/validate_glb.py" "$f" >/tmp/opencode/glb_validate.$$ 2>&1
		rc=$?
		if [ $rc -ne 0 ]; then cat /tmp/opencode/glb_validate.$$; fi
		echo "  $(basename "$f"): $([ $rc -eq 0 ] && echo OK || echo FAILED)"
		mark $rc
	done
	rm -f /tmp/opencode/glb_validate.$$
fi

if [ "$FAST" -eq 0 ]; then
	SCENARIOS=(combat arsenal waves features title_ui campaign systems hud mechanics worldgen)
	if [ "$FULL" -eq 1 ]; then
		SCENARIOS+=(ai showcase)
	fi
	for sc in "${SCENARIOS[@]}"; do
		step "Scripted playtest: $sc"
		if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
			python3 "$ROOT/tools/playtest/playtest.py" --scenario "tests/playtest_${sc}.json" --out "$ROOT/dev/playtests/${sc}" 2>&1 | grep -E "exit code|report|metrics|check |RESULT|script errors"
			mark "${PIPESTATUS[0]}"
		else
			echo "  (no display: skipping windowed playtest)"
		fi
	done
else
	echo; echo "(fast mode: playtests skipped)"
fi

if [ "$EXPORTS" -eq 1 ]; then
	step "Export builds"
	bash "$ROOT/tools/export/export_all.sh" >/tmp/opencode/export_check.$$ 2>&1
	rc=$?
	if [ $rc -ne 0 ]; then tail -15 /tmp/opencode/export_check.$$; fi
	rm -f /tmp/opencode/export_check.$$
	du -sh "$ROOT"/build/* 2>/dev/null || true
	mark $rc
fi

echo
if [ "$FAIL" -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "SOME CHECKS FAILED"; fi
exit "$FAIL"
