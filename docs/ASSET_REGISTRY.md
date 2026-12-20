# Asset Registry

Every external asset used in the project must be listed here **before** it ships:
source URL, author, license, date, where it is used. Original/procedural assets are listed too
(license = "Original"). Allowed licenses: CC0 1.0, OFL 1.1 (fonts), Original.

## Global libraries on this machine (not shipped until copied into the project)

| Library | Location | License | Notes |
| --- | --- | --- | --- |
| Kenney packs (audio, UI, fonts, 3D kits) | `~/.local/share/game-assets/cc0/kenney/` | CC0 1.0 | see `manifest.json` there (source URL, sha256, license file per pack) |
| Google Fonts (Inter, JetBrains Mono, Bebas Neue, Press Start 2P, Oswald, Rubik) | `~/.local/share/game-assets/fonts/google/` | OFL 1.1 | `OFL.txt` next to each family |
| Poly Haven (HDRI/textures/models) via Blender MCP `search_assets`/`import_asset` | online | CC0 1.0 | attribution embedded by add-on as custom properties |
| Piper TTS voices | `~/.local/share/piper-voices/` | model cards (MIT-style / CC) — check per voice | generated speech is usable; note voice in registry |

## Assets used in this project

| Asset (path in repo) | Type | Source / URL | Author | License | Date added | Used in |
| --- | --- | --- | --- | --- | --- | --- |
| `assets/models/smoke/prop_crate.glb` | model | Original — `tools/blender/make_smoke_crate.py` | project | Original | starter | smoke scene |
| `assets/audio/sfx/*.wav` (16 files) | sfx | Original — `tools/sfxgen/sfxgen.py` | project | Original | starter | starter kit |

## Credits text (for the game's credits screen)

Draft: list CC-BY-style attributions if any are ever added (CC0/OFL do not require attribution,
but crediting Kenney / Poly Haven / font authors is polite and appreciated).
