# WARNING: TS IS VIBECODED
# OVERPRESSURE — Shockwave Combat Protocol / Three Worlds

A fast, ULTRAKILL-inspired **open-world sci-fi FPS campaign** built in **Godot 4.8 (Forward+,
GDScript)** with realistic shockwave physics, a 6-chapter / 3-planet story with interplanetary
frigate transit cutscenes, four weapons (plasma rifle, rapid rocket launcher, plasma cleaver,
kinetic wave launcher), five robot archetypes + gold elite variants + the three-phase
**OVERPRESSURE CORE** boss, parry, Wave Parry, bunny-hop, ground slam, air dashes, **Pressure/Vent**,
**Wave Dash**, **Mag-Line** tether, **Disarm** (Trooper weapon / Bulwark shield / Warden cannon),
**Relay Overload** zones, seeded **procedural open worlds** with per-planet nature events
(tide / squall / whiteout) and data cores, a **kinetic HUD** (event feed, animated rank/HP/boss/nav
panels, motion/scale settings), weather/hazards, relay objectives, Training Range, Endless mode
with sector shifts, New Game+ (new seed), difficulty levels, saved bests and GPU compute particle
fields. Every model, texture, sound, voice line and line of code in this repository is original
(procedurally generated / built by the scripts in `tools/`).

`tools/kit/check.sh --full --exports` is green: **67 unit tests, 17 GLB assets, 12 scripted
playtests, Linux/Windows/Web exports**.

## Run

```bash
godot --path .                      # play (title screen → DEPLOY / CONTINUE → interplanetary transit)
tools/kit/check.sh                  # unit tests + GLB validation + core playtests
tools/kit/check.sh --full --exports # + AI test, showcase, Linux/Windows/Web builds in build/
build/linux/game.x86_64             # exported Linux build
```

## Story campaign — 6 chapters across 3 planets

The rogue AI **OVERPRESSURE** runs the ARC-9 arcology network. You are the runner sent to pull
its plug — from the rainy docklands of Earth-orbit **ARC-9**, across the outer-rim ocean world
**KEPLER-442b**, to the frozen forge moon **VESTA-9**.

| Ch | Planet | Zone (layout archetype) | Weather / hazard / procedural world + nature |
| --- | --- | --- | --- |
| 1 | ARC-9 | DOCKLANDS // NIGHT RAIN (*stack*) | rain · **Drowned Megablock** port grid, canals, overpasses · **squall** (wind + lightning) |
| 2 | ARC-9 | FOUNDRY // MOLTEN (*street*) | embers + ash · flame vents · new seed, **squall** |
| 3 | KEPLER-442b | TIDAL SHELF // GLASS REEF (*arena*) | spores · **Tidal Atolls** islands, MST bridges, terraces · **tide** (flooding surge) |
| 4 | KEPLER-442b | DATA SPIRE // VIOLET GRID (*vertical*) | violet motes · laser rows · elites debut, **tide** |
| 5 | VESTA-9 | CRYO VAULT // WHITEOUT (*street*) | snow · black ice (grip 0.42) · **Glacial Rifts** plates + roofed hall · **whiteout** |
| 6 | VESTA-9 | CORE // MELTDOWN (*arena*) | ash + embers · elite waves · OVERPRESSURE CORE boss in a clear 9.8 m reactor ring, **whiteout** |

- **Zone archetypes** (built into every generated zone two-pack): *stack* (container-yard cover
  cluster), *street* (8 m corridor walled by containers with staggered barriers and flank
  platforms), *arena* (open circular space, cardinal containers, corner catwalks), *vertical*
  (catwalk chain 2.9 → 5.6 → 8.2 m).
- **Open-world objectives**: 3 orange **relay pylons** per district — shoot or blast one down
  for an EMP burst (staggers bots within 14 m), +25 HP heal and RELAY DOWN style; counter in HUD.
  The wreck drops an **Overload** pickup (4 m ring, `E` within 1.5 s — auto if killed by a Wave-Parry
  counterblast) that opens a 7 m / 10 s zone slowing bots ×0.65 and boosting damage taken ×1.25.
- **Data cores**: 2 glowing POIs per district (arc9 overpass decks, atoll islands, rift edges) —
  touch or shoot for DATA CORE +180 style and +15 Pressure.
