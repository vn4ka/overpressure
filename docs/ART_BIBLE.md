# Art Bible — <GAME TITLE>

> Status: **template.** Fill in before producing real art; update budgets here and use them in
> `tools/validate_glb.py --max-tris`.

## 1. Style statement

- Style: <e.g. stylised low-poly / semi-realistic / painterly>
- One-line rule: "<e.g. chunky shapes, 3-colour materials, no tiny details; readable at 15 m>"
- Shading: <flat / toon / PBR-lite / realistic>; renderer: Forward+.

## 2. Visual references & mood board

Store concept art in `art/concepts/`. List files here.

## 3. Palette

| Role | Colour (hex) | Usage |
| --- | --- | --- |
| Primary | | |
| Secondary | | |
| Accent / interactable | | |
| Danger | | |
| Background / fog | | |

## 4. Scale & camera

- 1 unit = 1 m. Player height 1.8 m, door 2.1 m, crate 1 m.
- Camera: <type, FOV, distance, height>. Readability distance: <N> m.

## 5. Technical budgets

| Asset class | Tris (LOD0) | Materials | Texture res | Notes |
| --- | --- | --- | --- | --- |
| Standard prop | ≤ 5 000 | 1–2 | 1k | generated kit pieces ≤ 2k |
| Hero prop / weapon | ≤ 20 000 | ≤ 3 | 2k | |
| Character | ≤ 30 000 | ≤ 3 | 2k | |
| Environment module | ≤ 2 000 | 1 | 1k | tiling textures allowed |
| VFX | ≤ 500 / emitter | additive or unlit | 512 | |

Silhouette test: every asset must read at 256 px. No 4k textures. Collision separate from render mesh.

## 6. Lighting

- Setup: <sun + sky / baked / mixed>. Shadow budget: <one directional shadow + N lights>.
- Post: <tonemap, SSAO, glow>, fog colour = palette background.

## 7. UI

- Fonts: `<family>` (OFL, `assets/fonts/`) — headings / body / numbers. Minimum body size 16 px at 1080p.
- Layout: 1920×1080 reference, 16:9, safe margins 5 %.

## 8. Sources allowed

Original Blender work, procedural generation, CC0 (Kenney, Poly Haven, …), OFL fonts, local TTS.
Record every external asset in `docs/ASSET_REGISTRY.md`.
