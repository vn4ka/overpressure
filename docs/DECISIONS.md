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


### ADR-019: Wave-voice mapping + announcer/OVERPRESSURE voice set (v2.2) — 2026-12-21
- **Status:** accepted
- **Context:** `GameFlow.start_wave` voiced `vo_wave_%d % clampi(flat_wave, 1, 10)`, so chapters 4–6 (flat waves 10–18) all played the legacy "Final wave" line; legacy lines said "operator" while the story says "runner"; only 2 tracks existed for 6 chapters.
- **Decision:** `Campaign.wave_voice(chapter_index, wave)` computes `vo_wave_%02d` from real per-chapter wave counts (18 distinct files); `make_voices.sh` regenerated neutral `vo_clear`/`vo_defeat`, 12 chapter intro/outro lines, 18 wave lines and 9 quips (`vo_q_parry/waverider/lowhp/bulwark/relay/slam/boss_intro/boss_phase/boss_dead`), all in OVERPRESSURE's "runner" voice. Legacy `vo_online/vo_victory/vo_wave_1..10` removed (stale `.import` deleted). `GameFlow._quip(key, min_interval)` throttles quips + subtitles; `_quip_force` for boss events. Unit test `test_audio.gd::test_wave_and_quip_voice_mapping` asserts 18 distinct files, uniqueness and quip files.
- **Consequences:** every wave has a matching voice line; `test_audio` requires all 41 voice lines.

### ADR-020: PC-shooter settings, gamepad, difficulty — 2026-12-21
- **Status:** accepted
- **Decision:** `Game.DEFAULT_SETTINGS` adds `mouse_sens` (0.2–3.0), `fov` (80–120), `invert_y`, `screen_shake`, `fov_kick`, `slowmo`, `difficulty` (easy/normal/hard); `load_settings()` clamps/sanitises. Helpers: `look_sensitivity()`, `view_fov()`, `difficulty()`, `diff_enemy_hp()` (0.82/1.0/1.22), `diff_player_damage()` (0.6/1.0/1.35), `diff_aggression()` (0.8/1.0/1.15). `Game._apply_joypad()` installs Xbox-style joypad buttons/triggers into the existing InputMap after rebinds (right stick aim read in `Player._process`). `Player` uses the new sensitivity/invert/base FOV (zoom = base−34°, kick optional), `add_trauma` respects screen shake, `take_damage` scales by difficulty; `GameFlow.slowmo/hitstop` respect the slow-mo toggle; spawned bots scale HP by difficulty (and NG+) and squad difficulty by aggression. `Hud` GRAPHICS has FOV/shake/FOV-kick/slow-mo rows; CONTROLS has difficulty/sensitivity/invert-Y rows + gamepad hint.
- **Consequences:** `test_game.gd` covers joypad bindings, sensitivity/FOV math and difficulty helpers. Settings are icon-checked in `features` and `title_ui` playtests.

### ADR-021: Settings overlay isolation + UI readability — 2026-12-21
- **Status:** accepted
- **Decision:** `Hud.open_settings()` snapshots visibility of title/pause/play/results/transit roots and hides them all; `close_settings()` restores the exact snapshot (play HUD no longer bleeds through, pause state preserved). Text readability: `COL_DIM` brightened to (0.70,0.75,0.83); bottom hint 17 px on a dark plate; dark plates behind subtitles, tips, results stats, title summary and the transit lower-third; results stats 26 px with 10 px line spacing; wave-break score/tip colors; `SCORE %d` (no zero padding); transit labels 21–26 px. Title simplified: DEPLOY/CONTINUE, NEW CAMPAIGN (when relevant), ENDLESS, TRAINING, HOW TO PLAY, SETTINGS, QUIT + 3-line summary; full controls/weapons/enemies/tips live in the new settings `guide` tab (HOW TO PLAY).
- **Consequences:** `features` checks `debug_play_visible/debug_title_visible/debug_transit_visible` false while settings are open and restored on close; `title_ui` clicks HOW TO PLAY/TRAINING/ENDLESS through real GUI events.

