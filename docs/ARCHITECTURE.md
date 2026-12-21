# Architecture

Godot 4.8 stable, Forward+, GDScript only. 1920×1080 canvas (stretch `canvas_items`/`expand`,
window override 1600×900), MSAA 4× + FXAA, ACES tonemap, SSAO, volumetric fog, glow.

## Runtime scene graph (built in code by `GameFlow._ready()`)

```
scenes/main.tscn → Main (GameFlow, PROCESS_MODE_ALWAYS)
├── Arena (arena.gd)            active world glb (world_<planet>.glb) + colliders, Environment (city sky
│                               shader), moon, lamp/wall/gate lights, barrels, PhysicsProps, Relay pylons,
│                               Hologram billboards, street drones, weather particles, hazard meshes
│                               (Dynamic + extra light nodes are cleared/queued on load_world)
├── Entities (Node3D, groups entities/fx_root)   bots, rockets, cores, enemy bolts, debug barrels
├── GpuSwarm (gpu_swarm.gd)     Vulkan compute ember field (MultiMesh + Texture2DRD)
├── Squad (SquadDirector)       NavGrid over the active world, slots, firing tokens, blast warnings
├── Player (player.gd)          CharacterBody3D layer 2 → Head → Camera3D → Weapons viewmodel
├── Hud (hud.gd, CanvasLayer)   HUD (boss bar, relay counter, tips), title/pause/results, transit overlay,
│                               settings (graphics/controls/audio/how-to-play guide)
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
- Blast targets: `Player`, `BotBase` subclasses, `ExplosiveBarrel`.

### Player (`scripts/player/player.gd`)
- Movement/dash/slide/jump/slam/bunny-hop/wave-jump/parry/health/camera FOV/shake/recoil;
  `_clamp_to_world()` bounds safety net; latches just-pressed actions in `_process` for
  `_physics_process` (also makes playtest input deterministic).
- Settings integration: mouse sensitivity multiplier (`Game.look_sensitivity()`), invert Y,
  gamepad right-stick look (deadzone 0.16, `JOY_AXIS_RIGHT_X/Y`), base FOV from
  `Game.view_fov()` (zoom = base−34° ≥ 50°), optional FOV kick (`fov_kick`), `add_trauma`
  no-ops when `screen_shake` is off, `take_damage` multiplies by `Game.diff_player_damage()`
  unless `info.no_difficulty_scale`.
- Ground accel/friction and slide friction multiply `Arena.floor_grip` (static, set by chapter
  theme; 0.42 on Cryo Vault ice).
- `aim_at(point)`, `get_state()`, `teleport()`, `parry_check()` used by projectiles and bots.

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

### Worlds, campaign & transit (`scripts/data/layout_data.gd`, `arena_layout.gd`, `arena.gd`, `campaign.gd`, `transit.gd`)
- `tools/blender/layout.py` builds 3 districts (arc9, kepler, vesta) → `layout_data.gd`; `ArenaLayout.use_world(id)` switches static fields (`world, half, obstacles, buildings, platforms, zones, gates, barrels, lamps, wall_lights, phys_props, relays, model_path`). Zones carry `kind` (`stack` / `street` / `arena` / `vertical`), `setpiece_x/z/r`, `spawn_*`, `gate_start/count`, bounds. World defs assign `zones = [kind_a, kind_b]` and 3 `relays`.
- `Arena.load_world(id)` swaps the merged-chunk world model (`Chunk_*`), frees old lights (`_extra_lights`) and queues Dynamic children (barrels, props, relays, holograms, drones, hazards), builds box/cylinder colliders from `ArenaLayout.obstacles/platforms` + floor + 48 m perimeter walls/ceiling, lights, gate lights, barrels, `PhysicsProp`s, `Relay`s, `Hologram` billboards, street drones, hazard root; `set_render_enabled(false)` hides the district and releases its `WorldEnvironment` while transit plays. `apply_theme(theme)` sets the `city_sky.gdshader` params (gradient/stars/moon/clouds), ambient/fog/moon/lamps/wall lights and `AccentGlow`/`AccentDim` neon materials, `Arena.floor_grip`, weather particles and hazards; `apply_graphics()` toggles SSAO/glow/volumetric fog/shadows; `set_meltdown_off(true)` dims the reactor district for the finale.
- `Campaign`: 3 `PLANETS` (visual palettes for the planet/space shaders + transit colour), 6 `CHAPTERS` (zone, modifier, tip, holo taunt, waves including elites/boss, intro/outro, voice ids, theme incl. weather/hazard/grip), `QUIPS` + `TIPS`, `wave_voice(ci, wave)` (18 unique lines), `quip_voice`, `flat_wave_to_chapter`, `total_waves`, `transit_between`, `ENDING_LINES`.
- `GameFlow` states: TITLE → TRANSIT → PLAYING → VICTORY / DEFEATED (+ TRANSIT between chapters) and modes `campaign` / `endless` / `training` (+ `ng_plus`). `_begin_transit_to(n)` configures `TransitScene` + HUD overlay; `_finish_transit()` → `_start_chapter_run(n)` swaps world, rebuilds `NavGrid`, teleports to the zone spawn, resets stats, starts wave intermission. `Dev.skip_transit` (`--skip-transit`) bypasses transit for most playtests; `debug_begin_transit` always plays it. Wave runner spawns at zone gates (all gates in Endless/Training), scales bot HP by wave/difficulty/NG+, and drives quips/tips/boss callbacks. `on_relay_destroyed`, `on_boss_phase/shield_broken/defeated` keep score, HUD and finale state in sync.
- `TransitScene`: frigate (48 m, `frigate.glb`), planet sphere (`planet.gdshader` — analytic sine-warped noise, world-position normals, no hash cells), ring quad (`planet_ring.gdshader`, depth-tested behind planet), space sky (`space_sky.gdshader`), 64 additive warp streaks parented to the camera, engine/sun/ship key+fill lights, eased chase camera keeping the ship centre-left and the whole planet in frame.

### HUD / settings / meta (`scripts/ui/hud.gd`, `addons/devkit/game.gd`)
- `Hud` builds everything in code: play HUD (wave/chapter or mode label, hostiles, score without
  zero-padding, relays counter, boss bar, rank/tier, health/dash/parry, weapon/ammo/charge, hint
  plate, tip strip, subtitle plate, banner), title (6 buttons + 3-line summary), pause, results
  (dark stats plate incl. best line), transit overlay (dark lower-third panel), settings overlay
  with 4 tabs (GRAPHICS, CONTROLS, AUDIO, HOW TO PLAY guide). `open_settings` snapshots/hides
  title/pause/play/results/transit; `close_settings` restores exactly. Debug helpers
  `debug_cursor_click`, `debug_*_visible`, `debug_transit_title`, `debug_results_text`.
- `Game` (autoload `addons/devkit/game.gd`): settings defaults/sanitising/apply, keyboard+mouse
  rebinding plus `_apply_joypad()` gamepad defaults, difficulty/FOV/sensitivity helpers, save
  slots, and `get_best/record_best/unlock_ng_plus/has_ng_plus` persisted in `user://saves/bests.json`.