- **Overpressure Core boss** (ch6 wave 3): 1500 HP, 3 phases — regenerating shield (absorbs 75%,
  shatters under burst damage → stagger), aimed bolt fans + summons, rotating triple laser sweep
  (jump it), and a meltdown shockwave ring you can wave-jump. Killing it blacks out the reactor.
- **Pick your mode from the title**: DEPLOY / CONTINUE (campaign), **ENDLESS** (random planet +
  seed, survival waves; every 5 cleared waves a short transit shifts to a different planet + new
  seed keeping score/rank), **TRAINING** (fixed seed 1337 dummy range), **HOW TO PLAY** (guide
  tab), SETTINGS, QUIT, plus NEW CAMPAIGN / NEW GAME+ (seed + 1) when unlocked. Run seed is shown
  on the title hint, pause menu and results screen.

- **Interplanetary transit**: every drop into a new chapter plays a 3D cutscene — your frigate
  cruises nose-first through procedural deep space (nebula / star layers / warp streaks / sun)
  toward the destination planet (procedural oceans, continents, polar ice, clouds, night lights,
  atmosphere rim, ring for Kepler-442b). Between chapters on the same planet a shorter
  **SUB-ORBITAL DROPSHIP** transit plays. SPACE / LMB / ENTER skips after 0.8 s.
- Each chapter: 3 waves of escalating enemies (18 flat waves), intro/outro + unique wave
  announcer lines + reactive combat quips voiced by OVERPRESSURE (Piper TTS, "runner"), contextual
  tutorial tips, `CHAPTER CLEARED` results screen with saved best score/rank/time, save/continue
  (`CONTINUE · CH.xx`), and the final ending after chapter 6 (unlocks New Game+).
- **Procedural open worlds (v3.0)**: every run gets a **seed** (title preview, saved with the run,
  shown on title / pause / results). Each district is generated by `scripts/world/world_gen.gd`
  from the planet grammar + run seed + chapter, validated (2 zones ≥26 m, 8 gates/zone, 3 relays,
  2 data cores, boss ring clear, 2 m flood-fill connectivity from spawn to every objective) and
  rendered from per-planet kit modules (`assets/models/worlds/kit_<planet>.glb`, 29–30 modules
  built by `tools/blender/build_world_kit.py`) via one MultiMesh per module:
  - **ARC-9 · Drowned Megablock** — full concrete port floor, 4–6 city blocks per quadrant mixing
    4 facade palettes, edge canals crossed by bridge slabs, 2 overpass decks with ramps and a data
    core each, orbital-elevator landmark, skyline towers; **squall** events (wind + telegraphed
    lightning strikes that open a wave window).
  - **KEPLER-442b · Tidal Atolls** — central hub island, two 17 m zone islands, ring of small
    islands linked by a minimum spanning tree of bridges (+ loops), 2–3 submerged terraces at
    −3.5 m with ramps, crystal cluster landmark + two giant sky rings; **tide** event (sea rises
    −4.4 → −0.35 m with a Wave-Parry-able surge wave and flood damage on submerged terraces).
  - **VESTA-9 · Glacial Rifts** — 12×12 ice plates cut by two meander rifts + a branch, auto-bridged
    until connected, raised catwalk decks, a roofed street hall with warm interior grip, reactor
    tower landmark; **whiteout** event (fog ×2.5 + wind).
  The generated world replaces the static `world_<planet>.glb` fallback (used only on the title
  screen). Collision comes from layout data: cylinders for islands/terraces/setpieces, boxes for
  plates/bridges/ramps/roofs/obstacles/platforms, 48 m perimeter walls + ceiling; `NavGrid` marks
  non-walkable cells solid outside islands/plates. A procedural city sky shader (gradient,
  twinkling stars, moon disc + halo, drifting clouds), per-chapter weather particles,
  OVERPRESSURE hologram billboards, orbiting street drones, barrels and rigid-body scrap props
  dress every district.

## Controls (keyboard + mouse, gamepad; all rebindable in SETTINGS → CONTROLS)

