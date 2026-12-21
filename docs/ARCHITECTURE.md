# Architecture

Godot 4.8 stable, Forward+, GDScript only. 1920×1080 canvas (stretch `canvas_items`/`expand`,
window override 1600×900), MSAA 4× + FXAA, ACES tonemap, SSAO, volumetric fog, glow.

## Runtime scene graph (built in code by `GameFlow._ready()`)

```
scenes/main.tscn → Main (GameFlow, PROCESS_MODE_ALWAYS)
├── Arena (arena.gd)            procedural district (WorldGen layout → kit MultiMesh) or static fallback
│                               world_<planet>.glb + colliders, Environment (city sky shader), moon,
│                               lamp/wall/gate lights, barrels, PhysicsProps, Relay pylons, DataCores,
│                               Hologram billboards, street drones, weather particles, hazards + nature
│                               events (Dynamic + extra light nodes cleared/queued on load_world)
├── Entities (Node3D, groups entities/fx_root)   bots, rockets, cores, enemy bolts, debug barrels
├── GpuSwarm (gpu_swarm.gd)     Vulkan compute ember field (MultiMesh + Texture2DRD)
├── Squad (SquadDirector)       NavGrid over the active world, slots, firing tokens, blast warnings
├── Player (player.gd)          CharacterBody3D layer 2 → Head → Camera3D → Weapons viewmodel
├── Hud (hud.gd, CanvasLayer)   kinetic HUD (HudFeed event bus, rank/HP/boss/nav/weapon panels, nature
│                               indicator) + title/pause/results, transit overlay, settings + guide
├── Transit (transit.gd)        interplanetary frigate cutscene (own camera/env, analytic planet shader,
│                               banded ring quad, space sky, ship key/fill lights)
└── TitleCam (Camera3D)         orbiting title camera over the plaza
```
Shockwaves are added to `tree.current_scene` (Main). Autoloads: `Audio`, `Game`, `Dev`.

## Systems

### Blast / Shockwave (`scripts/systems/blast.gd`, `shockwave.gd`, `shaders/shockwave.gdshader`)
- `Blast.compute_impulse()` pure static math (radial falloff + floor image-source reflection).
- `Blast.detonate(tree, origin, cfg)` spawns a `Shockwave` (config = power, radius, damage, speed,
  self_damage_mult, kind, team, sound, reflect_factor/range, fx_scale, player_credit, source).
- `Shockwave._physics_process`: advances `front` by `speed·dt`; every tick tests nodes in group
  `blast_targets` not yet hit: distance ≤ front ⇒ LOS ray (mask 1) ⇒ impulse × occlusion, damage
  with falloff, self-team multiplier ⇒ `target.apply_blast(dict)`. Marks targets beyond radius.
- Visuals built in code: turbulent additive sphere shader (scale = front), ground dust ring quad,
  OmniLight flash, CPUParticles3D bursts (sparks, fire flash, smoke), scorch `Decal` (cap 22).
- Freed-instance safety: source RID + `_source_is_player` captured in `setup()`.
- v3.0: config adds `can_be_wave_parried`, `parry_return`, `actors_only` (only Player/BotBase — used by
  the Kepler tide surge so the global wave cannot chain-detonate barrels/relays). When an enemy (team 1)
  wave front reaches the Player, `Player.wave_parry_check(_origin)` (active parry + facing cone) deflects
  it: damage is skipped, `Shockwave.parry_return_cfg()` (power ×1.4, radius ×1.25, damage ×0.6, team 0,
  no self damage, self impulse 1.0, kind `wave_parry`, never parry-able again) detonates via
  `Blast.detonate`, and `GameFlow.on_wave_parried` adds style 250 + pressure 25.
- Blast targets: `Player`, `BotBase` subclasses, `ExplosiveBarrel`, `Relay`, `PhysicsProp`.