### ADR-022: Four district archetypes + open-world relay objectives — 2026-12-21
- **Status:** accepted
- **Decision:** `layout.py` `_zone_cover(cx, cz, theme, kind, zi, rng, out)` implements `stack`, `street` (container-walled corridor, offset setpiece), `arena` (open ring, corner catwalks, cardinal containers) and `vertical` (catwalk chain 2.9/5.6/8.2 m). Worlds assign `arc9=[stack,street]`, `kepler=[arena,vertical]`, `vesta=[street,arena]`; zones store `kind`, `setpiece_x/z/r`; `_zone_gates()` per kind; `build_arena.py` scales setpieces and accents to the setpiece transform. Each world places 3 `relays` on roads. `Relay` (`scripts/systems/relay.gd`, StaticBody layer 8, groups relays/shootable/blast_targets) has 90 HP, takes hitscan/blasts, explodes with an EMP blast (power 18 r 6.2 dmg 46) and calls `GameFlow.on_relay_destroyed`: +150 style, heal 25, 14 m bot stagger 1.6 s, relay quip, HUD `RELAYS n/3`.
- **Consequences:** `Arena._build_relays()` recreates relays on `load_world`; `test_campaign.gd` verifies archetypes/setpiece data/relays; `layout.py` validates all worlds with 0 problems; `systems` playtest destroys a relay and checks heal/counters.

### ADR-023: Weather, sky shader, hazards, ice physics, Core contrast — 2026-12-21
- **Status:** accepted
- **Decision:** `shaders/city_sky.gdshader` replaces the flat `ProceduralSkyMaterial` (per-chapter gradient, twinkling stars, moon disc + halo, drifting clouds); `Arena.apply_theme()` feeds it theme fields (sky_stars/sky_clouds/cloud_color) plus `weather`, `hazard`, `hazard_zone`, `grip`, `saturation`, `contrast`. Weather systems (`rain`, `embers`, `spores`, `motes`, `snow`, `ash`) follow the active camera (GPUParticles3D since ADR-030; scaled by particle density). Hazards (`Arena._set_hazard`): `vents` (6 floor vents, 6.4 s cycle, 1.9 s warning, 0.85 s burn 20 dmg player / 30 bots + updraft) and `lasers` (3 rows, 5.6 s cycle, 0.9 s warning, 0.28 s burn 22 dmg unless jumped above y 1.15). `Arena.floor_grip` static multiplies Player ground/slide friction (0.42 on Cryo). Chapter 6 theme retuned to desaturated crimson-slate (saturation 0.86, ambient (0.54,0.42,0.5), fog (0.12,0.05,0.065)). Hologram billboards (`scripts/arena/hologram.gd`) + orbiting street drones add city life; `Arena.set_meltdown_off(true)` dims ambient/fog/moon and kills lamps/wall/gate lights for the finale.
- **Consequences:** `features` checks weather/hazard/grip per chapter and screenshots Foundry embers, Spire laser rows and Core ash.

