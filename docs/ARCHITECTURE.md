# Architecture

Godot 4.8 stable, Forward+, GDScript only. 1920×1080 canvas (stretch `canvas_items`/`expand`,
window override 1600×900), MSAA 4× + FXAA, ACES tonemap, SSAO, volumetric fog, glow.

## Runtime scene graph (built in code by `GameFlow._ready()`)

```
scenes/main.tscn → Main (GameFlow, PROCESS_MODE_ALWAYS)
├── Arena (arena.gd)            arena.glb instance (+trimesh StaticBody layer 1 per mesh), Environment,
│                               moon, 4 shadowed/unshadowed omni lamps, 4 wall lights, 8 ExplosiveBarrels (layer 8)
├── Entities (Node3D, groups entities/fx_root)   bots, rockets, cores, enemy bolts, Fx bursts, Shockwaves? (see below)
├── Squad (SquadDirector)       nav grid, slots, firing tokens, blast warnings, bot registry
├── Player (player.gd)          CharacterBody3D layer 2 (mask 1|4|8) → CollisionShape, Head → Camera3D → Weapons viewmodel
├── Hud (hud.gd, CanvasLayer)   all UI built in code (vignette, crosshair, HUD, title/pause/results)
└── TitleCam (Camera3D)         orbiting title camera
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
- Movement/dash/slide/jump/wave-jump/parry/health/camera FOV/shake/recoil; latches just-pressed
  actions in `_process` for `_physics_process` (also makes playtest input deterministic).
- `aim_at(point)`, `get_state()`, `teleport()`, `parry_check()` used by projectiles and bots.

### Weapons (`scripts/player/weapons.gd` + `scripts/weapons/*.gd`)
- 3 weapon state machines, viewmodel container `_vm_root` under the camera (base offset, sway, bob,
  recoil spring, reload dip, switch raise, dash/slide tilt), muzzle flash quad + light, parry arc.
- `_hitscan(origin, dir, length, info)`: analytic ray-sphere test against group `shootable`
  non-physics nodes (rockets/cores) + physics raycast (mask 1|4|8) against world/bots/barrels;
  colliders with `on_hitscan(info)` return `{handled, hit, kill, weakpoint, blocked, detonated}`;
  `pierce` continues through targets. Reports hit-markers to GameFlow/HUD.
- Projectiles: `CoreProjectile` (bounce, fuse, airburst), `RocketProjectile` (40 m/s, 4 s fuse,
  airburst/remote detonate), `EnemyProjectile` (parry-able, reflects & homes to nearest bot).

### Enemies (`scripts/enemies/`)
- `NavGrid`: AStarGrid2D 48×48 cells from `ArenaLayout.OBSTACLES` (OBB + inflation 0.55, centre
  platform + wall margin blocked), string-pulled paths, grid LOS, nearest-free clamping.
- `BotBase`: physics loop (gravity, knockback/stagger, steering or dash movement, `_dash_tick` hook),
  faces target, `_move_to` navigation, separation, aim-juke detection, blast dodge, hitscan/blast
  entry points, weakpoint/shield hook `modify_incoming`, death explosion + GameFlow credit.
- `Trooper` (bursts, strafing orbit), `Stinger` (windup/lunge/recover state machine, parry
  handling in `_dash_tick`), `Sapper` (fuse, beep, explode/parry/defuse), `Bulwark` (shield cone,
  back core, volleys, telegraphed stomp with parry negation).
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