### Player (`scripts/player/player.gd`)
- Movement/dash/slide/jump/slam/bunny-hop/wave-jump/parry/health/camera FOV/shake/recoil;
  `_clamp_to_world()` bounds safety net; latches just-pressed actions in `_process` for
  `_physics_process` (also makes playtest input deterministic).
- Settings integration: mouse sensitivity multiplier (`Game.look_sensitivity()`), invert Y,
  gamepad right-stick look (deadzone 0.16, `JOY_AXIS_RIGHT_X/Y`), base FOV from
  `Game.view_fov()` (zoom = base−34° ≥ 50°), optional FOV kick (`fov_kick`), `add_trauma`
  no-ops when `screen_shake` is off, `take_damage` multiplies by `Game.diff_player_damage()`
  unless `info.no_difficulty_scale`.
- Ground accel/friction and slide friction multiply `Arena.grip_for(pos)` (1.0 inside the Vesta covered
  hall, else `Arena.floor_grip`: 0.42 on Cryo black ice).
- v3.0: **Pressure** 0–100 (`add_pressure`, decay 4/s after 5 s, `vent_pressure()` at 100 → Blast power 30
  r 9.5 dmg 70 team 0 with zero self damage, 0.25 s i-frames, reset, style `pressure_vent`), **Wave Dash**
  (in `_wave_window` with `_wave_dash_cd<=0`: free dash refunding a charge, speed 34, 0.9 s cd, +8
  pressure, style `wave_dash`), **Mag-Line tether** (`_try_tether` 30 m ray mask 1|4|8, 1.2 s cd; light
  bots pulled 18 m/s + stagger, heavy/boss/world pulls the player 26 m/s gravity-off until within 3 m /
  jump / 3 s, cyan line mesh; pure helpers `tether_pull_velocity`, `tether_mode_for`), `rescued` signal
  when falling below `ArenaLayout.rescue_y` teleports to `nearest_safe_point`.
- `aim_at(point)`, `get_state()`, `teleport()`, `parry_check()`, `wave_parry_check(origin)` used by
  projectiles/bots/waves.

### Weapons (`scripts/player/weapons.gd` + `scripts/weapons/rocket.gd`)
- 4 weapon slots: VULCAN (13 dmg / 0.078 s hitscan pulses, 65 m; RMB piercing Overcharge Burst =
  8 rounds → 5 × 20 dmg, 1.1 s cd), HAVOC (rapid `RocketProjectile`s, custom blast cfg, RMB remote
  detonate → airburst), REAVER (melee combo 55/60/95 + 48 dmg parry blade strike), THUMPER (LMB
  blast 38 dmg r 6.0 power 22 + explicit stagger/cancel_windup on bots in radius; RMB self-launch
  19.5 / 5.4 / 12 dmg, 1.5 s cd, zero self-damage). Viewmodel container `_vm_root` under the
  camera (per-weapon `base_pos/base_rot/scale`, sway, bob, recoil spring, reload dip, switch
  raise, dash/slide tilt, 3 Reaver slash arcs), muzzle flash quad + light, parry arc.
- `_hitscan(origin, dir, length, info)`: analytic ray-sphere test against group `shootable`
  non-physics nodes (rockets/cores) + physics raycast (mask 1|4|8) against world/bots/barrels;
  colliders with `on_hitscan(info)` return `{handled, hit, kill, weakpoint, blocked, detonated}`;
  `pierce` continues through targets. Reports hit-markers to GameFlow/HUD.
- Projectiles: `CoreProjectile` (bounce, fuse, airburst), `RocketProjectile` (40 m/s, 4 s fuse,
  airburst/remote detonate), `EnemyProjectile` (parry-able, reflects & homes to nearest bot).

