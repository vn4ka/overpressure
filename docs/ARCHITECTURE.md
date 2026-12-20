# Architecture

> Living document. Record *why* behind structure and systems; short ADRs go in `docs/DECISIONS.md`.

## Engine & version

Godot 4.8 stable (`/usr/bin/godot`), Forward+, GDScript only. Renderer: `forward_plus`.
Reference resolution 1920×1080, stretch `canvas_items` / `expand`, MSAA 2× (4× optional).

## Autoloads (`addons/devkit/`)

| Name | File | Responsibility |
| --- | --- | --- |
| `Audio` | `audio.gd` | Buses `Music/SFX/UI/Voice`, pooled one-shot SFX (`play_sfx`, `play_sfx_varied`, `play_ui`), crossfading music (`play_music`, `stop_music`), bus volume API. |
| `Game` | `game.gd` | Runtime input map (`ACTIONS`, `MOUSE_ACTIONS`), persistent settings (`user://settings.cfg`), JSON save slots (`user://saves/slot_N.json`). |
| `Dev` | `dev.gd` | CLI args, scripted playtest runner (`--playtest`), per-frame metrics, F3 overlay, F12 screenshots, `log_event()`. |

Order matters: `Audio` → `Game` → `Dev` (Game applies volumes to Audio; Dev uses Game's actions).

## Scene / script map (current starter)

```
scenes/main.tscn        Main (main.gd)
├── WorldEnvironment     ProceduralSky + tonemap + SSAO
├── Sun                  DirectionalLight3D (shadows)
├── Ground               StaticBody3D (BoxMesh 40×0.2×40 + BoxShape)
├── Props                crates instanced from res://assets/models/smoke/prop_crate.glb + body colliders
└── Player               CharacterBody3D (player.gd) + CapsuleShape + Visual + Camera3D (child)
```

Replace the starter scene with the real game scene once the GDD exists; keep the Dev hooks.

## Data flow & patterns

- Input: `Input.get_vector(...)` / `Input.is_action_*` with named actions only.
- Player controller (`scripts/player.gd`): screen-relative WASD, acceleration-based, gravity from
  `physics/3d/default_gravity`, jump, sprint; `get_state()` returns a snapshot for playtest checks.
- Gameplay events: `Dev.log_event("name", data)` → playtest report.
- Persistence: `Game.save_game(dict, slot)` / `Game.load_game(slot)`; settings via `Game.set_setting`.

## Asset pipeline

```
Blender 5.3 (MCP or headless scripts) → art/blender/<name>.blend  (source, .gdignore'd)
        └─ tools/blender/export_glb.py → assets/models/<category>/<name>.glb
                └─ tools/validate_glb.py (Khronos validator + trimesh stats + budgets)
                        └─ godot --import → .glb.import + .godot cache → scenes
Audio: tools/sfxgen/sfxgen.py → assets/audio/sfx/*.wav | tools/audio/tts.sh → assets/audio/voice/ | CC0 library
Fonts/textures: assets/fonts/, assets/textures/ (sources recorded in docs/ASSET_REGISTRY.md)
```

## Testing & verification

- Unit: `tests/test_*.gd` (RefCounted, `test_` methods), runner `tests/test_runner.tscn` (headless).
- Integration/visual: `tests/playtest_*.json` via `tools/playtest/playtest.py`; Dev autoload executes
  the steps inside the real window, captures screenshots and metrics (`report.json`, `metrics.json`,
  `run.log`).
- Health gate: `tools/kit/check.sh` (`--fast`, `--exports`).

## Builds

`export_presets.cfg` presets: `Linux` (x86_64, embedded pck), `Windows Desktop` (x86_64, embedded
pck, rcedit disabled), `Web` (no threads/extensions). `tools/export/export_all.sh` exports release
builds to `build/{linux,windows,web}/`. Excluded from builds: `tests/*, tools/*, docs/*, dev/*`.

## Performance budget

60+ FPS at 1080p on RTX 5060 Ti (target: avg ≥ 120 FPS, p95 frame ≤ 8.3 ms for the main scene
until content grows). Track draw calls & primitives in `metrics.json`; keep draw calls < 1500,
primitives < 1.5 M for the target scene.