| Input | Action |
| --- | --- |
| `W A S D` / mouse | move / aim (mouse sensitivity 0.2–3.0×, FOV 80–120°, invert Y in CONTROLS/GRAPHICS) |
| `LMB` | fire (VULCAN hold for auto fire · HAVOC hold for rapid rockets · REAVER combo · THUMPER stagger blast) |
| `RMB` | alt-fire: **Overcharge Burst** (VULCAN) / **remote detonate rockets** (HAVOC) / **self-launch** (THUMPER) |
| `Space` | jump — **hold** to auto-hop (bunny-hop); press in a shockwave window for a **WAVE JUMP** |
| `Shift` | **dash** (2 charges, i-frames, momentum carry) |
| `Ctrl` / `C` / `G` | **slide** on ground · **ground slam** in the air |
| `F` / `V` | **parry** (reflects bolts, staggers/defuses bots, heals 12; **Wave Parry** — face an incoming enemy shockwave to deflect it into a friendly counterblast, +250; with REAVER equipped it also lashes out with a 48 dmg parry slash — toggle `MELEE STRIKE ON PARRY` in CONTROLS) |
| `X` | **VENT** overpressure at 100 (friendly shockwave 70 dmg, 0.25 s i-frames, OVERPRESSURE +300) |
| `T` | **Mag-Line tether**: yank light bots toward you, or reel yourself to heavy bots / geometry |
| `R` | reload (restart on results/pause) |
| `1`–`4` / `Q` / wheel | switch weapon |
| `Esc` | pause (SETTINGS, restart, quit to title) |
| `F3` / `F12` | dev overlay / screenshot |

**Gamepad (Xbox layout, always active)**: RT fire · LT alt-fire · A jump/bhop · B slide/slam ·
X reload · Y parry · RB dash · LB / D-pad weapons · D-pad down vent · L3 tether · START pause ·
BACK restart · right stick aim. Extra keyboard actions (`vent_pressure`, `tether`) are rebindable
in SETTINGS → CONTROLS.

## Mechanics

**Movement**
- Quake-style acceleration / friction, air strafing, coyote time (0.12 s), jump buffer.
- **Bunny-hop**: holding Space auto-jumps on every landing without ground friction; each hop
  with directional input adds +4% speed (cap 12.5 m/s).
- **Dash** (2 recharging charges, i-frames), **slide** (13 m/s boost, lower hitbox, slide-jump).
- **Ground slam**: in the air press slam — fall at 42 m/s, landing detonates a shockwave
  (radius 5.6–7.1 m, 40–60 dmg, no self damage, grows with fall height; `AERIAL SLAM` from ≥ 3 m)
  and gives a small hop + wave-jump window. Slam / wave-jump chains are contained by invisible
  48 m perimeter walls, a ceiling collider and a hard position clamp (you cannot leave the map).
- **Wave-jump riding**: any blast that pushes you upward opens a 0.24 s window; jumping inside
  it adds +3.4 m/s vertical and scores **WAVE RIDER**.

**Weapons (4 — high-res futuristic viewmodels, 8k–19k tris each)**
1. **VULCAN** — plasma assault rifle (45-round energy cell): hold LMB for ~12.8 rounds/s hitscan
   pulse fire (13 dmg, 65 m, tight spread, reload 1.35 s). **RMB OVERCHARGE BURST**: spends 8
   rounds to fire 5 piercing high-energy shots (20 dmg each, 1.1 s cooldown) — instant burst and
   line pierce at lower ammo efficiency than base fire (12.5 vs 13 dmg/round).
2. **HAVOC** — rapid rocket launcher (6-round mag, 1.35 s reload): hold LMB to stream 62 m/s
   rockets (118 dmg, 8.8 m blast, rocket jumps). **RMB REMOTE DETONATE** blows rockets up mid-air
   for an **AIRBURST** (+10% damage, style).
3. **REAVER** — plasma cleaver: 3-hit combo (55 / 60 / 95 dmg, 3.0–3.5 m arcs, finisher launches
   bots), plasma edge deflects enemy bolts, **parry + blade strike** combo (48 dmg, setting above).