### Worlds, campaign & transit (`scripts/world/world_gen.gd`, `scripts/data/layout_data.gd`, `arena_layout.gd`, `arena.gd`, `campaign.gd`, `transit.gd`)
- **Static fallback**: `tools/blender/layout.py` builds 3 legacy districts (arc9, kepler, vesta) → `layout_data.gd`; `ArenaLayout.use_world(id)` switches static fields (`world, half, obstacles, buildings, platforms, zones, gates, barrels, lamps, wall_lights, phys_props, relays, model_path`). Zones carry `kind` (`stack` / `street` / `arena` / `vertical`), `setpiece_x/z/r`, `spawn_*`, `gate_start/count`, bounds. Used on the title screen and as a fallback.
- **Procedural worlds (`WorldGen`, pure static)**: `generate(planet_id, seed, chapter)` (own FNV mixing + seeded RNG; `mix_seed`, `chapter_seed`, `kit_path`) returns a full layout Dictionary (obstacles, platforms, zones, gates, relays, pois, barrels, lamps, wall_lights, phys_props, islands, terraces, plates, walk_areas, bridges, ramps, roofs, canals, canal_bridges, rift_strips, bridge_cells, indoor_rects, landmark, skyline, nature, holo_spots, rescue_y, safe_points, player_spawn, ground_mode, signature). Planet grammars: **arc9** full floor (grid blocks/facades, edge canals + bridges, 2 overpass decks + ramps + data cores, elevator landmark, skyline, `squall`); **kepler** islands (hub + 2 zone islands + ring of small islands, MST bridges + loops, terraces at −3.5 with ramps, crystal landmark + SkyRing, `tide`); **vesta** plates (12×12 10 m cells, meander rifts + branch, auto-bridged corridors, plates from row runs, catwalk decks, roofed street hall + indoor rect, reactor landmark, skyline, `whiteout`). `validate(layout)` checks counts, bounds, walkability/blocking, 9.8 m boss clear ring and 2 m flood-fill connectivity; `zone_free`, `_collect_safe_points`.
- **`ArenaLayout`**: `use_world(id)` (static) / `use_layout(layout)` (generated) + generated fields (`layout_data, ground_mode, islands, terraces, plates, walk_areas, bridges, ramps, roofs, canals, canal_bridges, rift_strips, bridge_cells, indoor_rects, landmark, skyline, nature, holo_spots, rescue_y, safe_points, world_seed, layout_sig, seed_chapter`); `zone()/zone_gates()/nearest_safe_point()/is_indoor()/point_in_walk()/needs_walk_whitelist()` (full-floor districts walk everywhere; islands/plates use the whitelist).
- `Arena.load_world(id)` dispatches: generated → `_build_generated_world()` instantiates `assets/models/worlds/kit_<planet>.glb`, buckets transforms per module (one MultiMeshInstance3D per module; single meshes for water/abyss/landmarks/sky ring), `_build_generated_colliders()` creates cylinder colliders for islands/terraces/setpieces, boxes for plates/bridges/ramps/roofs/obstacles/platforms + 48 m walls/ceiling; static → merged-chunk `Chunk_*` model + `_build_layout_colliders()`. Both paths then build lights (color fallback from layout lamp/accent colors), gate lights, `_build_barrels`, `_build_physics_props`, `_build_relays`, `_build_pois` (DataCore at each untaken POI), `_build_holograms` (uses `holo_spots`), `_build_street_life`, `_clear_hazard`, `_clear_weather`, `_build_nature`, hazard root. `set_render_enabled(false)` hides the district + releases its `WorldEnvironment` while transit plays. `apply_theme(theme)` sets `city_sky.gdshader` params, ambient/fog/moon/lamps/wall lights + accent materials, `Arena.floor_grip`, remembers base fog density/color for whiteout, sets weather + hazards; `apply_graphics()` toggles SSAO/glow/volumetric fog/shadows; `set_meltdown_off(true)` dims/kills lights and clears nature for the finale.
- **Nature (`Arena._build_nature/_update_nature/nature_hud`)**: `tide` (water plane y from `_tide_level_at`, surge Blast team 1 kind `tide` `actors_only`, flood damage 15 every 0.85 s below level−1.15); `squall` (periodic wind push + lightning telegraph rings r 3.2 → 22 dmg + wave window, `squall_thunder`); `whiteout` (fog/volumetric ×2.5, sky/fog lerp, wind). Debug `debug_nature*`, `debug_nature_force`, `debug_draw_stats`.
- `Campaign`: 3 `PLANETS` (visual palettes for the planet/space shaders + transit colour), 6 `CHAPTERS` (zone, modifier, tip, holo taunt, waves including elites/boss, intro/outro, voice ids, theme incl. weather/hazard/grip), `QUIPS` + `TIPS`, `wave_voice(ci, wave)` (18 unique lines), `quip_voice`, `flat_wave_to_chapter`, `total_waves`, `transit_between`, `ENDING_LINES`.
- `GameFlow` states: TITLE → TRANSIT → PLAYING → VICTORY / DEFEATED (+ TRANSIT between chapters) and modes `campaign` / `endless` / `training` (+ `ng_plus`). `_begin_transit_to(n)` configures `TransitScene` + HUD overlay; `_finish_transit()` → `_start_chapter_run(n)` swaps world, rebuilds `NavGrid`, teleports to the zone spawn, resets stats, starts wave intermission. `Dev.skip_transit` (`--skip-transit`) bypasses transit for most playtests; `debug_begin_transit` always plays it. **v3.0 seeds/worlds**: `run_seed` (title preview seed via `_title_seed()`, random `_random_seed()` per run, saved as `seed` in slot 0; `start_game(chapter=-1, plus_mode, seed_override)` handles CONTINUE/NEW RUN/NG+/chapter advance); `_prepare_world(n)` runs `WorldGen.generate` + `validate` and logs `world_generated` (ms/sig/valid) — called from `_begin_transit_to(n)` during transit so `_start_chapter_run` just consumes `_prepared_layout` via `_ensure_prepared_world` (or generates immediately when transit is skipped/restarted); `_start_chapter_run(n, resume_endless)` swaps `ArenaLayout.use_layout(layout)` + `arena.load_world(planet)` + fresh `NavGrid`. **Endless** picks a random planet+seed, and every 5 cleared waves `_begin_endless_transit()` prepares a new planet/seed, runs a short transit, and resumes (`resume_endless=true`) keeping score/stats (wave+1, +30 HP, relays reset); Training uses seed 1337; `on_data_core_collected`, `_on_player_rescued`, `unlock_ng_plus(run_seed + 1)` / `Game.get_ng_seed()`. Wave runner spawns at zone gates (all gates in Endless/Training), scales bot HP by wave/difficulty/NG+, and drives quips/tips/boss callbacks. `on_relay_destroyed`, `on_relay_overloaded`, `on_bot_disarmed`, `on_data_core_collected`, `on_wave_parried`, `on_boss_phase/shield_broken/defeated` keep score, HUD and finale state in sync.
- `TransitScene`: frigate (48 m, `frigate.glb`), planet sphere (`planet.gdshader` — analytic sine-warped noise, world-position normals, no hash cells), ring quad (`planet_ring.gdshader`, depth-tested behind planet), space sky (`space_sky.gdshader`), 64 additive warp streaks parented to the camera, engine/sun/ship key+fill lights, eased chase camera keeping the ship centre-left and the whole planet in frame.

