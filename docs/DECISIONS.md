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