### Enemies (`scripts/enemies/`)
- `NavGrid`: AStarGrid2D sized 2 × ArenaLayout.half (120 × 120 cells) rasterised from blocking obstacle OBBs (containers, barriers, crates, pillars, columns, tanks, buildings) + wall margin + central platform; string-pulled paths, grid LOS, nearest-free clamping.
- `BotBase`: physics loop (gravity, knockback/stagger, steering or dash movement, `_dash_tick` hook),
  faces target, `_move_to` navigation, separation, aim-juke detection, blast dodge, hitscan/blast
  entry points, weakpoint/shield hook `modify_incoming`, death explosion + GameFlow credit.
  `elite` flag (set by `BotFactory` for `<kind>_elite`): ×1.62 HP, ×1.5 score, gold emissive
  material tint (`_tint_elite`), 1.13× scale (`_animate`), projectile ×1.25 damage (in
  `EnemyProjectile`). `model_path == ""` allowed for script-built bosses.
- `Trooper` (bursts 3/5 elite, strafing orbit), `Stinger` (windup/lunge/recover state machine, parry
  handling in `_dash_tick`, 0.65× recovery when elite), `Sapper` (fuse, beep, explode/parry/defuse),
  `Bulwark` (shield cone, back core, volleys, telegraphed stomp with parry negation), `Warden`
  (flying sentinel: hovers ~2.85 m via an altitude spring in `_steer`, orbits at ~11.5 m, 3/5-bolt
  salvos, eye core ×1.6), `OverpressureCore` (ch6 boss: script-built reactor sphere + armour cage +
  rotating rings + shield bubble + telegraph ring + triple laser beams; 3 phases, shield
  absorption/break/stagger, volleys, add summons via `GameFlow._spawn_spawned`, laser sweep,
  meltdown shockwaves; `_blow_up` chain FX + `GameFlow.on_boss_defeated`).