4. **THUMPER** — kinetic shock projector (3 recharging cells): LMB forward concussive blast
   (38 dmg, power 22, r 6.0, push + self-recoil) that **staggers every bot caught in it** (1.2 s
   heavies / 0.85 s others, cancels windups — breaks Bulwark guard/volleys/stomps and interrupts
   Sappers); **RMB SELF-LAUNCH** — a shockwave at your feet with **zero self-damage** that
   launches you (12 dmg to enemies, 5.4 m, 1.5 s cooldown) — press Space as it hits for WAVE RIDER.

**Explosion / shockwave model**
- Blasts are expanding fronts (`Shockwave`, 85 m/s), not instant: radial impulse falloff,
  ground-image reflection (Mach stem), LOS occlusion (cover cuts to 20%), damage falloff, chain
  reactions (barrels, Sappers), turbulent shell shader, dust ring, flash, smoke, scorch decals,
  delayed whoosh + camera shake.
- **Physics**: rigid-body scrap crates (`PhysicsProp`, Godot Physics 3D) rest in the plaza,
  zones and streets and get thrown by shockwaves; every detonation also spawns spinning
  rigid-body debris chunks (capped, 5–8 s lifetime) that bounce and are re-thrown by later
  blasts; GPU debris (GPUParticles3D + height-field collider) adds sparks and shards.

**Enemies — 5 archetypes, elite variants + OVERPRESSURE CORE boss**
- **TROOPER** (70 HP): flank slots, strafing, 3-bolt bursts with lead, juke-dodges aimed fire.
  High-res Halo-style marine android (33.6k tris).
- **STINGER** (55 HP): 8.4 m/s quadruped scythe predator; windup → 23 m/s lunge; parry-able (49.5k tris).
- **SAPPER** (42 HP): hovering kamikaze orb drone; fuse beep → 6.8 m shockwave (ridable);
  parry defuses; explosive-vulnerable (14.8k tris).
- **BULWARK** (420 HP heavy): 2.6 m brute with curved tower shield (blocks frontal fire), glowing
  back core (×2.2), 5-bolt volleys, telegraphed stomp (60k tris).
- **WARDEN** (62 HP, chapters 3–6): flying sentinel drone hovering ~2.9 m, orbiting and firing
  fast 3-bolt salvos; eye core ×1.6 (11k tris).
- **ELITE variants** (`*_elite`, from chapter 4): gold-trimmed, larger, ×1.62 HP, ×1.25
  projectile damage, 5-round Trooper/Warden bursts, faster Stinger recovery, +50% score.
- **OVERPRESSURE CORE** (final boss, ch6 wave 3): 1500 HP reactor core hovering above the
  reactor. Phase 1: 300-point regenerating shield (absorbs 75%, shatters → 2.2 s stagger) + aimed
  fans + adds. Phase 2: rotating triple laser sweep on the floor (telegraph → jump it) + elite
  adds. Phase 3: meltdown shockwave rings (wave-jump them) + rapid volleys + bulwark elites.
  Boss HUD bar tracks HP / phase / shield %.
- **SquadDirector**: flank/hold slots, 2 ranged firing tokens, separation, blast warnings.
- **Chapter behaviours**: hazard timers (vents, laser rows, icy grip), weather and enemy mixes
  keep every chapter's fights different beyond raw HP scaling.
- **Contextual tips** teach parry, wave-jump, dodge, Bulwark/T.H.U.M.P.E.R. stagger, hazards and
  relays the first time each appears (one-shot HUD strip).


**v3.0 kinetic combat & HUD**
- **Kinetic HUD**: event feed cards (right column, keyed events merge ×N within 1.2 s, 6 visible,
  slide/overshoot + re-flow), giant rank panel (12-segment bar + threshold ticks, rank-up flash /
  streaks, rank-down shake, decay blink), ghost HP bar with segments + low-HP edge, boss bar with
  phase ticks + 5-segment shield burst, relay fly-out icons, top-centre nav ticks toward relays /
  zones / data cores, weapon slide panel + ammo pop + Overcharge running stripe, film-style
  subtitle / tip plates, nature indicator. Settings **HUD MOTION** (full / subtle / off) and
  **HUD SCALE** (0.8–1.3).
