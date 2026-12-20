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

### ADR-003: Playtests drive the real window, artifacts in `dev/playtests/` — 2026-12-20
- **Status:** accepted
- **Context:** screenshots must reflect real rendering (headless gives no image), and checks must be
  deterministic and scriptable by an agent.
- **Decision:** JSON scenarios executed by the `Dev` autoload inside a normal (windowed) run;
  external `tools/playtest/playtest.py` adds log scanning and exit codes.
- **Consequences:** needs a display session; on Hyprland the game window may be tiled (portrait
  screenshots) — set a float window rule for `godot` if exact 16:9 shots matter.
