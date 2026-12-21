# Decisions (ADR log)

Append-only. One short entry per non-trivial decision: context, options, decision, consequences.
Newest last. Never rewrite old entries — supersede them.

## Template

### ADR-NNN: <title> — YYYY-MM-DD
- **Status:** accepted | superseded by ADR-XXX
- **Context:** what problem/constraint forced a choice
- **Options:** A … / B … / C …
- **Decision:** chosen option, in one sentence
- **Consequences:** what becomes easier/harder; follow-ups

## Log

### ADR-001: Godot 4.8 + GDScript — 2026-12-20
- **Status:** accepted
- **Context:** need an engine an agent can drive headlessly with text scenes, fast iteration and
  free exports; no Unity/Unreal editor installed, no .NET toolchain on the machine.
- **Options:** Godot 4.8 (GDScript) / Unity (needs install/login/licence) / Unreal (heavy, needs install).
- **Decision:** Godot 4.8 Forward+ with GDScript; export presets for Linux, Windows, Web.
- **Consequences:** text-based scenes/scripts diff well; C# is unavailable unless `godot-mono` is
  installed system-wide (sudo); web export has no threads.

### ADR-002: Programmatic devkit autoloads instead of editor plugins — 2026-12-20
- **Status:** accepted
- **Context:** overlay, playtest runner, audio buses and input map are needed for every project
  variant and must work in exported builds and headless tests.
- **Decision:** plain autoload scripts in `addons/devkit/`; input map and audio buses are created at
  runtime in `Game`/`Audio`; Dev captures screenshots via `get_viewport().get_texture().get_image()`.
- **Consequences:** no editor-UI dependency; project.godot stays small; the Input Map in the editor
  UI won't list the actions (they live in `game.gd`).

### ADR-004: Blasts are expanding shockwave fronts with a Mach-stem floor reflection — 2026-12-20
- **Status:** accepted
- **Context:** the game's identity is ULTRAKILL-style movement tech (rocket jumping, wave riding)
  with "realistic" explosion waves: cover must matter, floor bursts must lift entities, air
  bursts must not, and the wave must be visibly readable.
- **Decision:** `Shockwave` expands at 85 m/s and calls `apply_blast()` on each target once the
  front reaches it. Impulse = power·(1−d/R)^1.35/(1+0.05d); a mirrored image source below the floor
  adds an upward reflected wave when the blast is within 1.25 m of the ground; an occlusion ray to
  the world cuts effects to 20%. Pure maths lives in `Blast` (unit-tested: apex 4–10 m window).
- **Consequences:** wave jumps require timing (press jump after the wave hits you, 0.24 s window);
  far-away explosions are survivable; performance is fine (one node + pooled FX per blast).

### ADR-005: Bots use a 1 m AStarGrid2D nav grid built from ArenaLayout, plus a SquadDirector — 2026-12-20
- **Status:** accepted
- **Context:** NavigationRegion3D baking is opaque and fragile in headless/test runs; bots also need
  coordination (flanking, attack pacing, blast reactions), not just paths.
- **Decision:** `NavGrid` blocks cells covered by layout OBBs (inflated 0.55 m), the centre platform
  and wall margins; paths are string-pulled with grid LOS. `SquadDirector` assigns rotating ring
  slots around the player, grants at most two ranged firing tokens, and broadcasts blast warnings
  so bots scatter from incoming rockets/cores. Bots also juke sideways when kept in the crosshair.
- **Consequences:** deterministic, unit-testable navigation; layout.py stays the single source of
  truth for geometry and navigation. Bots stay on the ground plane (catwalks are player-only).

### ADR-006: Rockets/cores are non-physics shootables hit analytically in hitscan — 2026-12-20
- **Status:** accepted
- **Context:** shooting your own rocket/core mid-air (airburst) is a core mechanic; making
  projectiles physics bodies adds tunneling and collision-layer complexity.
- **Decision:** projectiles are plain Node3D moved by manual raycasts. `Weapons._hitscan` first
  ray-sphere tests every alive node in group `shootable` that is not a CollisionObject3D, picks the
  nearest hit along the ray, and calls the same `on_hitscan` contract as bots/barrels.
- **Consequences:** deterministic airbursts at any framerate; one extra loop over a handful of
  projectiles per pellet (negligible). Tests confirmed a shotgun pellet detonating a 2–5 m rocket.

### ADR-007: Playtest input is latched in `_process`; `--no-mouselook` for deterministic aim — 2026-12-20
- **Status:** accepted
- **Context:** `Dev` injects actions during idle frames; `is_action_just_pressed` read from
  `_physics_process` missed them. OS pointer-warp events also moved the camera during scripted aim.