### HUD / settings / meta (`scripts/ui/hud.gd`, `scripts/ui/hud_feed.gd`, `addons/devkit/game.gd`)
- `HudFeed` (pure, unit-tested): pool of 8 slots, max 6 visible, 1.2 s keyed merge (`×N`), ease-out-back entry 0.16 s, hold 2.2 s, exit 0.3 s, reflow, pitch = 62 × hud_scale, motion modes full/subtle/off.
- `Hud` builds everything in code: **kinetic play HUD** — top-left wave/chapter or mode label, hostiles, score, relays fly-out icons, nature indicator (`_nature_label` + bar, shown when `nature_hud()` non-empty), banner/intermission; top-right rank letter + 12-seg tier bar/ticks/streaks/decay, style score; event feed column (8 pre-built pooled rows, anchored top-right at 16,180 380×520, scale-pivoted); bottom-left HP ghost + segments + low-HP edge + dash pips + parry label + pressure bar/hint; boss bar (ghost, phase ticks, 5-seg shield); bottom-right weapon slide panel (weapon name/list, ammo pop, ammo pips, charge bar + running stripe); bottom hint plate, tip strip, subtitle plate, nav strip (top-centre y 28 normal / 208 under boss). Title (seed in hint `RUN SEED n`), pause (RUN SEED label), results (SEED line in stats), transit overlay, settings overlay with 4 tabs (GRAPHICS incl. HUD MOTION / HUD SCALE + motion/scale/shooter rows, CONTROLS, AUDIO, HOW TO PLAY). `open_settings` snapshots/hides title/pause/play/results/transit; `close_settings` restores exactly. Debug helpers `debug_cursor_click`, `debug_*_visible`, `debug_transit_title`, `debug_results_text`, `debug_title_hint_text`, `debug_pause_seed_text`, `debug_nature_text`, `debug_feed_*`, `debug_nav_visible_count`.
- `Game` (autoload `addons/devkit/game.gd`): settings defaults/sanitising/apply (`hud_motion`, `hud_scale`, shooter settings, graphics), actions incl. `vent_pressure`/`tether` + `_apply_joypad()`, difficulty/FOV/sensitivity helpers, save slots, and `get_best/record_best/unlock_ng_plus(seed)/get_ng_seed/has_ng_plus` persisted in `user://saves/bests.json`.

