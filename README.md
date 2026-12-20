# OVERPRESSURE — Shockwave Combat Protocol

A fast, ULTRAKILL-inspired arena FPS built in **Godot 4.8 (Forward+, GDScript)** with real
shockwave physics, shotgun/railgun/rocket-launcher combat, parries, wave jumps, air dashes,
10 escalating waves and four kinds of smart robots. Every model, texture, sound, voice line and
line of code in this repository is original (procedurally generated or built by scripts here).

![status](https://img.shields.io/badge/tests-33%20unit%20%2B%206%20playtests-brightgreen) — `tools/kit/check.sh --full` is green.

## Run

```bash
godot --path .                      # play (title screen → click / LMB to deploy)
tools/kit/check.sh                  # unit tests + GLB validation + core scripted playtests
tools/kit/check.sh --full --exports # + AI test, showcase, Linux/Windows/Web builds in build/
build/linux/game.x86_64             # exported build
```

## Controls

| Input | Action |
| --- | --- |
| `W A S D` / mouse | move / aim |
| `LMB` | fire (Breacher semi-auto, Lance hold to charge, Tremor launch) |
| `RMB` | alt-fire: **Core Eject** (shotgun) / **scope** (railgun) / **remote-detonate rockets** |
| `Space` | jump — press again within 0.24 s after a shockwave hits you for a **WAVE JUMP** bonus launch |
| `Shift` | **dash** (2 charges, 0.17 s i-frames, keeps momentum) |
| `Ctrl` / `C` | **slide** (speed boost, slide-hop keeps speed) |
| `F` / `V` | **parry** (0.24 s window, heals 12 HP, reflects bolts, staggers/defuses bots, slow-mo) |
| `R` | reload |
| `1` `2` `3` / `Q` / wheel | switch weapon |
| `Esc` | pause (`R` restart, `Q` title) |
| `F3` / `F12` | debug overlay / screenshot (dev builds) |

## Mechanics

**Movement & survivability**
- Quake-style ground acceleration/friction with air strafing, coyote time (0.12 s), jump buffer, variable jump height.
- Dash: 2 recharging charges (1.2 s each, 25% faster at style rank S+), i-frames, FOV kick, momentum carry-out.
- Slide: 13 m/s boost, lower hitbox, slide-jump; dust FX and slide sound.
- Wave-jump riding: any blast that pushes you upward opens a 0.24 s window; jumping inside it adds +3.4 m/s vertical and scores **WAVE RIDER**.
- Health 100, no passive regen; parry heals +12, clears heal +20. Parry cooldown indicator on HUD.

**Weapons**
1. **BREACHER** — pump shotgun: 12 pellets × 9 dmg (head/weakpoints ×1.4–2.2 per bot), 5.2° spread, falloff, 8 shells, 1.55 s reload, procedural pump animation + shell casings.
   *Alt-fire — CORE EJECT*: launches a bouncing explosive core (fuse 1.45 s) that detonates early if **shot in mid-air** (airburst, +15% damage, **CORE AIRBURST**).
2. **LANCE** — railgun: hold LMB to charge (0.7 s → 48..185 damage), release to fire a **piercing hitscan beam** through every target in line; RMB zooms (FOV 92→58); big recoil + self-knockback; perfect visual beam.
3. **TREMOR** — rocket launcher: 40 m/s rockets, 4-round mag, 2.25 s reload, huge blast (radius 8.5 m). Rockets can be shot mid-air (**AIRBURST**) or remote-detonated with RMB. Rocket jumps launch you onto containers and catwalks.

**Explosion / shockwave model (the centrepiece)**
- Blasts are not instant: a **shock front expands at 85 m/s** and affects each target the moment it arrives (`Shockwave` + `Blast`).
- Impulse: radial falloff `(1 - d/R)^1.35 / (1 + 0.05·d)` × power, direction = from blast centre to target.
- **Ground reflection (Mach stem)**: when the blast is near the floor an image source mirrored below the floor adds an upward-biased reflected wave — this is what makes floor rockets and barrels launch entities realistically; air bursts do not reflect.
- **Occlusion**: a ray from blast centre to target; cover cuts impulse/damage to 20% (explosions don't reach through containers).
- Damage falloff `(1 - d/R)^1.1`; same-team self damage ×0.27–0.30 (rocket jumps cost ~24 HP).
- Chain reactions: barrels and Sappers explode each other and bots; barrels also ignite from blast pressure.
- Visuals: expanding turbulent shader shell (white-hot → tinted), ground dust ring, flash light, one-shot sparks/fire/smoke bursts, scorch decal, delayed shockwave "whoosh" + trauma-based camera shake when the front reaches you.

**Parry**
- 0.24 s active window, 0.42 s cooldown, front cone 3.1 m. A successful parry heals 12 HP, triggers hitstop (55 ms) + 0.3 s slow-mo, plays a metallic klang, and:
  - reflects enemy bolts: +160% speed, ×2.6 damage, re-targeted at the nearest visible bot;
  - interrupts Stinger lunges: 36 damage + 2 s stagger;
  - cancels an armed Sapper's fuse, staggers it and deals 30 damage;
  - negates a Bulwark ground-slam (pushes you harmlessly, staggers the Bulwark).

**Enemies (all pathfind on a 48×48 A\* nav grid, see counters, strafe, dodge, share firing tokens)**
- **TROOPER** (70 HP): takes a flank slot around you from the squad director, strafes, fires 3-round parry-able plasma bursts with lead prediction; **juke-dodges sideways** when you keep the crosshair on it (>0.42 s) or after taking damage; **scatters away from incoming rockets/cores** (squad `alert_blast_warning`). Headshots ×2.
- **STINGER** (55 HP): 8.4 m/s melee rusher; orbits, telegraphs a lunge with a screech + crouch + blade glow, then dashes at 23 m/s; parry-able; dodges blasts and jukes aim.
- **SAPPER** (42 HP): kamikaze drone that hovers after you, starts an accelerating beep + blinking beacon inside 2.9 m and detonates a 6.8 m shockwave (which you can ride!). Shooting it, or any blast, sets it off (chain reactions). Parry cancels the fuse. Explosive-vulnerable ×1.25.
- **BULWARK** (420 HP heavy, from wave 4): slow 2.6 m-tall elite; **front tower shield** completely blocks bullets and rail beams (flank it or use explosives ×1.15); glowing **back core** takes ×2.2; fires 5-bolt heavy volleys; telegraphed ground-slam shockwave when you get close; death explosion is a free wave-jump.
- **Squad director**: assigns rotating flank/hold slots around the player, limits simultaneous ranged attackers (2 tokens), spreads bots out, warns everyone about incoming rockets/cores.

**Style / score**
- Events: kills, heavy kill, parry (+180), parry kill, wave rider, airburst, weak point, double/triple/multi kills, barrel kill, wave clear.
- Ranks D → C → B → A → S → SS → SSS (thresholds in `scripts/systems/style.gd`); points decay when idle; rank S+ gives +25% dash recharge. Rolling popup feed, big rank badge, tier progress bar.

**Game flow**
- Title screen (orbiting camera over the live arena + controls), 10 hand-tuned waves (intermission 4.5 s, +20 HP clear heal, spawn-gate warning lights + alarm horn + announcer voice lines), victory / defeat screens with full stats (R redeploy, Q title), pause menu.
- 4 spawn gates, 8 chained explosive barrels, containers/crates/barriers/catwalks for cover and verticality, 52×52 m industrial night arena with volumetric fog, SSAO, glow and ACES tonemapping.


## v1.1 additions (Blackwell / sm_120 update)

**Weapons 4 & 5**
- **REAVER** — plasma cleaver (key 4): 3-hit slash combo (55 / 60 / 95 dmg, 3.0–3.5 m arcs, lunge on each swing, finisher launches bots), the plasma edge **deflects enemy bolts**, `REAVER KILL +50`.
- **THUMPER** — kinetic shock projector (key 5, 3 recharging cells): **LMB** forward concussive blast (44 dmg, push + 2.2 m/s self-recoil); **RMB SELF-LAUNCH**: a shockwave at your feet with **zero self-damage** that launches you ~2 m (and pokes enemies for 22 dmg) — press Space as it hits for the **WAVE RIDER** bonus.

**Movement tech**
- **Bunny-hop**: hold Space — you auto-jump on every landing with no ground friction, and each hop with directional input adds +4% speed (cap 12.5 m/s) on top of air-strafing.
- **Ground slam** (ULTRAKILL-style): press Slide/Slam (Ctrl, C or G) in the air — you plummet at 42 m/s, the slash-hit cancels horizontal drift, and landing detonates a shockwave (radius 5.6–7.1 m, 40–60 dmg, **no self damage**; grows with fall height, "AERIAL SLAM" ≥ 3 m, +60/+90 style). The slam wave also gives a small hop + wave-jump window.

**GPU particles & Blackwell hardware use** (RTX 5060 Ti, sm_120 — `Vulkan 1.4 · Forward+ · 8192 compute embers`)
- **Vulkan compute particle field** (`shaders/swarm_compute.glsl` + `swarm_draw.gdshader`, `scripts/systems/gpu_swarm.gd`): 8192 embers (`64×128` RGBA32F storage textures) integrated each frame by a RenderingDevice compute pipeline (gravity, drag, floor bounce, arena bounds, lifetime, respawn) and drawn in **one** MultiMesh draw call whose vertex shader fetches positions/velocities with `texelFetch` through `Texture2DRD`. Explosions push the field: `Blast.detonate` hands the shock front to the shader and particles inside the expanding front get radial kicks. CPU cost: one dispatch + 64-byte push constant.
- **GPU particle physics**: `GpuFx` runs debris chunks and ember bursts as `GPUParticles3D` on the GPU with a `GPUParticlesCollisionHeightField3D` floor collider (512 cells, `UPDATE_MODE_WHEN_MOVED`) — metal chunks from explosions/slams/blades spin, fall and **bounce on the arena floor** entirely on the GPU. Burst counts scale with particle density.
- Quality presets tuned for this GPU (`ultra` = MSAA 4×, FXAA, SSAO, glow, volumetric fog, all shadows, 125% particles) and `low/medium` use **FSR 2.2** temporal upscaling at 0.67/0.80 render scale.

**Settings menu** (title screen → SETTINGS, or Esc → SETTINGS in game; mouse-driven, saved to `user://settings.cfg`)
- **GRAPHICS**: quality preset, upscaler (OFF / FSR 1.0 / FSR 2.2), render scale, MSAA (off/2/4/8×), FXAA, SSAO, glow, volumetric fog, shadows, particle density, VSync, FPS limit (unlimited/60/120/144/165/240), fullscreen. Applied live.
- **CONTROLS**: every action rebindable to any key or mouse button (click the binding → press a key; Esc cancels), 2 slots for alternate keys, reset to defaults.
- **AUDIO**: master / music / SFX / UI / voice volume sliders.

## Repository layout

```
scenes/main.tscn, scripts/game/game_flow.gd   entry point + wave/style/state orchestration
scripts/player/      player.gd (movement, dash, slide, parry, wave jump), weapons.gd (3 weapons + viewmodels)
scripts/enemies/     bot_base.gd, bot_trooper/stinger/sapper/bulwark.gd, squad.gd, enemy_projectile.gd, nav_grid.gd
scripts/weapons/     core_projectile.gd, rocket.gd
scripts/systems/     blast.gd (math), shockwave.gd (expanding front + FX), style.gd, health.gd
scripts/arena/       arena.gd (environment, colliders, lights, gates), explosive_barrel.gd
scripts/ui/          hud.gd (all UI built in code), crosshair.gd
scripts/fx/fx.gd     pooled impact/spark/smoke/tracer/beam/decal helpers
scripts/data/arena_layout.gd   AUTO-GENERATED layout (obstacles, gates, barrels, lights)
shaders/             shockwave.gdshader, vignette.gdshader
tools/blender/       layout.py (source of truth), build_arena.py, build_weapons.py, build_bots.py, build_props.py
tools/textures/      gen_textures.py (tileable PBR-ish albedo/normal maps + FX sprites + scorch decal)
tools/audio/         synth_audio.py (75+ SFX, combat/ambient loops), make_voices.sh (Piper TTS announcer), tts.sh, measure.py
scripts/systems/gpu_swarm.gd, scripts/fx/gpu_fx.gd, shaders/swarm_compute.glsl, shaders/swarm_draw.gdshader   GPU compute + GPU particle physics
tools/playtest/      playtest.py (windowed scripted runs -> report.json, metrics.json, screenshots)
tests/               test_*.gd unit tests + playtest_*.json scenarios
docs/                GDD, ART_BIBLE, ARCHITECTURE, ASSET_REGISTRY, ROADMAP, DECISIONS, PLAYTEST, TOOLKIT
art/                 Blender sources (.blend) — .gdignore'd
```

See `docs/GDD.md` for the full design, `docs/ARCHITECTURE.md` for internals and `AGENTS.md` for
the working agreement (commands, conventions, verification rules).
