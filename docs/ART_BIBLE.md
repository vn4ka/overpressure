# Art Bible — OVERPRESSURE

## 1. Style statement

Dark industrial / military hard-surface at night. Chunky readable silhouettes, worn painted steel
with rust streaks and hazard stripes, cold blue moonlight + warm sodium lamps + cyan tech accents.
"Shockwave orange" (explosions, rank S, teammates' warnings) is reserved for heat and action.

- Shading: PBR-lite (albedo + normal maps, metallic/roughness scalars), Forward+ with ACES,
  SSAO, glow and volumetric fog. MSAA 4× + FXAA.

## 2. Palette

| Role | Colour (approx) | Usage |
| --- | --- | --- |
| Night ambient | `#0c1224` → `#3a4660` sky, blue-grey fog | sky, moon light |
| Sodium lamp | `#ff943f` | arena lamps, gate glow, HUD accent |
| Teal tech | `#39d5ff` | wall strips, VULCAN energy cells/beams, THUMPER emitter, shield, friendly (parried) bolts, HUD cyan |
| Shockwave | `#ff9c47` → white-hot `#fff0d6` | explosion shell, fire flash, embers |
| Enemy emissive | `#ff2a0d` / `#ff7410` | visors, cores, bolts, sapper beacon |
| Hazard | `#d19a14` + near-black | stripes on barriers, gates, catwalk edges, barrels |
| Container paint | rust orange `#85200e`, teal `#123b40` | cover readability |
| HUD text | `#ebf0f7`, dim `#949fba` | Bebas Neue / JetBrains Mono / Inter |

## 3. Scale & camera

- 1 unit = 1 m. Player eye 1.62 m; Trooper 1.85 m; Stinger ≈ 1.0 m tall / 1.8 m long; Sapper 0.93 m
  hovering sphere; Bulwark 2.6 m + 1.8 m tower shield. Playable district 120 × 120 m inside 8.2 m walls
  (v3.0 procedural: 2 × 28 m zones, 8 gates each, 3 relays, 2 data cores).
- First-person camera FOV 92° (58° scoped), near 0.03, far 260.

## 4. Technical budgets (actuals)

| Asset class | Tris | Materials | Notes |
| --- | --- | --- | --- |
| Viewmodels | 8k–19k | PBR armor textures + emissive accents | VULCAN 15k, HAVOC 14.5k, REAVER 8.3k, THUMPER 18.6k |
| Trooper / Stinger / Sapper / Bulwark | 1.8k / 1.6k / 2.0k / 2.3k | 5–8 | parts animated by script |
| Barrel | 1.4k | 4 (2 textured) | |
| Arena | 8.7k total, 175 meshes | 12 (14 embedded textures) | 1k–2k textures, tileable |
| FX | quads + 16–40 particle bursts | additive billboards | 6 sprites + 1 decal |

## 5. Lighting

Moon directional (0.85, cool blue, 2-split shadows) + 2 shadowed / 2 unshadowed warm omni corner
masts + 4 cool wall lights (no shadows) + gate alert lights + per-shot/explosion flash omnis.

## 6. UI

- **Bebas Neue** for big titles/numbers/rank, **JetBrains Mono** for labels and stats, **Inter** body.
- Left-top wave/hostiles/score; right-top style rank + tier bar + popup feed; bottom-left health
  bar + dash pips + parry status; bottom-right weapon, ammo pips / charge bar; center crosshair
  with dynamic spread + hit markers; red vignette shader for damage / low health.
- Title: orbiting live-arena camera, huge wordmark, orange rule, controls, pulsing "CLICK TO DEPLOY".

## 7. Sources allowed

Original Blender scripts, procedural textures/audio, Piper TTS, OFL fonts. See `ASSET_REGISTRY.md`.


## 8. v2.2 additions

- **Sky & weather**: each chapter has a custom sky (gradient, stars, moon + halo, cloud noise) and
  camera-following particles — rain streaks (ARC-9 docks), orange embers + grey ash (Foundry),
  teal floating spores (Tidal Shelf), violet data motes (Data Spire), white snow (Cryo Vault),
  ash + embers under a desaturated crimson-slate sky (Core; saturation 0.86 for clearer enemy
  silhouettes and orange/cyan telegraphs).
- **Hazards**: Foundry vents glow orange on the floor (idle ember → pulsing warning ring → white-orange
  burn flash); Spire laser rows are thin red-magenta lines above a soft floor strip that slam bright
  white-pink when firing; Cryo Vault reads cold with blue-white lamps and slippery ice.
- **Elites**: same silhouettes + gold emissive trim, 1.13× scale — read instantly as "dangerous".
- **Overpressure Core**: dark armour cage around a white-orange reactor sphere, three counter-rotating
  orange rings, a translucent cyan shield bubble (bright when full, flickers when weak), red floor
  telegraph decal and rotating white-hot laser lines.
- **Holograms & street life**: floating additive billboards with orange Bebas headline
  ("DOCKLANDS NODE 01 // ALL RUNNERS WILL BE ARCHIVED", per-chapter taunts), mono sub-line and a
  spinning ring emblem; small cyan/amber/red patrol drones orbit the roads.
- **UI**: dark translucent plates behind all readable text; cyan tip strip; red boss bar with phase /
  shield text; accent-coloured relay counter; transit lower-third panel with chapter/planet info.

## 9. v3.0 additions — "ПОТОК" kinetic HUD & modular worlds

- **Kinetic HUD**: right-column event feed cards (orange bar + Bebas headline + mono sub-line,
  slide-in with back-ease overshoot, ×N merge, row re-flow), giant rank letter + 12-segment tier
  bar with threshold ticks and rank-up/streak burst, ghost HP bar with segment separators and
  low-HP edge vignette, boss bar with phase ticks + 5-segment shield burst, relay icons that fly
  apart on destruction, top-centre nav ticks, sliding weapon panel with popping ammo counter and
  running Overcharge stripe, nature indicator (orange while active), cyan RUN SEED lines on
  title/pause/results. `hud_motion` full/subtle/off and `hud_scale` 0.8–1.3.
- **Planet kits**: ARC-9 = full port floor + concrete/asphalt, 4 lit-window facade palettes, edge
  canals (deep teal water), hazard-striped bridge slabs, orange orbital-elevator spire; KEPLER =
  circular atoll islands with dark cliff sides, teal-blue sea, glassy slabs/bridges and ramps,
  cyan/teal crystal clusters + two huge sky rings; VESTA = thick blue-ice plates over a dark
  abyss with orange/violet glowing rifts, metal auto-bridge decks, a dark roofed hall, orange
  reactor towers. Skyline towers ring every generated district from outside the walls.
- **Nature**: Kepler tide (teal water plane rising around atolls, surge shell), ARC-9 squall
  (amber-teal lightning telegraph ring + white-blue strike flash), VESTA whiteout (fog ×2.5,
  pale blue horizon).
- **Data cores**: bright cyan sphere in two tilted white-cyan rings on the world's POI (overpass
  deck / atoll island / rift edge) with a soft cyan light.
- **Relays** (orange orb + ring pylon), **Overload pickup/zone** (ring marker + pulsing zone),
  **disarm debris** (gold scrap chunk + sparks), **tether line** (cyan additive line).
- **Bots**: meshes are merged per animated pivot (same silhouettes/materials; 2–3.5× fewer
  draw calls) — gold elite trim still applied per surface.