### ADR-024: Enemy evolution — elite variants + OVERPRESSURE CORE boss — 2026-12-21
- **Status:** accepted
- **Decision:** `BotFactory.create()` accepts `<kind>_elite` (sets `BotBase.elite` before `_ready`: ×1.62 HP, ×1.5 score, gold emissive material tint, 1.13× model scale, ×1.25 projectile damage, longer/faster bursts; Trooper 5-bolt, Warden 5-bolt, Stinger 0.65× recovery). Campaign ch4–ch6 wave tables reworked with elites (ch4 first elites, ch5 ice + elites, ch6 elite waves) and ch6 wave3 = `[{"t":0, "overpressure_core": 1}]`. `OverpressureCore` (`bot_overpressure.gd`) hovers above the reactor at 5.4 m orbit, builds procedural core/cage/rings/shield/laser visuals, uses shield absorption (×0.25 dmg, shield 300, stagger 2.2 s on break, 10/8/6.5 s reboot), aimed 5/7/9-bolt fans, add summons (2/3/4; elite pools from phase 2), rotating triple laser sweep (telegraph 0.95 s, burn 0.42 s, 24 dmg, jumpable), and phase-3 meltdown shockwave rings (Blast power 26 r 9.5 dmg 12 team 1, wave-jumpable) with a floor telegraph ring. `GameFlow`: boss banner, boss music (`boss_loop.ogg`), `on_boss_phase`, `on_boss_shield_broken`, `on_boss_defeated` (reactor blackout, slow-mo, purges adds, boss-dead quip), `Hud.update_boss` (name/HP/phase+shield text), debug `debug_boss_hp/shield`.
- **Consequences:** `waves` playtest runs wave 18 → boss spawns/hover shield → force clear → CORE PURGED ending; `test_campaign` enforces elites from ch4 and boss final wave.

### ADR-025: Tutorial tips, Training Range, Endless, NG+, bests — 2026-12-21
- **Status:** accepted
- **Decision:** `Campaign.TIPS` + `GameFlow._tip/ _tip_cd` show one-shot contextual HUD tips (`Hud.tip`, cyan strip on dark plate): first spawn of each archetype, relay/modifier reminders at 9 s. `start_training()` runs a quiet Docklands district with 6 dummies + respawning extras (`TRAINING_KINDS`, max 4 alive, every 2.4 s), free-roam HUD label. `start_endless()` runs procedural escalating waves across ALL district gates (`_endless_wave_events` 2–4 groups, elites from wave 4), +15 HP/wave, results save endless best. `start_ng_plus()` replays the campaign with ×1.25 enemy HP/×1.12 aggression (`Game.unlock_ng_plus()` at ending, title shows NEW GAME+). `Game.record_best/get_best` persist per-chapter (higher score wins) and endless (higher wave, then score) records in `user://saves/bests.json`, displayed on results ("★ NEW BEST") and title footer; `clear_save` no longer touches bests. `GameFlow._restart` respects modes. Title buttons wired via `menu_action` (`endless`, `training`).
- **Consequences:** unit test `test_bests_and_ng_plus_meta`; `title_ui` clicks TRAINING and ENDLESS and checks mode; `get_state()` exposes `mode`, `ng_plus`, `best_chapter`, `best_endless`.