- **Decision:** `Player` latches just-pressed jump/dash/slide in `_process` and consumes them in
  `_physics_process`; `playtest.py` always passes `--no-mouselook`, which makes Player/Weapons ignore
  mouse-motion events. `aim_at()` computes from the logical eye position, not the possibly-stale
  camera transform.
- **Consequences:** playtests are deterministic at any FPS; real input is unaffected.

### ADR-003: Playtests drive the real window, artifacts in `dev/playtests/` — 2026-12-20
- **Status:** accepted
- **Context:** screenshots must reflect real rendering (headless gives no image), and checks must be
  deterministic and scriptable by an agent.
- **Decision:** JSON scenarios executed by the `Dev` autoload inside a normal (windowed) run;
  external `tools/playtest/playtest.py` adds log scanning and exit codes.
- **Consequences:** needs a display session; on Hyprland the game window may be tiled (portrait
  screenshots) — set a float window rule for `godot` if exact 16:9 shots matter.

### ADR-008: Blackwell GPU path — Vulkan compute ember field + GPU height-field particle physics — 2026-12-20
- **Status:** accepted
- **Context:** target machine is an RTX 5060 Ti (Blackwell GB206, sm_120, Vulkan 1.4 driver 620.85). Requested: optimizations that use the hardware, particle physics.
- **Decision:** `GpuSwarm` runs 8192 particles in RGBA32F storage textures through a RenderingDevice compute pipeline (push constants: emitter, blast front, dt/gravity, respawn/drag). Rendering is one MultiMesh draw whose vertex shader fetches particles with `texelFetch` via `Texture2DRD`; shock fronts from `Blast.detonate` kick particles radially inside the compute shader. Burst debris uses GPUParticles3D with `GPUParticlesCollisionHeightField3D` (enum resolution 3 = 512 cells). Settings expose presets, MSAA/FXAA/SSAO/glow/fog/shadows, particle density, FSR 2.2/1.0 upscaling + render scale, VSync and FPS limit.
- **Consequences:** ultra preset keeps full effects at ~150–320 FPS; low/medium cut GPU load with FSR 2.2. Compute path depends on Forward+/Vulkan (falls back gracefully with a warning if RD/shader creation fails).

### ADR-009: Runtime rebindable input map + settings file — 2026-12-20
- **Status:** accepted
- **Decision:** `Game` owns ACTIONS/MOUSE_ACTIONS defaults, serialises bindings as `{t:"k"|"m", c:code}` under `[bindings]` in `user://settings.cfg`, and re-applies the whole InputMap on every rebind/reset. HUD builds the settings overlay (GRAPHICS/CONTROLS/AUDIO) in code; rebinding captures the next key/mouse press in `Hud._input`.
- **Consequences:** playtests still inject actions by name; unit tests cover rebind/restore, labels, presets and persistence.

### ADR-010: Title screen must not poll the "fire" action — 2026-12-20
- **Status:** accepted
- **Context:** clicking SETTINGS on the title screen started the game: LMB is bound to "fire", and TITLE polled `Input.is_action_just_pressed("fire")` while button `pressed` fires on mouse *release* — so the press started the game first.
- **Decision:** title deployment reacts only to `_unhandled_input` (left mouse click on empty space — GUI buttons consume their clicks) and `ui_accept`. `Hud.debug_cursor_click()` feeds real `InputEventMouseButton` press/release through `Input.parse_input_event` at scaled window coordinates so the playtest covers the full GUI + Input action path.
- **Consequences:** `tests/playtest_title_ui.json` guards this regression; title buttons (DEPLOY / SETTINGS / QUIT) work with real clicks.

### ADR-011: Open worlds per planet, generated from one parametric layout — 2026-12-20
- **Status:** accepted
- **Context:** request: open world instead of an arena, story campaign across planets with interplanetary flights (Halo-like).
- **Decision:** `tools/blender/layout.py` builds three 120 × 120 m districts (`arc9`, `kepler`, `vesta`): central 48 × 48 plaza (original arena layout), 8 m road grid at |x|/|z| = 28, two 28 × 28 m campaign zones in the SW/NE corners, six building blocks (seeded footprints, heights, facade seeds), skyline + landmark, 8.2 m perimeter wall, 22 lamps, 16 gates, 20 barrels, 34 physics props — validated (no overlaps, spawns/gates/barrels clear) before emission. `layout_data.gd` stores all worlds; `ArenaLayout` is a dispatcher switched with `use_world(id)`. `NavGrid` derives its size from `ArenaLayout.half` and rasterises obstacle OBBs (fast for 24k cells). `Arena.load_world(id)` swaps the glb, colliders, lights, barrels and props; `GameFlow._start_chapter_run` switches planet.
- **Consequences:** game logic stays unchanged in coordinates near the origin (all legacy tests keep working in the plaza); world swap costs one glb load + nav rebuild at chapter start (hidden behind transit/results). GPU draw calls rise to ~2.5–4.5k but the RTX 5060 Ti still runs 170–320 FPS avg.

