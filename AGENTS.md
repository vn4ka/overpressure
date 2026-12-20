# AGENTS.md — working agreement for AI agents in this repository

This is a **Godot 4.8 (Forward+) 3D game project** built with an agent-first pipeline:
Blender (MCP) for 3D authoring → glTF → Godot, scripted playtests for visual verification,
and a local CC0/offline asset toolchain. Read this file first, then `docs/GDD.md` (once
filled in) and `docs/ARCHITECTURE.md`.

## Golden rules

1. **Verify with evidence.** Never claim a feature works without a passing unit test and/or a
   playtest (`tools/playtest/playtest.py`) whose screenshots you actually looked at.
2. **Small steps, always green.** Keep `tools/kit/check.sh --fast` green; commit per milestone.
3. **Everything in files.** Decisions → `docs/DECISIONS.md`; design → `docs/GDD.md`; assets →
   `docs/ASSET_REGISTRY.md`; roadmap → `docs/ROADMAP.md`. Future sessions only know what is written.
4. **Legal hygiene.** Only original, procedurally generated, CC0, or OFL assets. Record every
   external asset (source URL, author, license, date) in `docs/ASSET_REGISTRY.md`. Never rip assets
   from commercial games.
5. **Ask before spending money** (AI 3D generators, cloud renders, paid APIs) and before adding
   anything that needs `sudo` (not available).

## Commands

| Task | Command |
| --- | --- |
| Run the game | `godot --path .` (or open `project.godot` in the editor) |
| Unit tests (headless) | `godot --headless --path . res://tests/test_runner.tscn` |
| Full check | `tools/kit/check.sh` (`--fast` skips playtest, `--exports` adds builds) |
| Scripted playtest | `python3 tools/playtest/playtest.py --scenario tests/playtest_smoke.json --out dev/playtests/smoke` |
| Re-import assets | `godot --headless --path . --import --quit` |
| Export builds | `tools/export/export_all.sh [Linux] ["Windows Desktop"] [Web]` → `build/` |
| Blender: build smoke crate | `blender --background --python tools/blender/make_smoke_crate.py -- --blend art/blender/smoke/prop_crate.blend --glb assets/models/smoke/prop_crate.glb` |
| Blender: export any .blend | `blender --background art/blender/x.blend --python tools/blender/export_glb.py -- --out assets/models/x.glb [--collection NAME] [--selected]` |
| Validate a .glb | `~/.local/share/game-dev/venv/bin/python tools/validate_glb.py assets/models/... --max-tris 5000` |
| Generate SFX | `python3 tools/sfxgen/sfxgen.py --out assets/audio/sfx` (`--list`, `--only coin,jump`) |
| TTS voice line | `tools/audio/tts.sh "Text here." assets/audio/voice/vo_x.wav en_US-lessac-high` |
| Loudness check | `python3 tools/audio/measure.py FILE... --target -16` |
| GDScript lint/format | `~/.local/share/game-dev/venv/bin/gdlint scripts/`, `.../gdformat scripts/` |

Playtest hotkeys while running: **F3** debug overlay, **F12** screenshot (`dev/screenshots/`).

## Repository layout

```
project.godot, export_presets.cfg, icon.svg
addons/devkit/       Audio, Game, Dev autoloads (devkit — keep engine-agnostic to the game)
scenes/              .tscn scenes (main.tscn is the current entry point)
scripts/             gameplay scripts (GDScript, one class per file)
assets/models/       exported .glb only (Godot imports these)
assets/audio/        sfx/ (wav one-shots), music/ (ogg loops), voice/ (wav lines)
assets/textures/     png/jpg/ktx2, assets/fonts/, assets/ui/
art/                 Blender sources (.blend), concepts, raw art — .gdignore'd, not imported
tools/               blender/, playtest/, sfxgen/, audio/, kit/, export/, validate_glb.py
tests/               test_*.gd (unit), test_runner.tscn, playtest_*.json (scenarios)
docs/                GDD, ART_BIBLE, ARCHITECTURE, ASSET_REGISTRY, ROADMAP, DECISIONS, PLAYTEST, TOOLKIT
dev/                 local artifacts (ignored by git, .gdignore'd): playtests/, screenshots/
build/               exported builds (ignored by git, .gdignore'd)
```

Folders with a `.gdignore` file are invisible to Godot: `art/`, `dev/`, `build/`.

Never put `.blend` files under `assets/` — Godot would try to import them. `art/` has `.gdignore`.

