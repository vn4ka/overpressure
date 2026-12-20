# Godot Starter — agent-ready 3D game template

A production-oriented starting point for building a 3D game with an AI agent:

- **Godot 4.8** project (Forward+), demo scene `scenes/main.tscn` (player capsule + crates imported
  from Blender via glTF).
- **devkit autoloads** (`addons/devkit/`): `Audio` (buses, pooled SFX, music crossfade), `Game`
  (runtime input map, settings, JSON saves), `Dev` (F3 debug overlay, F12 screenshots, scripted
  playtest runner with metrics).
- **Scripted playtests** (`tools/playtest/playtest.py`): drives the real game window, presses keys,
  checks node properties, saves screenshots + `report.json` + `metrics.json`.
- **Asset pipeline**: Blender scripts (`tools/blender/`) → `.glb` → `tools/validate_glb.py`
  (Khronos validator + budgets), procedural SFX generator (`tools/sfxgen/`), local TTS
  (`tools/audio/tts.sh`), loudness meter (`tools/audio/measure.py`).
- **Export presets** for Linux, Windows Desktop and Web (`export_presets.cfg`), `tools/export/export_all.sh`.
- **Docs templates** in `docs/` (GDD, art bible, architecture, asset registry, roadmap, decisions,
  playtest log, toolkit inventory) and **`AGENTS.md`** with conventions and commands.

## Quick start

```bash
godot --path .                      # run the demo
tools/kit/check.sh                  # unit tests + GLB validation + smoke playtest
tools/kit/check.sh --exports        # + export Linux/Windows/Web builds into build/
```

First read `AGENTS.md`, then `docs/TOOLKIT.md` (everything installed on this machine) and fill in
`docs/GDD.md` + `docs/ART_BIBLE.md` before building the real game.