- `Relay` (`scripts/systems/relay.gd`) and `Hologram` (`scripts/arena/hologram.gd`) live in
  `scripts/systems/` and `scripts/arena/`.
- Procedural animation: `_anim_parts` drives hierarchical nodes (Torso, Head, ArmL/R, Leg→Shin→Foot,
  Weapon, Cannon, Shield, BladeArm/BladeGlow, WingL/R/B, Beacon, Sapper legs) with walk cycles,
  knee/ankle bends, counter-twist, head tracking, recoil springs and dodge rolls.
- `SquadDirector`: slots on a ring around the player (rotating drift, nav-clamped), attack tokens
  (max 2 ranged bursts simultaneously), `alert_blast_warning`, `nearest_bot` for reflected bolts.

### Arena (`scripts/arena/arena.gd`, `hologram.gd`, `relay.gd`, `explosive_barrel.gd`, `physics_prop.gd`)
- Geometry from the 8 merged chunks per world (`assets/models/worlds/world_<planet>.glb`, built by
  `tools/blender/build_arena.py` from `tools/blender/layout.py`, which also emits
  `scripts/data/layout_data.gd`).
- Colliders: OBB boxes from layout obstacles + platform decks + floor + 48 m perimeter walls +
  ceiling + central cylinder (see `_build_layout_colliders`). Lights, gate alert pulses, barrels,
  physics props, relays, holograms, street drones at layout positions.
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
tools/blender/layout.py ──► build_arena.py ──► assets/models/arena/arena.glb + scripts/data/arena_layout.gd
tools/blender/common.py ──► build_weapons.py / build_bots.py / build_props.py ──► assets/models/{weapons,bots,props}/*.glb
tools/textures/gen_textures.py ──► assets/textures/{env,fx,decals}/*.png
tools/audio/synth_audio.py ──► assets/audio/sfx/*.wav + assets/audio/music/*.ogg
tools/audio/make_voices.sh (Piper TTS + ffmpeg radio FX) ──► assets/audio/voice/announcer/*.wav
godot --headless --path . --import   (imports glb/png/wav/ogg/ttf → .import + .godot cache)
```
All generators are deterministic and re-runnable; binary assets are LFS-tracked.

## Testing & verification

- Unit: 52+ tests in `tests/test_*.gd` (audio kit incl. 18-wave voice mapping, blast maths incl.
  rocket-jump apex window, nav grid, style ranks, Dev helpers, Game autoload incl. shooter
  settings/difficulty/joypad/bests/NG+, campaign contracts: chapter modifiers, zone archetypes,
  relays, elites, boss final wave).
- Integration: 9 scripted windowed playtests `tests/playtest_{combat,arsenal,waves,features,title_ui,campaign,systems,ai,showcase}.json`
  through `tools/playtest/playtest.py` → `dev/playtests/<name>/` (report.json, metrics.json,
  run.log, screenshots). `--no-mouselook` (Dev) freezes mouse look for deterministic aim.
- Gate: `tools/kit/check.sh [--full|--fast|--exports]`.

## Performance

Recent playtests: avg 150–330 FPS, p95 ≈ 5 ms at 1280×720-class window with 5–8 bots, full
lighting/weather/hazard FX on RTX 5060 Ti; gameplay draw calls ≈ 430–650 (title orbit ≈ 700–900
because it views the whole city). Weather uses GPUParticles3D; relay/hologram/drone meshes do not
cast shadows (saves ~500 shadow-pass draw calls). The 150 ms max spike is first-frame startup
(asset upload).