- **Pressure 0–100**: builds from wave-jumps (+12), wave-dashes (+8), parries (+15), wave-parries
  (+25), airbursts (+10), slams (+12/15), disarms (+15), overloads (+20), data cores (+15) and
  damage taken (+8); decays 4/s after 5 s idle. At 100 press **X** to VENT.
- **Wave Parry**: parry an incoming enemy shockwave (boss meltdown ring, tide surge, sapper/blasts)
  to negate it and erupt a friendly counterblast (power ×1.4, radius ×1.25, damage ×0.6, full
  self-launch for wave-jumps); +250 style, +25 pressure, slow-mo/hitstop.
- **Wave Dash**: press Shift inside a wave window (0.24 s after an upward blast) for a free dash
  that refunds a charge, sets a 0.9 s cooldown and boosts dash speed to 34 m/s (+90, +8 pressure).
- **Mag-Line** (`T`): 30 m ray — light bots are yanked in (18 m/s + stagger), heavy bots/boss/world
  pull you at 26 m/s with gravity off (release within 3 m, jump, after 3 s, or auto-detach when snagged; keep momentum).
- **Disarm**: Trooper **weapon** (45 HP → 8 dmg sidearm only), Bulwark **shield** (120 HP → frontal
  block breaks, speed ×0.75, staggered), Warden **cannon** (40 HP → kamikaze dive explosion 14 dmg);
  +150 style, +15 pressure. (Stinger disarm deferred.)
- **Style additions**: wave_parry 250, pressure_vent 300, wave_dash 90, disarm 150,
  relay_overload 200, line_rider 120, data_core 180.

**Style / score**: kills, elite kill, heavy kill, boss kill, parry, parry kill, reaver kill,
thump/slam kill, wave rider, airburst, relay, relay overload, weak point, multi-kills, barrel kill,
wave clear, wave parry, pressure vent, wave dash, disarm, line rider, data core. Ranks D → SSS;
rank S+ boosts dash recharge. Per-chapter best score/rank/time and Endless best wave/score are
saved to `user://saves/bests.json`; NG+ stores its next seed there.

## Settings (title → SETTINGS / HOW TO PLAY, or Esc → SETTINGS; saved to `user://settings.cfg`)

- **GRAPHICS**: HUD MOTION (full / subtle / off), HUD SCALE (0.8–1.3), FOV (80–120°), screen shake, FOV kick, slow-motion & hitstop toggles, quality
  preset (low/medium/high/ultra), upscaler (bilinear / FSR 1.0 / FSR 2.2), render scale, MSAA,
  FXAA, SSAO, glow, volumetric fog, shadows, particle density, VSync, FPS limit, fullscreen +
  live GPU/compute info line.
- **CONTROLS**: difficulty (easy / normal / hard), mouse sensitivity 0.2–3.0×, invert Y,
  `MELEE STRIKE ON PARRY (REAVER BLADE)` toggle, gamepad layout hint, every action rebindable
  (keyboard or mouse, 2 slots each, click → press key, Esc cancels), reset to defaults.
- **AUDIO**: master / music / SFX / UI / voice volume.
- **HOW TO PLAY**: controls, weapons, enemies/boss, districts/objectives and scoring guide.
- Opening SETTINGS hides the title / HUD / pause / results / transit screens behind the overlay
  and restores them exactly on close. All text sits on dark plates with 16–17 px+ hint sizes.

## Music & voice
- Planet combat loops (`combat_arc9.ogg`, `combat_kepler.ogg`, `combat_vesta.ogg`) + `boss_loop.ogg`
  + `combat_loop.ogg` / `amb_loop.ogg`, all loudness-normalized to −16 LUFS / true peak ≤ −1 dBTP
  (`python3 tools/audio/measure.py assets/audio/music/*.ogg --target -16`).
- 41 announcer/OVERPRESSURE voice lines: 12 chapter intro/outro, 18 unique wave lines
  (`vo_wave_01..18`), 9 reactive quips (`vo_q_*`), clear/defeat.

## Blackwell GPU path (RTX 5060 Ti, sm_120, Vulkan 1.4)

- **Vulkan compute particle field** (`shaders/swarm_compute.glsl` + `swarm_draw.gdshader`,
  `scripts/systems/gpu_swarm.gd`): 8192 embers (64×128 RGBA32F storage textures) integrated
  every frame by a RenderingDevice compute pipeline and drawn in one MultiMesh call
  (`texelFetch` via `Texture2DRD`); `Blast.detonate` pushes shock fronts into the shader.
