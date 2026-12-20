# Roadmap & Milestones

> Tick boxes only with evidence (test/playtest/commit).

## M0 — Toolchain & starter (DONE)
- [x] Godot 4.8 + export templates (Linux/Windows/Web), devkit autoloads (Audio/Game/Dev)
- [x] Scripted playtest harness, unit test runner, `tools/kit/check.sh`
- [x] Blender → glb pipeline + validator, SFX generator, Piper TTS, loudness meter, asset library

## M1 — Game definition (DONE)
- [x] `docs/GDD.md`, `docs/ART_BIBLE.md`, `docs/ARCHITECTURE.md`, ADRs 001–007

## M2 — Core game: OVERPRESSURE (DONE)
- [x] Player controller: accel/friction movement, air strafing, coyote/buffer, dash + i-frames, slide, wave-jump riding
- [x] 3 weapons with alt-fires: Breacher (pellets / core eject), Lance (charge / pierce / scope), Tremor (rockets / airburst / remote detonation)
- [x] Shockwave system: expanding front, radial falloff, ground-reflected Mach stem, occlusion, chain reactions, shader shell + particles + scorch decals
- [x] Parry system (reflect bolts, stagger Stinger, defuse Sapper, negate Bulwark stomp, heal, slow-mo)
- [x] 4 bot archetypes + squad director (slots, firing tokens, juke/dodge, blast-dodge, weakpoints, shield)
- [x] Arena built in Blender (cover, catwalks, gates, barrels, lighting, fog), 10 waves, victory/defeat/pause/title, style ranks D–SSS, announcer + music + ambient loops
- [x] 33 unit tests + 5 playtests green; exports built; exported Linux build playtested

## M3 — Post-release polish (in progress)
- [x] v1.1: GPU compute ember field + GPU particle physics, graphics/controls/audio settings menu, key rebinding, REAVER melee, THUMPER wave launcher, bunny-hop, ground slam
- [ ] Human playtest rounds (difficulty curve, weapon balance, style thresholds)
- [ ] Controller support, sensitivity/FOV sliders
- [ ] Second arena (new `layout.py`), endless mode + local high-score table
- [ ] Additional weapon mod (e.g. grapple/coil melee), more bot variants (sniper, flyer)
- [ ] Art pass: higher-detail bot models, animated part hierarchies, baked lighting/lightmaps, decals variety

## Backlog (unsorted ideas)
- Wall-jumping / air-strafe tutorial prompts, replay recorder, photo mode, speedrun timer split.