### ADR-026: Balance pass v2.2 — 2026-12-21
- **Status:** accepted
- **Decision:** VULCAN damage 15→13, interval 0.075→0.078, range 75→65; Overcharge cost 5→8 rounds, damage 26→20, cooldown 0.85→1.1 s (piercing burst, now less ammo-efficient than base fire: 12.5 vs 13 dmg/round); HUD alt-ready requires 8 rounds. REAVER parry strike 78→48 dmg (no longer one-shots Trooper/Warden). THUMPER LMB power 16.5→22, radius 5.5→6.0, damage 44→38 + explicit concussive stagger (1.2 s heavies / 0.85 s others, cancels windups; boss immune; `parry` style "GUARD BROKEN" on heavies). THUMPER RMB launch damage 22→12, radius 6.4→5.4, cooldown 0.7→1.5 s (mobility utility vs HAVOC's damaging rocket jump). HAVOC unchanged.
- **Consequences:** `arsenal` expects 37 rounds after Overcharge; `systems` verifies parry slash leaves a Trooper at 22 HP (instead of one-shot) then kills it; playtests `combat/arsenal/features` still pass.

### ADR-027: Per-planet + boss music loops loudness-normalized — 2026-12-21
- **Status:** accepted
- **Decision:** `tools/audio/synth_audio.py` gains `_combat_track()` (parametric seamless loop: kick/snare/hat, 16th bass, arp lead, circular reverb, optional double kick) and `_loudness_norm()` (pyloudnorm → −16 LUFS, cap ≤ 0.82 peak, writer `normalize=False`). New loops: `combat_arc9` (132 BPM D minor), `combat_kepler` (124 BPM A minor bell arp), `combat_vesta` (138 BPM C minor saw), `boss_loop` (164 BPM E minor double-kick); `combat_loop` retuned through the same normaliser. `GameFlow._start_chapter_run` picks `combat_<planet>.ogg` (fallback `combat_loop.ogg`); boss wave switches to `boss_loop.ogg`. `measure.py --target -16` reports OK for all 6 loops (−16.0 LUFS, ≤ −7.1 dBTP).
- **Consequences:** `test_audio.REQUIRED_MUSIC` includes the four new tracks.

### ADR-028: Transit cutscene fixes — analytic planet noise, banded ring, ship framing — 2026-12-21
- **Status:** accepted
- **Context:** planet disc had a vertical seam + rectangular discontinuity and the ring rendered as a flat grey strip over the planet; ship was cropped at the left and too dark; transit text was dim over bright backgrounds.
- **Decision:** `planet.gdshader` now derives the surface normal from world position minus the planet centre and uses smooth analytic sine-warped noise (`wave/fbm/ridged` with fixed rotation functions) instead of cell-hash noise — removes the seam/rectangle artifact entirely (confirmed by transit screenshots). `planet_ring.gdshader` draws banded translucent rings (with Cassini-like gaps) on a single depth-tested quad scaled 2.42 planet radii, tilted −63°/17°. Planet stays fully in frame (`ps 40→60`, `pz −380→−235`); ship framing moved camera to a tighter centre-left chase (radius 84→58, height 15→7.5) and added dedicated ship key/fill omni lights; HUD transit block sits on an opaque 74% dark panel. Space sky/stars/warp streaks unchanged.
- **Consequences:** `campaign` screenshots show full planet + ring + lit frigate + readable text; `measure.py` and FPS unaffected.

### ADR-029: Cleanup + honest docs — 2026-12-21
- **Status:** accepted
- **Decision:** removed leftover Breacher/Lance/Tremor viewmodel textures (`assets/models/weapons/`), their preview renders (`dev/previews/`), stale `.blend1` backups and `__pycache__` from tracking (added to `.gitignore`), stale `.import` files of deleted voices; removed legacy "operator" voice lines; GDD/ROADMAP/ARCHITECTURE/PLAYTEST/ASSET_REGISTRY/TOOLKIT/ART_BIBLE/README/AGENTS.md synced with the actual v2.2 content (no more "one arena / 3 weapons / 4 bots / 10 waves / Out of scope: save games / controller").


### ADR-030: Relay shadow cost + weather on GPU particles — 2026-12-21
- **Status:** accepted
- **Context:** v2.2 playtests showed draw calls jumping from ~425–620 to ~1000–1800. Bisecting with a scene draw-call probe showed 3 relay pylons cost ~520 draw calls: their 24 decorative meshes cast shadows and were rendered once per shadow pass (2 shadowed omni lamps × 6 cube faces + 2 sun splits + main).
- **Decision:** `Relay._ready()` sets `cast_shadow = OFF` on all relay meshes (cosmetic props). Weather particles use GPUParticles3D + ParticleProcessMaterial + billboard/velocity-aligned QuadMesh (1 draw call per emitter, 30 fixed fps, density-scaled, AABB 90 m). `Arena.debug_draw_calls()` retained for quick regression probes.
- Also added 4 procedural facade palettes (`arc9_glass`, `arc9_steel`, `kepler_coral`, `vesta_frost` with 6×12 / 10×8 / 12×6 / 6×10 window grids) and assigned 4 / 3 / 3 facades per world; worlds rebuilt.
- **Consequences:** gameplay draw calls back to ≈ 430–650 (combat 446, showcase lower than before), title orbit ≈ 700–900; FPS unchanged 155–330.