- **GPU particle physics** (`scripts/fx/gpu_fx.gd`): GPUParticles3D bursts + debris with a
  `GPUParticlesCollisionHeightField3D` floor collider (512 cells).
- **Performance (v3.0)**: procedural worlds draw from one MultiMesh per kit module (33 draws
  for a full Kepler atoll world); bot GLBs are merged per animated pivot at build time
  (114 → 12 meshes for Trooper/Bulwark) so 5+ bots in open atoll panoramas stay within budget;
  tide surges are `actors_only` (no map-wide barrel chain); relay/hologram/drone/terrain meshes
  skip shadow casting. Measured in `worldgen` playtest (1280×720, RTX 5060 Ti): **188 FPS avg,
  p95 5.0 ms, 368 draw calls avg / 849 max (≤900)**, in-combat samples 378–673; legacy scenarios
  150–330 FPS. World generation 32–145 ms including validation (budget 800 ms).
- Presets tuned for the card: `ultra` = MSAA 4×, FXAA, SSAO, glow, volumetric fog, all shadows,
  125% particles; `low`/`medium` use FSR 2.2 at 0.67/0.80 render scale.

## Repository layout

```
scenes/main.tscn, scripts/game/game_flow.gd   state machine: title / transit / chapters / results + endless / training / NG+
scripts/game/transit.gd                       interplanetary frigate transit cutscene
scripts/data/campaign.gd                      3 planets + 6 chapters (waves, dialogue, themes)
scripts/data/layout_data.gd                   AUTO-GENERATED static fallback layouts for 3 worlds
scripts/data/arena_layout.gd                  dispatcher (use_world static fallback / use_layout generated)
scripts/world/        world_gen.gd (procedural per-planet layout grammar + validation + seeds)
scripts/player/       player.gd (movement, bhop, slam, parry, wave parry/dash, pressure/vent, tether, bounds/rescue), weapons.gd
scripts/enemies/      bot_base, trooper, stinger, sapper, bulwark, warden, bot_overpressure (boss), bot_factory, squad, nav_grid
scripts/weapons/      rocket.gd (shootable rocket: airburst / remote detonation)
scripts/systems/      blast.gd, shockwave.gd, style.gd, health.gd, relay.gd, relay_overload.gd, data_core.gd, gpu_swarm.gd
scripts/arena/        arena.gd (kit MultiMesh assembly, colliders, lights, sky/weather/hazards/nature), hologram.gd, physics_prop.gd, explosive_barrel.gd
scripts/fx/           fx.gd (CPU burst helpers), gpu_fx.gd (GPU debris/embers)
scripts/ui/           hud.gd (kinetic HUD, boss bar, tips, title/pause/results, transit overlay, settings+guide), hud_feed.gd, crosshair.gd
shaders/              planet.gdshader, planet_ring.gdshader, space_sky.gdshader, city_sky.gdshader, shockwave, swarm_compute/draw, vignette
tools/blender/        world layout grammar lives in scripts/world/world_gen.gd; kit modules in
                      build_world_kit.py, static/title fallback in layout.py + build_arena.py,
                      build_bots.py (merged rig parts), build_weapons.py, build_ship.py, build_props.py, hires.py, preview.py, common.py
tools/textures/       gen_textures.py (PBR textures, facades, bot armor, FX sprites)
tools/audio/          synth_audio.py, make_voices.sh (announcer + OVERPRESSURE AI lines), measure.py
tools/playtest/       playtest.py (windowed scripted runs → report/metrics/screenshots)
tests/                test_*.gd unit tests + playtest_*.json scenarios
docs/                 GDD, ARCHITECTURE, ART_BIBLE, ASSET_REGISTRY, ROADMAP, DECISIONS, PLAYTEST, TOOLKIT
art/                  Blender sources (.blend, .gdignore'd);  dev/ previews & playtest artifacts
```

See `docs/GDD.md`, `docs/ARCHITECTURE.md`, `docs/DECISIONS.md` and `AGENTS.md`.
