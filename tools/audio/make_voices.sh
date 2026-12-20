#!/usr/bin/env bash
# Generates the announcer voice lines (Piper TTS + radio filter) into assets/audio/voice/announcer/.
# Requires: tools/audio/tts.sh (piper), ffmpeg.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="assets/audio/voice/announcer"
RAW="$(mktemp -d)"
trap 'rm -rf "$RAW"' EXIT
VOICE="${VOICE:-en_US-ryan-high}"

say() { # name text
	local name="$1" text="$2"
	tools/audio/tts.sh "$text" "$RAW/$name.wav" "$VOICE" ${PIPER_ARGS:-} >/dev/null 2>&1
	ffmpeg -y -loglevel error -i "$RAW/$name.wav" -af "highpass=f=260,lowpass=f=3600,acompressor=threshold=-14dB:ratio=5:attack=4:release=60,aecho=0.8:0.55:22:0.22,volume=1.6,aresample=44100" -ac 1 "$OUT/$name.wav"
	echo "voice: $name"
}

say vo_online "Overpressure system online. Good hunting, operator."
say vo_wave_1 "Wave one. Engage."
say vo_wave_2 "Wave two. Stay mobile."
say vo_wave_3 "Wave three. Inbound."
say vo_wave_4 "Wave four. Warning: heavy unit detected."
say vo_wave_5 "Wave five. Keep the pressure up."
say vo_wave_6 "Wave six. Heavy unit inbound."
say vo_wave_7 "Wave seven. They are getting desperate."
say vo_wave_8 "Wave eight. Two heavies detected."
say vo_wave_9 "Wave nine. Almost there, operator."
say vo_wave_10 "Final wave. Everything they have left."
say vo_clear "Wave cleared. Keep moving."
say vo_victory "Arena cleared. Outstanding work, operator."
say vo_defeat "Signal lost."

# --- campaign AI antagonist lines (OVERPRESSURE) : second voice, pitched down + extra echo ---
say_ai() {
	local name="$1" text="$2"
	tools/audio/tts.sh "$text" "$RAW/$name.wav" "en_US-lessac-high" >/dev/null 2>&1
	ffmpeg -y -loglevel error -i "$RAW/$name.wav" -af "asetrate=22050*0.85,aresample=44100,atempo=1.18,highpass=f=170,lowpass=f=4200,acompressor=threshold=-14dB:ratio=5:attack=4:release=60,aecho=0.8:0.6:38:0.28,volume=1.5" -ac 1 "$OUT/$name.wav"
	echo "voice(ai): $name"
}
say_ai vo_ch1_intro "Chapter one. Docklands uplink. You are inside my perimeter now, runner."
say_ai vo_ch1_outro "Uplink severed. Impressive. The foundry floor is already waiting for you."
say_ai vo_ch2_intro "Chapter two. Foundry floor. The heat will cook you before my drones do."
say_ai vo_ch2_outro "Foundry sealed. You are persistent. Let us see how you handle a colder world."
say_ai vo_ch3_intro "Chapter three. Tidal shelf, Kepler four four two b. A whole ocean world, and you are still breathing my air."
say_ai vo_ch3_outro "Reef relay broken. My spire still sees you from orbit. Climb, little runner."
say_ai vo_ch4_intro "Chapter four. Data spire. This is where your little rebellion gets archived."
say_ai vo_ch4_outro "Spire breached. Unacceptable. Then come to Vesta nine. Meltdown is imminent."
say_ai vo_ch5_intro "Chapter five. Cryo vault, Vesta nine. A frozen moon full of things I keep on ice. You will join them."
say_ai vo_ch5_outro "Cryo vault vented. You keep surviving. The reactor core will correct that."
say_ai vo_ch6_intro "Chapter six. Core reactor. Let us end this with a bang, runner."
say_ai vo_ch6_outro "Core purged. Systems failing. You were the better machine."
echo "announcer lines done: $(ls "$OUT"/*.wav | wc -l)"
