# Toolkit inventory — everything installed for game development on this machine

Last verified: 2026-12-20. If a command is missing, check here first, then re-install from the
notes in each section.

## 1. Engine & 3D

| Tool | Version | Where | Notes |
| --- | --- | --- | --- |
| Godot | 4.8 stable (Forward+, GDScript) | `/usr/bin/godot` | Arch package, **not** the Mono build → GDScript only (no C#; `dotnet` is not installed). |
| Godot export templates | 4.8.stable: Linux x86_64 (debug+release), Windows x86_64 (debug+release + console wrappers), Web nothreads (debug+release), `version.txt` | `~/.local/share/godot/export_templates/4.8.stable/` | Needed by `--export-release`; presets `Linux`, `Windows Desktop`, `Web` in `export_presets.cfg`. Other targets (ARM, macOS, Android, threaded Web) are in the official `.tpz` if ever needed (`https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz`). |
| Blender | 5.3.1 | `/usr/bin/blender` | Headless scripts + GUI. |
| MCP for Blender | 2.6.7 (addon 2.9, protocol 22) | OpenCode MCP `blender` → `uvx --python 3.11 mcp-for-blender` | Addon file `~/.config/blender/5.3/scripts/addons/mcp_for_blender_addon.py` (renamed to avoid a name clash with a system pip package). Auto-starts socket server on `127.0.0.1:9876` when Blender opens. Poly Haven enabled. |
| glTF validator | 2.0.0-dev.3.10 | `~/.local/bin/gltf_validator` | Khronos official; used by `tools/validate_glb.py`. |
| trimesh / pygltflib | 5.2.5 / 1.16.5 | `~/.local/share/game-dev/venv` | glb stats, bounds, node/material counts. |

Blender MCP tools available to the agent (via `tools.blender.*`): `execute_blender_code`,
`look` (viewport/camera/multi-angle screenshots), `get_scene_info`, `search_assets`/`import_asset`
(Poly Haven CC0 — enabled; Sketchfab/Poly Pizza need free API keys), `generate_3d` /
`generate_image` / `generate_video` / `generate_gaussian_world` (need API keys or paid Premium —
off), `get_addon_status`, `disable_telemetry`, `record_trajectory_feedback`.

## 2. Machine

- CPU: AMD Ryzen 7 9800X3D (8 cores / 16 threads) · RAM 30 GiB · Disk ~540 GiB free.
- GPU: NVIDIA RTX 5060 Ti 16 GiB (CUDA at `/opt/cuda/bin`, `nvidia-smi` works) + iGPU.
- Desktop: Hyprland (Wayland) + XWayland (`DISPLAY=:0`, `WAYLAND_DISPLAY=wayland-1`).
  ⚠️ Hyprland tiles the Godot window during playtests → screenshots may be portrait. Add a float
  rule (`windowrulev2 = float, class:^(Godot)$` or similar) if exact 16:9 captures matter.
- No passwordless `sudo`: system packages (e.g. `godot-mono`, extra CLI tools) need the user.

## 3. Visual capture, input injection, recording

| Tool | Use |
| --- | --- |
| `grim` | Screenshot of the Wayland desktop/output. |
| `wf-recorder` | Screen recording to webm/mp4 (great for recording human playtests). |
| `ydotool` (+ `ydotoold` running) / `wtype` | Synthetic keyboard/mouse input for the real desktop (outside Godot's own input injection). |
| `magick` (ImageMagick 7) | Image convert/resize/inspect/montage. |
| `ffmpeg` / `ffprobe` | Video/audio convert, frame extraction, loudness (`ebur128`), ogg/opus/mp3 encoding. |
| `obs` | OBS Studio (GUI recording/streaming). |
| In-game `Dev` autoload | F3 overlay, F12 screenshot, scripted playtests with screenshots + metrics (`get_viewport().get_texture().get_image()`). |

## 4. Audio toolchain

| Tool | Where | Notes |
| --- | --- | --- |
| Procedural SFX generator | `tools/sfxgen/sfxgen.py` (project) | 16 original sounds (UI, coin, jump, footstep, hit, hurt, explosion, laser, powerup, pickup, checkpoint, denied…); numpy/scipy synthesis, −3 dBFS peaks. Extend with new functions. |
| Piper TTS (offline neural) | `~/.local/bin/piper` (uv tool `piper-tts` 1.9.2) + wrapper `tools/audio/tts.sh` | Voices in `~/.local/share/piper-voices/`: `en_US-lessac-high`, `en_US-ryan-high`, `ru_RU-dmitri-medium`, `ru_RU-irina-medium` (more: `python -m piper_tts.download_voices <name>`). |
| Loudness meter | `tools/audio/measure.py` | EBU R128 integrated LUFS + true peak via ffmpeg; `--target -16` style checks. Short SFX (<400 ms) report −70 LUFS due to gating — check their peaks instead. |
| fluidsynth + FluidR3_GM.sf2 | `/usr/bin/fluidsynth`, `/usr/share/soundfonts/` | GM MIDI rendering if MIDI-based music is wanted. |
| Python audio libs | system python & dev venv | numpy 2.5, scipy, soundfile, librosa, pyloudnorm; ffmpeg does format conversion. |
| CC0 audio packs (Kenney) | `~/.local/share/game-assets/cc0/kenney/` | interface-sounds, ui-audio, rpg-audio, impact-sounds, sci-fi-sounds, digital-audio, music-jingles, voiceover-pack (+ license files). |
| Format guidance | — | SFX: WAV 16-bit 44.1 kHz mono (Godot imports WAV; enable loop in import settings or use OGG for loops). Music: OGG Vorbis (loops, ~−16 LUFS). Voice: WAV or OGG (~−18 LUFS). |

No local AI **music** generator and no AI **voice cloning** — for music use CC0/midi/fluidsynth/
procedural synthesis or ask the user about paid services (Suno/Udio/ElevenLabs etc.).

## 5. Global asset library (outside the repo)

```
~/.local/share/game-assets/
├── cc0/kenney/<pack>/…            # Kenney packs, CC0 1.0, each with its License.txt
├── cc0/kenney/manifest.json       # source page, license, sha256, file count, size per pack
└── fonts/google/<family>/…        # Inter, JetBrains Mono, Bebas Neue, Press Start 2P, Oswald, Rubik (OFL 1.1 + OFL.txt)
```

Kenney packs fetched: audio — `interface-sounds`, `ui-audio`, `rpg-audio`, `impact-sounds`,
`sci-fi-sounds`, `digital-audio`, `music-jingles`, `voiceover-pack`; UI/2D — `input-prompts`,
`particle-pack`, `cursor-pack`, `kenney-fonts`; 3D kits — `space-kit`, `platformer-kit`, `castle-kit`,
`nature-kit`, `tower-defense-kit`, `mini-characters-1`, `blocky-characters`, `animated-characters-1`,
`animated-characters-2`, `blaster-kit`, `city-kit-suburban`, `city-kit-commercial`,
`fantasy-town-kit`, `graveyard-kit`, `prototype-kit`, `furniture-kit`, `survival-kit`, `pirate-kit`,
`racing-kit`, `food-kit`, `mini-arena`, `holiday-kit`.

Copy what you use into `assets/` and register it in `docs/ASSET_REGISTRY.md`.
Re-fetch/extend: the downloader used signed links from each Kenney asset page
(`https://kenney.nl/download-link/<hex of "assets/<slug>">` with browser User-Agent + cookies);
see git history of this doc if it needs recreating. Other CC0 sources: Poly Haven (via Blender MCP,
no key), OpenGameArt (check each license), Quaternius.

## 6. Python environments

- **System** `python3` 3.14: numpy, scipy, soundfile, librosa, pillow, opencv, scikit-image, torch,
  diffusers, transformers, pygame, PyOpenGL (plus everything the desktop uses — don't `pip install`
  into it).
- **Game-dev venv** `~/.local/share/game-dev/venv/bin/python` (3.12, managed by uv): trimesh,
  pygltflib, pyloudnorm, gdtoolkit (`gdlint`, `gdformat`), numpy, scipy, soundfile, pillow.
  Add packages: `uv pip install --python ~/.local/share/game-dev/venv/bin/python <pkg>`.
- uv/uvx 0.13.1 at `~/.local/bin/`.

## 7. Project template & scripts

- `~/.local/share/game-dev/godot-starter/` — pristine copy of the generic starter project (no `.git`,
  no `.godot`, no build/dev artifacts). OVERPRESSURE itself lives in `~/claude/gameds4.1flash1214`.
- `~/.local/share/game-dev/new-godot-project.sh <dir> ["Game Name"]` — copies the template, renames
  the project, `git init` + LFS initial commit.
- `~/.local/bin/git-lfs` 3.8.1 (`git lfs install` done; binary assets tracked via `.gitattributes`).
- OVERPRESSURE GPU path: Vulkan 1.4 (driver 620.85), RTX 5060 Ti (Blackwell sm_120); compute shaders in `shaders/`, `scripts/systems/gpu_swarm.gd`, `scripts/fx/gpu_fx.gd`.
- OVERPRESSURE high-res modeling: `tools/blender/hires.py` (superellipse lofts, parallel-transport tubes, spherical shells, bevelled plates, subsurf, auto UVs) and `tools/blender/preview.py` (Cycles CPU studio previews into `dev/previews/`).
- OVERPRESSURE generators: `tools/textures/gen_textures.py`, `tools/audio/synth_audio.py`
  (`--only name1,name2`), `tools/audio/make_voices.sh`, `tools/blender/{layout.py,build_arena.py,
  build_weapons.py,build_bots.py,build_ship.py,build_props.py,build_world_kit.py}` (run with `blender --background --python …`).

## 8. Agent-side capabilities (OpenCode)

- `tools.blender.*` — live Blender control (see §1).
- `generate_image` — text/image-to-image model (concepts, textures, UI, skyboxes, decals);
  `generate_video` — slow/expensive, only on request. Both are for when the user asks for an
  image/video or approves using them.
- `webfetch` / `websearch` — docs (Godot/Blender APIs), CC0 assets, references.
- Subagents, background shells, automations (scheduled checks) — for long builds/renders/tests.
- Remember: files are the memory. Update `docs/` after every session.

## 9. Not available (needs the user / money / sudo)

- C# in Godot (`godot-mono` + .NET SDK) — only if a project needs C#; system install via sudo.
- Unity / Unreal editors (Unity Hub exists, no editor installed, needs account/licence).
- Paid AI 3D generators (Tripo, Meshy, Hunyuan3D, Hyper3D Rodin, World Labs) — API keys or
  MCP Premium credits. Poly Haven is free and enabled.
- Sketchfab / Poly Pizza — free API keys from their sites (user action), then tick in the Blender
  add-on sidebar (`N → MCP for Blender`).
- AI music generation / voice cloning services.
- human ears, hands-on playtesting and taste.


## v2.2 tooling notes

- `tools/audio/synth_audio.py`: `_combat_track(name, bpm, bars, bass_pat, arp_notes, seed, lead_from, double_kick, bright, arp_gain, lead_wave)` generates seamless combat loops; `_loudness_norm()` normalises stereo loops to −16 LUFS with a ≤0.82 sample-peak ceiling (`write_stereo_wav(..., normalize=False)`). Run `--only combat_arc9,combat_kepler,combat_vesta,boss_loop` to regenerate the v2.2 tracks. Verify with `python3 tools/audio/measure.py assets/audio/music/*.ogg --target -16`.
- `tools/audio/make_voices.sh`: generates 41 lines (intro/outro, `vo_wave_01..18`, `vo_q_*` quips, clear/defeat) with Piper TTS + radio FX; no legacy "operator"/`vo_wave_1..10` files.
- `tools/blender/layout.py`: `_zone_cover(cx, cz, theme, kind, zi, rng, out)` (stack/street/arena/vertical), `_zone_gates(..., kind)`, 3 relays per world, setpiece transforms in `zones[]`; prints per-world validation (must be 0 problems) then emits `scripts/data/layout_data.gd`. Rebuild worlds with `blender --background --python tools/blender/build_arena.py`.
- Playtests: `tests/playtest_{features,title_ui,systems}.json` extended for settings isolation, HOW TO PLAY, Training/Endless, weather/hazard/grip debug calls, relay destruction and the 48 dmg parry slash; `waves` covers the boss wave & ending.
- `dev/previews/` keeps renders of shipped models only (removed Breacher/Lance/Tremor previews); `.blend1` backup files and `__pycache__` are git-ignored.

## v3.0 tooling notes

- Procedural worlds: `tools/blender/build_world_kit.py` → `assets/models/worlds/kit_{arc9,kepler,vesta}.glb` (~29–30 single-mesh modules each, 6–8k tris per kit); `scripts/world/world_gen.gd` generates layouts per seed/chapter; `Arena` instances them via one MultiMesh per module. Rebuild kits with `blender --background --python tools/blender/build_world_kit.py`, then `godot --headless --path . --import`.
- Bots: `tools/blender/build_bots.py` now calls `merge_rig_parts()` (join decorative meshes per pivot empty, normalise UV layers, drop unused material slots) and `fix_glb_texcoord()` (patches a Blender exporter `texCoord: -1` variant on sapper.glb in the GLB JSON). All 5 bot GLBs validate with 0 errors.
- Audio: `synth_audio.py` grew to 87 SFX (`explosion_large`, `pressure_ready`, `pressure_vent`, `wave_parry`, `disarm`, `tether`, `relay_overload`, `tide`, `squall_thunder`, `whiteout`, `bulwark_shield_break`, `spawn_warn`); `test_audio.gd` recursively checks script-referenced SFX.
- Playtests: 12 scenarios — base gate `combat arsenal waves features title_ui campaign systems hud mechanics worldgen`, `--full` adds `ai showcase`. `worldgen` uses `start_game(chapter, false, seed)` for deterministic worlds, `debug_nature_force`, `debug_water_y`, `debug_fog_density`, `debug_place_player_near_core/relay`, `debug_collect_core`, `debug_endless_switch`, `debug_*_has_seed`, `debug_weather_matches_world`.
- Draw-call probes: `GameFlow.debug_draw_calls()` (RenderingServer total draws) and `debug_draw_stats()` (kit MultiMeshes/surfaces + dynamic node counts).
