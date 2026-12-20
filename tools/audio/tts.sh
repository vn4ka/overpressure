#!/usr/bin/env bash
# Local neural text-to-speech via piper (offline, free). Voices live in ~/.local/share/piper-voices.
#
#   tools/audio/tts.sh "Welcome to the arena, hero." out.wav [voice]
#   tools/audio/tts.sh -f script.txt out.wav [voice]        # read text from a file
#
# Voices (name -> model): en_US-lessac-high (default), en_US-ryan-high, ru_RU-dmitri-medium,
# ru_RU-irina-medium. Use piper's own flags via PIPER_ARGS (e.g. PIPER_ARGS="--length-scale 1.15 --speaker 3").

set -euo pipefail
PIPER="${PIPER:-$HOME/.local/bin/piper}"
VOICE_DIR="${PIPER_VOICES:-$HOME/.local/share/piper-voices}"

if [ "${1:-}" = "-f" ]; then
	[ $# -ge 3 ] || { echo "usage: $0 -f text.txt out.wav [voice]" >&2; exit 2; }
	TEXT_FILE="$2"; OUT="$3"; VOICE="${4:-en_US-lessac-high}"
else
	[ $# -ge 2 ] || { echo "usage: $0 \"text\" out.wav [voice]   |   $0 -f text.txt out.wav [voice]" >&2; exit 2; }
	TEXT_FILE=""; OUT="$2"; VOICE="${3:-en_US-lessac-high}"
fi

MODEL="$VOICE_DIR/$VOICE.onnx"
if [ ! -f "$MODEL" ]; then
	echo "tts: voice model not found: $MODEL" >&2
	echo "available:" >&2
	ls "$VOICE_DIR"/*.onnx 2>/dev/null | xargs -r -n1 basename | sed 's/\.onnx$//' | sed 's/^/  /' >&2
	exit 1
fi
mkdir -p "$(dirname "$OUT")"
if [ -n "$TEXT_FILE" ]; then
	# shellcheck disable=SC2086
	"$PIPER" -m "$MODEL" -f "$OUT" ${PIPER_ARGS:-} < "$TEXT_FILE"
else
	# shellcheck disable=SC2086
	printf '%s\n' "$1" | "$PIPER" -m "$MODEL" -f "$OUT" ${PIPER_ARGS:-}
fi
echo "tts: wrote $OUT"