### ADR-012: Interplanetary transit cutscene state — 2026-12-20
- **Status:** accepted
- **Decision:** `TransitScene` (own Camera3D + Environment, frigate glb, procedural planet sphere with `planet.gdshader`, space sky with `space_sky.gdshader`, warp streaks on a shared additive material, engine light). `GameFlow` gains `St.TRANSIT` (enum value 4 so PLAYING/VICTORY indices stay stable for tests): `start_game(chapter)` plays the transit unless `Dev.skip_transit` (`--skip-transit`, passed by `playtest.py`); chapter advance after results uses `start_game(next)`; interplanetary flag = planet changed. During transit the district is hidden and its WorldEnvironment released (`Arena.set_render_enabled(false)`). HUD shows a transit overlay (kind, FROM → TO, chapter, place, progress bar, skip prompt). SPACE/LMB/ENTER skips after 0.8 s; auto-arrival at 7.2 s (interplanetary) / 4.0 s (sub-orbital).
- **Consequences:** `playtest_campaign.json` verifies transit state, progress, skip input, world switching (arc9→kepler→vesta), sub-orbital transit, save/continue and ending.

### ADR-013: High-res Halo-like robots and futuristic weapons built from lofted primitives — 2026-12-20
- **Status:** accepted
- **Decision:** `tools/blender/hires.py` adds superellipse `loft`, parallel-transport `tube`, spherical `shell` patch, extruded `plate` (bevelled + subsurf + auto UVs) and ellipsoids, all smooth-shaded with PBR armor textures (`bot_armor_albedo/normal` tinted per role) and emissive accents. Bots are partially anthropomorphic (helmet + visor + cuirass + pauldrons + articulated legs with knee/ankle pivots), preserving `BotBase.PART_NAMES` plus new `Torso, FootL/R, Weapon, Cannon, Shield, Wing*`; animations are procedural part hierarchies (walk cycles with knee bend, head tracking, recoil spring, shield sway, blade/wing motion). Weapons got new receiver/shroud/coil/tank/bell/blade geometry (8k–25k tris) with the same `Muzzle`/`Pump` conventions. `tools/blender/preview.py` renders Cycles CPU studio previews into `dev/previews/`.
- **Consequences:** tri counts grow to 15k–60k per bot; GLB sizes 0.8–2.4 MB; validator errors 0 (tangent warnings remain for bevelled plates — Godot generates tangents on import).

### ADR-014: Fifth enemy archetype — WARDEN flying sentinel — 2026-12-20
- **Status:** accepted
- **Decision:** `Warden` (62 HP) hovers ~2.85 m with a spring-damped altitude override in `_steer`, orbits at ~11.5 m and fires 3-bolt salvos (9 dmg, 34 m/s); eye core ×1.6. It overrides `_physics_process` only for the idle/hover branch so inactive combat keeps it airborne. Added from chapter 3 onward (`campaign.gd` waves). `SquadDirector` routes it to the player's position like other rushers.

### ADR-015: Rigid-body props, physical debris, parry-blade setting — 2026-12-20
- **Status:** accepted
- **Decision:** `PhysicsProp` (RigidBody3D layer 8, group `blast_targets`/`physics_props`) scatter 34 scrap crates per world from `PHYS_PROPS`; `Blast.detonate` spawns up to `DEBRIS_CAP` short-lived debris chunks shaped by the blast (real collisions, re-pushed by later waves). `Weapons.trigger_parry_strike()` starts a 78 dmg / 3.4 m / 76° blade strike when `Player.try_parry()` fires with REAVER equipped and `Game.settings.parry_melee` (CONTROLS checkbox) enabled; kill style `PARRY KILL` + `REAVER KILL`.
- **Consequences:** `playtest_systems.json` covers setting on/off (`debug_alive`, `debug_bot_hp`), prop displacement after `debug_blast`, debris count, and WARDEN hover/kill.