### Enemies (`scripts/enemies/`)
- `NavGrid`: AStarGrid2D sized 2 × ArenaLayout.half (120 × 120 cells) rasterised from blocking obstacle OBBs (containers, barriers, crates, pillars, columns, tanks, buildings) + wall margin + optional island/plate walk whitelist (`ArenaLayout.point_in_walk` when `needs_walk_whitelist()`; full-floor arc9 walks everywhere); string-pulled paths, grid LOS, nearest-free clamping.
- `BotBase`: physics loop (gravity, knockback/stagger, steering or dash movement, `_dash_tick` hook),
  faces target, `_move_to` navigation, separation, aim-juke detection, blast dodge, hitscan/blast
  entry points, weakpoint/shield hook `modify_incoming`, death explosion + GameFlow credit.
  `elite` flag (set by `BotFactory` for `<kind>_elite`): ×1.62 HP, ×1.5 score, gold emissive
  material tint (`_tint_elite`), 1.13× scale (`_animate`), projectile ×1.25 damage (in
  `EnemyProjectile`). `model_path == ""` allowed for script-built bosses. v3.0: part HP framework
  (`part_hps/part_max/disarmed`, `_setup_parts`, `default_part`, `apply_part_damage`, `_disarm_part`,
  `_hide_part_node`, `_update_part_modifiers`), overload zone modifiers (`_in_overload_zone` adding
  movetoward slow ×0.65 and damage ×1.25), `base_move_speed`; Trooper weapon 45 (sidearm mode), Bulwark
  shield 120 (frontal hitscan chips it, blasts ×1.7, then no block + speed ×0.75 + stagger), Warden
  cannon 40 (kamikaze dive 14 dmg r 4.5); disarms call `GameFlow.on_bot_disarmed`. Bot GLBs are built
  with one merged multi-material mesh per pivot (`merge_rig_parts` in `build_bots.py`).
