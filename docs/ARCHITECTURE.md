# Architecture

Godot 4.8 stable, Forward+, GDScript only. 1920×1080 canvas (stretch `canvas_items`/`expand`,
window override 1600×900), MSAA 4× + FXAA, ACES tonemap, SSAO, volumetric fog, glow.

## Runtime scene graph (built in code by `GameFlow._ready()`)

```
scenes/main.tscn → Main (GameFlow, PROCESS_MODE_ALWAYS)
├── Arena (arena.gd)            active world glb (world_<planet>.glb) + colliders, Environment, moon,
│                               lamps/wall lights from layout, gate lights, ExplosiveBarrels, PhysicsProps
│                               (Dynamic child node is cleared on load_world)
├── Entities (Node3D, groups entities/fx_root)   bots, rockets, cores, enemy bolts, debug barrels
├── GpuSwarm (gpu_swarm.gd)     Vulkan compute ember field (MultiMesh + Texture2DRD)
├── Squad (SquadDirector)       NavGrid over the active world, slots, firing tokens, blast warnings
├── Player (player.gd)          CharacterBody3D layer 2 → Head → Camera3D → Weapons viewmodel
├── Hud (hud.gd, CanvasLayer)   HUD, title/pause/results, transit overlay, settings (graphics/controls/audio)
├── Transit (transit.gd)        interplanetary frigate cutscene (own camera/env, planet shader, space sky)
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
- Movement/dash/slide/jump/slam/bunny-hop/wave-jump/parry/health/camera FOV/shake/recoil; `_clamp_to_world()` bounds safety net; latches just-pressed
  actions in `_process` for `_physics_process` (also makes playtest input deterministic).
- `aim_at(point)`, `get_state()`, `teleport()`, `parry_check()` used by projectiles and bots.

### Weapons (`scripts/player/weapons.gd` + `scripts/weapons/rocket.gd`)
- 4 weapon slots: VULCAN (auto hitscan pulses + RMB piercing Overcharge Burst), HAVOC (rapid
  `RocketProjectile`s, custom blast cfg, RMB remote detonate → airburst), REAVER (melee combo +
  parry blade strike), THUMPER (shock blast + self-launch). Viewmodel container `_vm_root` under the
  camera (per-weapon `base_pos/base_rot/scale`, sway, bob, recoil spring, reload dip, switch raise,
  dash/slide tilt, 3 Reaver slash arcs), muzzle flash quad + light, parry arc.
- `_hitscan(origin, dir, length, info)`: analytic ray-sphere test against group `shootable`
  non-physics nodes (rockets/cores) + physics raycast (mask 1|4|8) against world/bots/barrels;
  colliders with `on_hitscan(info)` return `{handled, hit, kill, weakpoint, blocked, detonated}`;
  `pierce` continues through targets. Reports hit-markers to GameFlow/HUD.
- Projectiles: `CoreProjectile` (bounce, fuse, airburst), `RocketProjectile` (40 m/s, 4 s fuse,
  airburst/remote detonate), `EnemyProjectile` (parry-able, reflects & homes to nearest bot).

### Worlds, campaign & transit (`scripts/data/layout_data.gd`, `arena_layout.gd`, `arena.gd`, `campaign.gd`, `transit.gd`)
- `tools/blender/layout.py` builds 3 districts (arc9, kepler, vesta) → `layout_data.gd`; `ArenaLayout.use_world(id)` switches static fields (`world, half, obstacles, buildings, zones, gates, barrels, lamps, wall_lights, phys_props, model_path`).
- `Arena.load_world(id)` swaps the merged-chunk world model (`Chunk_*`), frees all old lights (`_extra_lights`), builds box/cylinder colliders from `ArenaLayout.obstacles/platforms` + floor + 48 m perimeter walls/ceiling, lights, gate lights, barrels and `PhysicsProp`s; `set_render_enabled(false)` hides the district and releases its `WorldEnvironment` while transit plays. `apply_theme()` recolours sky/ambient/fog/moon/lamps/wall lights and the `AccentGlow`/`AccentDim` neon materials; `apply_graphics()` toggles SSAO/glow/volumetric fog/shadows.
- `Campaign`: 3 `PLANETS` (visual palettes for the planet/space shaders), 6 `CHAPTERS` (zone, waves, intro/outro, voice ids, theme), `flat_wave_to_chapter`, `transit_between`, `ENDING_LINES`.
- `GameFlow` states: TITLE → TRANSIT → PLAYING → VICTORY / DEFEATED (+ TRANSIT between chapters). `_begin_transit_to(n)` configures `TransitScene` + HUD overlay; `_finish_transit()` → `_start_chapter_run(n)` swaps world, rebuilds `NavGrid`, teleports to the zone spawn, resets stats, starts wave intermission. `Dev.skip_transit` (`--skip-transit`) bypasses transit for most playtests; `debug_begin_transit` always plays it.
- `TransitScene`: frigate (48 m, `frigate.glb`), planet sphere (`planet.gdshader`), space sky (`space_sky.gdshader`), 64 additive warp streaks parented to the camera, engine/sun lights, eased camera from a wide chase to a planet reveal.

### Enemies (`scripts/enemies/`)
- `NavGrid`: AStarGrid2D sized 2 × ArenaLayout.half (120 × 120 cells) rasterised from blocking obstacle OBBs (containers, barriers, crates, pillars, columns, tanks, buildings) + wall margin + central platform; string-pulled paths, grid LOS, nearest-free clamping.
- `BotBase`: physics loop (gravity, knockback/stagger, steering or dash movement, `_dash_tick` hook),
  faces target, `_move_to` navigation, separation, aim-juke detection, blast dodge, hitscan/blast
  entry points, weakpoint/shield hook `modify_incoming`, death explosion + GameFlow credit.
- `Trooper` (bursts, strafing orbit), `Stinger` (windup/lunge/recover state machine, parry
  handling in `_dash_tick`), `Sapper` (fuse, beep, explode/parry/defuse), `Bulwark` (shield cone,
  back core, volleys, telegraphed stomp with parry negation), `Warden` (flying sentinel: hovers
  ~2.85 m via an altitude spring in `_steer`, orbits at ~11.5 m, 3-bolt salvos, eye core ×1.6).
- Procedural animation: `_anim_parts` drives hierarchical nodes (Torso, Head, ArmL/R, Leg→Shin→Foot,
  Weapon, Cannon, Shield, BladeArm/BladeGlow, WingL/R/B, Beacon, Sapper legs) with walk cycles,
  knee/ankle bends, counter-twist, head tracking, recoil springs and dodge rolls.
- `SquadDirector`: slots on a ring around the player (rotating drift, nav-clamped), attack tokens
  (max 2 ranged bursts simultaneously), `alert_blast_warning`, `nearest_bot` for reflected bolts.

### Arena (`scripts/arena/arena.gd`, `explosive_barrel.gd`, `scripts/data/arena_layout.gd`)
- Geometry from `assets/models/arena/arena.glb` (built by `tools/blender/build_arena.py` from
  `tools/blender/layout.py`, which also emits `scripts/data/arena_layout.gd`).
- Colliders: trimesh per mesh (skipping Mark/GateGlow/LampGlass/WallGlow strips). Lights, gate
  alert pulses, barrels at layout positions.

### Game flow & UI (`scripts/game/game_flow.gd`, `scripts/ui/hud.gd`, `crosshair.gd`)
- States TITLE → PLAYING → VICTORY/DEFEATED, pause (SceneTree.paused + PROCESS_MODE_ALWAYS),
  scene reload on restart. Wave timeline runner with pending queue + alive cap 8.
- Style/score, slow-mo/hitstop (`Engine.time_scale` with ignore-time-scale timers + token),
  announcer voice, popups/banners, HUD polling every frame from `_hud_update()`.
- Debug/playtest hooks at the bottom of `game_flow.gd` (`debug_*`, `get_state`).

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

- Unit: 33 tests in `tests/test_*.gd` (audio kit, blast maths incl. rocket-jump apex window,
  nav grid, style ranks, Dev helpers, Game autoload).
- Integration: scripted windowed playtests `tests/playtest_{combat,arsenal,waves,ai,showcase}.json`
  through `tools/playtest/playtest.py` → `dev/playtests/<name>/` (report.json, metrics.json,
  run.log, screenshots). `--no-mouselook` (Dev) freezes mouse look for deterministic aim.
- Gate: `tools/kit/check.sh [--full|--fast|--exports]`.

## Performance

Recent playtests: avg 150–320 FPS, p95 ≈ 5–5.5 ms at 1280×720-class window with 5–8 bots, full
lighting and explosion FX on RTX 5060 Ti; draw calls ≈ 400–650. The 150 ms max spike is first-frame
startup (asset upload).
