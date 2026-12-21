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

say vo_clear "Wave cleared. Keep moving, runner."
say vo_defeat "Signal lost."

# --- OVERPRESSURE (the rogue AI antagonist) : second voice, pitched down + radio echo ---
say_ai() {
	local name="$1" text="$2"
	tools/audio/tts.sh "$text" "$RAW/$name.wav" "en_US-lessac-high" >/dev/null 2>&1
	ffmpeg -y -loglevel error -i "$RAW/$name.wav" -af "asetrate=22050*0.85,aresample=44100,atempo=1.18,highpass=f=170,lowpass=f=4200,acompressor=threshold=-14dB:ratio=5:attack=4:release=60,aecho=0.8:0.6:38:0.28,volume=1.5" -ac 1 "$OUT/$name.wav"
	echo "voice(ai): $name"
}

# Chapter intro / outro lines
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

# Wave callouts — one per flat wave (18 waves: 6 chapters x 3), addressed to the runner
say_ai vo_wave_01 "Wave one. Docklands security is moving on your position, runner."
say_ai vo_wave_02 "Wave two. Still breathing? My troopers are just warming up."
say_ai vo_wave_03 "Wave three. Docklands falls. Heavy units inbound."
say_ai vo_wave_04 "Wave one. Foundry heat rising. Watch the vents, runner."
say_ai vo_wave_05 "Wave two. Fancy footwork. My stingers are faster."
say_ai vo_wave_06 "Wave three. Foundry sealed. Let us see you dance in the fire."
say_ai vo_wave_07 "Wave one. Welcome to Kepler, runner. The reef is listening."
say_ai vo_wave_08 "Wave two. Wardens online. They do not get tired."
say_ai vo_wave_09 "Wave three. Glass breaks, runner. So do you."
say_ai vo_wave_10 "Wave one. Data spire defense grid is live. Try not to get archived."
say_ai vo_wave_11 "Wave two. Elite units deployed. I am impressed you got this far."
say_ai vo_wave_12 "Wave three. The spire is mine. Every bolt says so."
say_ai vo_wave_13 "Wave one. Cryo vault. Mind your footing on the ice, runner."
say_ai vo_wave_14 "Wave two. Freeze. Or do not. It is all the same to me."
say_ai vo_wave_15 "Wave three. Whiteout protocol engaged. I can still see your heat signature."
say_ai vo_wave_16 "Wave one. Reactor core. My elite guard is waiting."
say_ai vo_wave_17 "Wave two. Core temperature critical. You are running out of world."
say_ai vo_wave_18 "Final wave. The core is awake, runner. Come and pull my plug."

# Trigger quips (parry, wave rider, low hp, bulwark kill, relay, slam, boss)
say_ai vo_q_parry "Cute deflection. I have more bolts."
say_ai vo_q_waverider "Riding my shockwaves? Insolent."
say_ai vo_q_lowhp "Your integrity is failing, runner. Just lie down."
say_ai vo_q_bulwark "You broke a Bulwark? I will bill you for that."
say_ai vo_q_relay "That relay was expensive. I am adding it to your invoice."
say_ai vo_q_slam "Gravity is not your friend, runner."
say_ai vo_q_boss_intro "This core is my body, runner. Let us see if you can hurt me."
say_ai vo_q_boss_phase "Core integrity dropping. Engaging meltdown protocols."
say_ai vo_q_boss_dead "No. No, this is not how it ends. I am... the better machine..."
echo "voices done: $(ls "$OUT"/*.wav | wc -l)"