- `Trooper` (bursts 3/5 elite, strafing orbit), `Stinger` (windup/lunge/recover state machine, parry
  handling in `_dash_tick`, 0.65× recovery when elite), `Sapper` (fuse, beep, explode/parry/defuse),
  `Bulwark` (shield cone, back core, volleys, telegraphed stomp with parry negation), `Warden`
  (flying sentinel: hovers ~2.85 m via an altitude spring in `_steer`, orbits at ~11.5 m, 3/5-bolt
  salvos, eye core ×1.6, cannon disarm dive), `OverpressureCore` (ch6 boss: script-built reactor
  sphere + armour cage + rotating rings + shield bubble + telegraph ring + triple laser beams;
  HOVER_H 5.0, orbit radius 7.6 to match the clear 9.8 m procedural core arena; 3 phases, shield
  absorption/break/stagger, volleys, add summons via `GameFlow._spawn_spawned`, laser sweep,
  meltdown shockwaves; `_blow_up` chain FX + `GameFlow.on_boss_defeated`).
- `Relay` (`scripts/systems/relay.gd`) and `Hologram` (`scripts/arena/hologram.gd`) live in
  `scripts/systems/` and `scripts/arena/`.
- Procedural animation: `_anim_parts` drives hierarchical nodes (Torso, Head, ArmL/R, Leg→Shin→Foot,
  Weapon, Cannon, Shield, BladeArm/BladeGlow, WingL/R/B, Beacon, Sapper legs) with walk cycles,
  knee/ankle bends, counter-twist, head tracking, recoil springs and dodge rolls.
- `SquadDirector`: slots on a ring around the player (rotating drift, nav-clamped), attack tokens
  (max 2 ranged bursts simultaneously), `alert_blast_warning`, `nearest_bot` for reflected bolts.

### Arena (`scripts/arena/arena.gd`, `hologram.gd`, `explosive_barrel.gd`, `physics_prop.gd`)
- Geometry: generated worlds from kit MultiMeshes (`kit_<planet>.glb` built by
  `tools/blender/build_world_kit.py`); static fallback/title worlds from the 8 merged chunks
  (`world_<planet>.glb` built by `build_arena.py` from `layout.py` → `layout_data.gd`).
- Colliders: generated worlds get cylinder/box surface colliders from layout islands/terraces/
  plates/bridges/ramps/roofs + obstacles (OBB, setpiece cylinders) + platforms + 48 m perimeter
  walls + ceiling; static worlds get OBB boxes from obstacles + platform decks + floor + walls +
  ceiling + central cylinder (`_build_layout_colliders` dispatch). Lights (colors fall back to
  layout lamp/accent colors), gate alert pulses, barrels, physics props, relays, **DataCores**
  (`scripts/systems/data_core.gd`), holograms (from `holo_spots`), street drones at layout positions.
- Nature events (`_build_nature/_update_nature/nature_hud`: tide/squall/whiteout, see Worlds).
- Weather (`_set_weather`): `rain` (streak particles aligned to velocity), `embers` + ash, `spores`,
  `motes`, `snow`, `ash` — GPUParticles3D rooted at the active camera; density from
  `Game.settings.particle_density`.
- Hazards (`_set_hazard` / `_update_hazards`): `vents` orbit floor vents with telegraph ring +
  burn damage/updraft on player and bots; `lasers` 3 sweeping-above-floor rows with telegraph +
  jumpable burn damage. Driven by `_t` and the chapter's hazard zone.
- `set_meltdown_off(on)` finale state; `debug_weather/debug_hazard/debug_grip/debug_relay_count`.

### Game flow & UI (`scripts/game/game_flow.gd`, `scripts/ui/hud.gd`, `crosshair.gd`)
- States TITLE → TRANSIT → PLAYING → VICTORY/DEFEATED (stays PLAYING in Endless/Training loops),
  pause (SceneTree.paused + PROCESS_MODE_ALWAYS), modes `campaign` / `endless` / `training` +
  `ng_plus`. Wave timeline runner with pending queue + alive cap 8; endless waves generated by
  `_endless_wave_events`; training respawns dummies; chapter clear records bests and unlocks NG+.
- Style/score, slow-mo/hitstop (`Engine.time_scale` with ignore-time-scale timers + token; skipped
  when the slow-mo setting is off), announcer voices + throttled quips + one-shot tips + subtitles,
  popups/banners, HUD polling every frame from `_hud_update()` (boss bar, relays, mode labels).