## GDScript conventions

- Godot 4.8, GDScript only (no C# toolchain on this machine — `godot-mono` is not installed).
- Tabs for indentation, `snake_case` files/functions/vars, `PascalCase` classes (`class_name`),
  `SCREAMING_SNAKE_CASE` constants, leading `_` for private members.
- Static types everywhere practical (`var x: float`, `-> void`, typed arrays). Avoid untyped `Variant`
  unless intentional.
- Prefer signals (past tense names: `health_changed`) and composition over deep inheritance.
- No gameplay logic in autoloads beyond infrastructure. Autoloads: `Audio`, `Game`, `Dev`
  (order matters: Audio → Game → Dev).
- Input: use named actions only (`move_forward`, `jump`, `interact`, `attack`, `pause`,
  `debug_overlay`, `screenshot`, …) defined in `addons/devkit/game.gd`. Never hardcode raw keys
  in gameplay code.
- Use `Dev.log_event("name", {...})` for notable gameplay events; they end up in playtest reports.
- Every new gameplay rule needs a unit test in `tests/` or a `check` step in a playtest scenario.
- Before finishing a task run `tools/kit/check.sh --fast`, and for anything visual run the
  playtest and **view the screenshots** (`dev/playtests/.../*.png`).

## Asset conventions

- Metric units: **1 Godot unit = 1 metre**. glTF is +Y up, forward −Z. Blender sources stay Z-up.
- Model origin = base centre on the ground (z=0 in Blender, y=0 in Godot). Centre XZ.
- Naming: `prop_<name>.glb`, `env_<name>.glb`, `char_<name>.glb`, `wpn_<name>.glb`,
  `veh_<name>.glb`, `fx_<name>.glb`; `sfx_<name>.wav`, `mus_<name>.ogg`, `vo_<speaker>_<line>.wav`;
  textures `<name>_<albedo|normal|rough|metal|ao|emissive>.png`.
- Budgets (defaults, override per project in `docs/ART_BIBLE.md`): standard prop ≤ 5k tris,
  hero asset ≤ 20k, environment kit piece ≤ 2k; textures 1k (props) / 2k (hero, env); no 4k.
- Every imported model must pass `tools/validate_glb.py` (0 validator errors, on ground, centered XZ).
- Collision: simple primitives or `-col` meshes in Godot; never use render meshes as colliders when
  a box/capsule will do.
- Audio levels: SFX true peak ≤ −1 dBTP (generated kit is −3 dBFS); music ≈ −16 LUFS integrated
  (ambient/menu −18); voice ≈ −18 LUFS, TP ≤ −1.5 dBTP. `tools/audio/measure.py` checks this.
- Audio buses: `Music`, `SFX`, `UI`, `Voice` (created by the `Audio` autoload; never add raw players
  outside it unless positional 3D players are needed — those use bus `SFX`).

## Playtests

Scenario JSON format is documented at the top of `addons/devkit/dev.gd`. Keep scenarios in
`tests/playtest_*.json` small and deterministic; outputs land in `dev/playtests/<name>/`
(`report.json`, `metrics.json`, `run.log`, `*.png`). `report.ok` must be true, no `SCRIPT ERROR`
lines in `run.log`, and the screenshots must actually look right. Performance budget: keep
average FPS ≥ 60 on the RTX 5060 Ti at 1080p for the target scene; watch `p95_frame_ms`.

## Machine cheat sheet

- Godot 4.8 (`/usr/bin/godot`), export templates installed (Linux, Windows, Web presets ready).
- Blender 5.3 + MCP for Blender (`tools.blender.*` in OpenCode; Poly Haven enabled; addon starts
  the socket server on `127.0.0.1:9876` when Blender opens; scripts in `tools/blender/`).
- Python tooling venv: `~/.local/share/game-dev/venv/bin/python` (trimesh, pygltflib, pyloudnorm,
  gdtoolkit, numpy, scipy, soundfile, pillow); `gltf_validator` and `git-lfs` in `~/.local/bin`.
- Global asset library (not in repo): `~/.local/share/game-assets/` — Kenney CC0 packs + manifest,
  Google OFL fonts. Piper TTS voices: `~/.local/share/piper-voices/`.
- Full inventory and how to extend it: `docs/TOOLKIT.md`.
- I (the agent) cannot hear audio or feel game feel: rely on `measure.py`, numeric checks and
  the human's playtest notes.