### ADR-016: Weapon roster v2.1 — VULCAN + HAVOC replace Breacher / Lance / Tremor — 2026-12-20
- **Status:** accepted
- **Context:** feedback: part of the arsenal felt weak/unfun to use; REAVER (melee) and THUMPER (self-launch) were the most liked. Requirement: remove the weak weapons and replace them with more convenient, action-adding ones.
- **Decision:** 4 weapons: **1 VULCAN** (45-round plasma rifle; hold LMB = 13 rps hitscan pulses 15 dmg; RMB Overcharge Burst = 5 piercing shots × 26 dmg, 0.85 s cd) and **2 HAVOC** (6-round rapid rocket launcher, 0.5 s interval, 62 m/s rockets, 118 dmg / 8.8 m blast, RMB remote detonates in-flight rockets as AIRBURST), keeping **3 REAVER** and **4 THUMPER** (renumbered from 3/4/5; `weapon_5` removed). Breacher/Core Eject, Lance charge/zoom and Tremor were removed together with their models, `core_projectile.gd` and charge logic; `RocketProjectile` accepts a custom blast config and reports `age()` for airburst detection. New SFX: `vulcan_fire_1..3`, `vulcan_alt`, `havoc_fire`. `playtest_arsenal.json` rewritten around the new kit; `combat` scenario uses VULCAN.
- **Consequences:** simpler, punchier loadout (two bullet/rocket primaries + melee + mobility tool); HUD/controls/rebinding updated (`weapon_1..4`); update playtests that call `debug_weapon` (REAVER=2, THUMPER=3). Old `weapon_5` entries in existing `settings.cfg` files are ignored on load.

### ADR-017: Performance + lighting pass — merged world chunks, OBB colliders, light-leak fix — 2026-12-20
- **Status:** accepted
- **Context:** feedback: lighting unrealistically bright and FPS dropped. Root causes found: (1) `Arena.load_world()` never freed lights from the previous world, so omni lights accumulated across chapter transitions — scenes got progressively over-bright and GPU lighting cost grew; (2) ~850 separate meshes per world → 2500–4500 draw calls; (3) per-mesh trimesh colliders; (4) emissive/bloom/exposure values too high for the dark cyberpunk mood.
- **Decision:** Blender `merge_world_chunks()` applies modifiers and joins all static geometry into 8 region chunks (`Chunk_Plaza/ZoneSW/ZoneNE/City/Ground/Lamps/Walls/Skyline`) → 8 nodes / ~60 surfaces per world, with `Chunk_Ground`/`Chunk_Skyline` not casting shadows. Collision comes from `ArenaLayout.obstacles` OBB boxes + floor + perimeter walls (raised to 48 m, invisible, + ceiling) + platform decks + a cylinder for the central platform (`_build_layout_colliders`, ~100 box shapes). `Arena.load_world()` frees `_extra_lights` and rebuilds. Layout reduced to 12 lamps (max 2 shadowed) + 8 accent lights; gate lights dimmer. Lighting retuned: `AMBIENT_SOURCE_COLOR` with per-theme ambient/moon energies (≈1.5/0.8–1.2), ACES exposure 1.14, glow intensity 0.6/threshold 1.05/bloom 0.06, volumetric fog density 0.005 and darker albedo, lamp energies ×2.6, wall lights ×1.3, lower material emission strengths in worlds/weapons. Themes rewritten darker/more saturated (orig. sky ×~3.6 from first pass). Transit cutscene re-authored: ship no longer yaw-flipped 180° (it was flying backwards), gentler camera orbit/dolly, brighter ship key light, subtler ring and fewer stars.
- **Consequences:** campaign playtest draw calls 3641 → ~420, FPS 172 → ~188 avg (ai 279, showcase 330); no more light accumulation; consistent dark moody look in all 6 chapters and on the title screen.

### ADR-018: World-bounds safety for shockwave / slam chains — 2026-12-20
- **Status:** accepted
- **Context:** bug report: several ground slams in a row could occasionally launch the player out of the map.
- **Decision:** (1) perimeter wall colliders raised to 48 m + invisible ceiling collider at 49 m; (2) `Player._clamp_to_world()` runs every physics frame: clamps |x|,|z| to `half - 0.9` (zeroing outward velocity), caps y at 44 and teleports back to the chapter spawn if y < -3. Regression steps added to `tests/playtest_systems.json` (`debug_launch_player` 45,32,0 at the map edge and three slam + wave-jump chains toward the wall; asserts x ≤ 59.3, y ≤ 46, still PLAYING).