- `_start_chapter_run` selects per-planet music `combat_<planet>.ogg`, boss wave switches to
  `boss_loop.ogg`, title/transit use `amb_loop.ogg`.
- Debug/playtest hooks at the bottom of `game_flow.gd` (`debug_*`, `get_state`; includes
  `debug_start_endless/training`, `debug_boss_hp/shield`, `debug_relays/destroy_relay`,
  `debug_weather/hazard/grip`, `debug_boss_visible`, `debug_*_visible`).

## Asset pipeline

```
tools/blender/layout.py ──► build_arena.py ──► assets/models/worlds/world_*.glb + scripts/data/layout_data.gd  (static/title fallback)
tools/blender/build_world_kit.py ──► assets/models/worlds/kit_{arc9,kepler,vesta}.glb  (procedural world kit modules)
tools/blender/common.py / hires.py ──► build_weapons.py / build_bots.py / build_ship.py / build_props.py ──► assets/models/{weapons,bots,ships,props}/*.glb
tools/blender/build_bots.py merges decorative meshes per pivot (`merge_rig_parts`) + `fix_glb_texcoord` post-pass
tools/textures/gen_textures.py ──► assets/textures/{env,fx,decals}/*.png
tools/audio/synth_audio.py ──► assets/audio/sfx/*.wav + assets/audio/music/*.ogg
tools/audio/make_voices.sh (Piper TTS + ffmpeg radio FX) ──► assets/audio/voice/announcer/*.wav
godot --headless --path . --import   (imports glb/png/wav/ogg/ttf → .import + .godot cache)
```
All generators are deterministic and re-runnable; binary assets are LFS-tracked.

## Testing & verification

- Unit: **67 tests** in `tests/test_*.gd`: v2.2 suite (52) + `test_hud_feed.gd` (4: feed
  lifecycle, keyed merge/eviction, motion modes/scale/pitch, HUD scale application) +
  `test_mechanics.gd` (5: pressure/vent/decay, wave-parry return math, wave-dash refund/speed,
  disarm part HP across Trooper/Bulwark/Warden/overload modifiers, tether helpers + RelayOverload
  multipliers) + `test_worldgen.gd` (5: determinism/chapter mix, 100 unique signatures/planet,
  100-seed validation sweep/planet, planet grammar + boss ring + ArenaLayout adapter contracts,
  generation speed ≤800 ms). `test_runner.gd` awaits coroutine tests. `test_audio.gd` also audits
  every script-referenced SFX file.
- Integration: **12** scripted windowed playtests `tests/playtest_{combat,arsenal,waves,systems,ai,features,title_ui,campaign,showcase,hud,mechanics,worldgen}.json`
  through `tools/playtest/playtest.py` → `dev/playtests/<name>/` (report.json, metrics.json,
  run.log, screenshots). `--no-mouselook` (Dev) freezes mouse look for deterministic aim.
- Gate: `tools/kit/check.sh [--full|--fast|--exports]` (SCENARIOS: combat arsenal waves features
  title_ui campaign systems hud mechanics worldgen; --full adds ai showcase).

## Performance

Recent playtests: avg 150–330 FPS, p95 ≈ 5–6 ms at 1280×720-class window with 5–8 bots, full
lighting/weather/hazard FX on RTX 5060 Ti; generated-world gameplay samples 378–673 draw calls in
open atoll / squall / core-boss views (avg 368, max 849 in `worldgen`); static title orbit ≈ 267.
Weather uses GPUParticles3D; relay/hologram/drone meshes and kit terrain/roofs/skylines do not
cast shadows. Bot rigs merged per pivot (5 bots ≈ 300 primitives instead of ~570 nodes); kit world
uses one MultiMesh per module (33 draws for Kepler); tide surge is `actors_only` (no barrel chain).
The ~150 ms max spike is first-frame startup (asset upload).
