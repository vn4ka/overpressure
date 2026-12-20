#!/usr/bin/env bash
# Export release builds for Linux, Windows and Web into build/.
# Requires Godot export templates in ~/.local/share/godot/export_templates/<version>/.
#
#   tools/export/export_all.sh            # all three platforms
#   tools/export/export_all.sh Linux Web  # only the named presets

set -euo pipefail
cd "$(dirname "$0")/../.."

# Keep Godot from scanning exported builds as project resources.
mkdir -p build
touch build/.gdignore

PRESETS=("$@")
if [ ${#PRESETS[@]} -eq 0 ]; then
	PRESETS=("Linux" "Windows Desktop" "Web")
fi

# Refresh the import cache so new assets are picked up before exporting.
godot --headless --path . --import --quit >/dev/null 2>&1 || true

for preset in "${PRESETS[@]}"; do
	case "$preset" in
		"Linux") out="build/linux/game.x86_64" ;;
		"Windows Desktop") out="build/windows/game.exe" ;;
		"Web") out="build/web/index.html" ;;
		*) echo "unknown preset: $preset (use: Linux | 'Windows Desktop' | Web)" >&2; exit 2 ;;
	esac
	mkdir -p "$(dirname "$out")"
	echo "== exporting '$preset' -> $out"
	godot --headless --path . --export-release "$preset" "$out" 2>&1 | grep -v -E "^$" | tail -15 || true
	if [ ! -e "$out" ]; then
		echo "export failed: $out was not created" >&2
		exit 1
	fi
done

echo
echo "== build artifacts"
du -sh build/* 2>/dev/null || true
ls -la build/linux build/windows build/web 2>/dev/null | head -30
