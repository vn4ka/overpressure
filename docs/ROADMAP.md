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
- [x] 4-weapon arsenal with alt-fires (v2.1): VULCAN plasma rifle (Overcharge Burst), HAVOC rapid rocket launcher (airburst), REAVER plasma cleaver (combo + parry strike), THUMPER shock projector (stagger blast + self-launch)
- [x] Shockwave system: expanding front, radial falloff, ground-reflected Mach stem, occlusion, chain reactions, shader shell + particles + scorch decals
- [x] Parry system (reflect bolts, stagger Stinger, defuse Sapper, negate Bulwark stomp, heal, slow-mo)
- [x] 5 bot archetypes + squad director (slots, firing tokens, juke/dodge, blast-dodge, weakpoints, shield)
- [x] World built in Blender (cover, catwalks, gates, barrels, lighting, fog), 10-wave legacy arena replaced by 3-planet campaign (v2.0)
- [x] Unit tests + scripted playtests green; exports built; exported Linux build playtested

## M3 — Post-release polish (DONE)
- [x] v1.1: GPU compute ember field + GPU particle physics, graphics/controls/audio settings menu, key rebinding, REAVER melee, THUMPER wave launcher, bunny-hop, ground slam
- [x] v2.0: 3-planet open-world campaign (6 chapters, interplanetary transit cutscene, procedural planet/space shaders, frigate model)
- [x] v2.0: high-res Halo-style robot models (33k–60k tris) + procedural part animation; futuristic high-res weapon viewmodels; WARDEN flying 5th bot archetype
- [x] v2.0: realistic physics — rigid-body scrap props + physical debris chunks; parry + REAVER blade strike setting; bunny-hop, ground slam
- [x] v2.1: weapon roster rework (VULCAN plasma rifle + Havoc rapid rocket launcher replace Breacher/Lance/Tremor), merged world chunks + layout OBB colliders + light-leak fix (~6× fewer draw calls), dark realistic lighting pass, transit cutscene re-authored, world-bounds safety for slam chains
- [x] v2.2 P0: 18 unique wave voice lines + voice-mapping regression test, ANNOUNCER/OVERPRESSURE "runner" lines, 9 reactive quips; PC-shooter settings (sensitivity, FOV, invert Y, screen shake, FOV kick, slow-mo, difficulty) + gamepad support; settings overlay hides all HUD/results/transit and restores on close; readable text (17–18 px hints, dark plates on transit/subtitles/tips/stats, no zero-padded score); lean title (6 buttons) + HOW TO PLAY guide
- [x] v2.2 P1: 4 district archetypes (stack / street / arena / vertical), open-world relay pylons (3 per district, EMP + heal + score + HUD counter); chapter weather (rain / embers+ash / spores / motes / snow / ash), sky shader with stars/moon/clouds, hologram billboards; hazards (Foundry vents, Spire laser rows, Cryo black ice); elite variants from ch4 + reworked ch4–6 waves; OVERPRESSURE CORE 3-phase boss + HUD bar + finale blackout; contextual tutorial tips + Training Range; story quips + ending unlock NG+
- [x] v2.2 P2: balance pass (VULCAN 13 dmg / 65 m, Overcharge 8 rds × 20 dmg 1.1 s cd, THUMPER LMB stagger/shield-break, REAVER parry blade 48 dmg, THUMPER launch 12 dmg 1.5 s cd); saved per-chapter bests + endless bests in `bests.json`; Endless mode + NG+; 4 new music loops (planet themes + boss) loudness-verified at −16 LUFS; transit planet seam fixed with analytic noise + banded ring shader + ship framing; cleanup of removed-weapon textures/previews/legacy voices; docs synced
- [x] v3.0 M1: kinetic HUD — `HudFeed` event bus (pool 8 / max 6 / 1.2 s merge / full-subtle-off motion), segmented rank panel, HP ghost + low-HP edge, boss ghost/phase/shield bars, relay fly-out icons, directional nav strip, weapon slide/ammo pop/overcharge stripe, cinematic subtitle/tip plates, `hud_motion` + `hud_scale` settings, unit tests + `hud` playtest
- [x] v3.0 M2: Pressure/Vent (0–100, X), Wave Parry (reflect enemy Shockwaves → friendly counterblast), Wave Dash (free refunded dash in wave window), Mag-Line tether (T), Disarm part HP (Trooper weapon / Bulwark shield / Warden cannon), Relay Overload zones, 12 new SFX + recursive audio audit; unit tests + `mechanics` playtest
- [x] v3.0 M3: `WorldGen` per-planet procedural open worlds (ARC-9 port grid + canals + overpasses, Kepler atolls + MST bridges + terraces, Vesta plates + auto-bridged rifts + roofed street), `build_world_kit.py` kit GLBs, MultiMesh assembly + generated colliders/NavGrid, nature events (tide / squall / whiteout), data cores, seeded runs/NG+/Endless sector shift/Training seed, seed UI; 5 unit tests + `worldgen` playtest
- [x] v3.0 M4: draw-call budget (merged bot rigs, single-bucket kit MultiMesh, actors-only tide), docs synced, `check.sh --full --exports` green, exported Linux build playtested
- [ ] Deferred: Stinger disarm (cut-order after mandatory scope), human playtest rounds (difficulty curve, style thresholds, gamepad feel)
- [ ] Backlog: baked lighting/lightmaps, city traffic, accessibility (colour-blind palettes, subtitle scaling), daily challenge seeds, replay recorder, photo mode

## v3.0 milestone — "ПОТОК" / FLOW (DONE 2026-12-21)
- [x] M1 kinetic HUD (`HudFeed`, rank/HP/boss/nav/weapon panels, HUD settings) — ADR-031
- [x] M2 mechanics: Pressure/Vent (ADR-032), Wave Parry / Wave Dash / Mag-Line (ADR-033), Disarm (ADR-034), Relay Overload (ADR-035), 12 SFX + tests (ADR-040)
- [x] M3 procedural worlds: `WorldGen` + kit MultiMesh + seeds (ADR-036), nature events (ADR-037), data cores (ADR-038), seed/NG+/Endless sector shift (ADR-041)
- [x] M4 perf + docs + gates (ADR-039, ADR-042)

## Backlog (unsorted ideas)
- Stinger disarm variant, accessibility (colour-blind palettes, subtitle scaling), daily challenge seeds, replay recorder, photo mode, speedrun timer splits.
