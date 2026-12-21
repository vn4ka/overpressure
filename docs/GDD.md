# Game Design Document — OVERPRESSURE

- Version: 2.1 — 2026-12-20 (Three Worlds campaign)

## 1. Pitch

A 6-chapter open-world campaign across three planets: every explosion is a physically modelled
expanding shockwave you can ride, you travel between worlds on an interplanetary frigate, drop
into neon industrial districts, and fight five kinds of coordinated Halo-like robots with a
plasma assault rifle, rapid rocket launcher, plasma cleaver and kinetic shock launcher. Parry everything,
bunny-hop, ground-slam and out-style the rogue AI OVERPRESSURE from rank D to SSS.

### Campaign structure
- **ARC-9** (Earth orbital arcology): Ch1 DOCKLANDS // NIGHT RAIN → Ch2 FOUNDRY // MOLTEN
- **KEPLER-442b** (tidal ocean world): Ch3 TIDAL SHELF // GLASS REEF → Ch4 DATA SPIRE // VIOLET GRID
- **VESTA-9** (ice moon / forge colony): Ch5 CRYO VAULT // WHITEOUT → Ch6 CORE // MELTDOWN
- Each chapter = 3 waves in that zone of the planet's open district (120 × 120 m, freely
  traversable city with roads, buildings, skyline), voiced intro/outro, theme change, save slot.
- Interplanetary transit cutscene between planets; sub-orbital dropship transit between chapters
  of the same planet.

## 2. Pillars

1. **Explosions are physics, not triggers.** Blasts travel at 85 m/s, respect cover, reflect off
   the floor (Mach stem) and launch everyone — you included. Wave-jumping is a skill.
2. **Every attack can be answered.** Bolts, lunges, sapper fuses and Bulwark slams can all be
   parried for health, slow-mo and style.
3. **Movement is the defence.** Fast momentum, two air dashes with i-frames, slide-hops, hold-Space bunny-hop and aerial ground slam keep you alive across open districts; bots lead their shots and punish standing still.
4. **Every world feels different.** Three planets with their own palettes, skylines, zones, set pieces and enemy mixes (WARDEN sentinels join from Kepler onward).

## 3. Core loop

Read the zone (gates, cover, barrels, catwalks, set piece) → pick range with movement → burst /
charge / rocket / slash / thump → parry or dodge the answer → ride the blast to reposition → keep
the style rank alive across 3 waves, clear the chapter, fly to the next world. Purge the Vesta-9
core to finish the campaign.

## 4. Controls

See README table: WASD + mouse, LMB fire (VULCAN auto, HAVOC rapid rockets, REAVER combo,
THUMPER blast), RMB alt-fire (Overcharge Burst / remote-detonate airburst / self-launch),
Space jump (hold = bunny-hop, wave jump), Shift dash, Ctrl slide / air ground slam, F parry
(with REAVER + parry_melee setting also a blade strike), R reload, 1–4/Q weapons, Esc pause.

## 5. Systems

### 5.1 Player
- 100 HP. Ground speed 8.6 m/s, accel 95, friction 70, air accel 30 (cap 9.5), gravity 26,
  jump 9.6 m/s, coyote 0.12 s, jump buffer 0.12 s, variable jump.
- Dash: speed 31 m/s for 0.16 s, 2 charges recharging 1.2 s each (×1.25 at rank S+), i-frames 0.17 s.
- Slide: 13 m/s boost, friction 12, lowered capsule (0.95 m), slide-hop keeps momentum.
- Wave jump: within 0.24 s after an upward blast impulse, jump → +3.4 m/s extra (WAVE RIDER +70).
- Parry: 0.24 s window, 0.42 s cooldown, 3.1 m, front cone; heals 12; hitstop 55 ms + slow-mo 0.3 s
  at 0.35×; successes trigger +180 style.

### 5.2 Weapons
| Weapon | Mag / reload | Damage | Notes |
| --- | --- | --- | --- |
| 1 VULCAN plasma rifle | 45 / 1.35 s | 15 per pulse, 13 rps hitscan (range 75 m, 1.3° spread) | hold LMB auto fire; RMB Overcharge Burst: 5 rounds → 5 piercing shots × 26 dmg (0.85 s cd) |
| 2 HAVOC rocket launcher | 6 / 1.35 s | blast power 21 r 8.8 dmg 118 | hold LMB streams 62 m/s rockets (0.5 s interval, shootable, rocket jumps ×0.24 self dmg); RMB remote detonate mid-air → AIRBURST |
| 3 REAVER plasma cleaver | melee (no ammo) | 3-hit combo 55 / 60 / 95, range 3.0–3.5 m, 55°/72° arcs | deflects enemy bolts; finisher launches bots; parry with REAVER + parry_melee setting adds a 78 dmg / 3.4 m / 76° parry slash |
| 4 THUMPER shock projector | 3 cells / 1.9 s regen | LMB blast power 16.5 r 5.5 dmg 44 | RMB self-launch: power 19.5 r 6.4, 22 dmg to enemies, ZERO self-damage, launches the player; WAVE JUMP window |
The earlier Breacher / Lance / Tremor weapons (shotgun + core eject, charge railgun, slow rocket launcher) were removed in v2.1 in favour of VULCAN + HAVOC.

Weak points: Trooper head ×2.0, Stinger head ×1.5, Sapper core ×1.4, Bulwark back core ×2.2
(front tower shield blocks weapon fire entirely; explosives ×1.15 on Bulwark).

### 5.3 Blast model (numbers in `scripts/systems/blast.gd`)
- Impulse = power · radial_falloff(d) along the radial direction, radial_falloff = (1−d/R)^1.35 / (1+0.05d).
- Ground reflection: if blast height above floor < 1.25 m, image source mirrored below the floor
  contributes 0.35 × power × radial_falloff(d_img) over R×1.08, biased upward.
- Occlusion: ray origin→target vs world; blocked ⇒ impulse ×0.2, damage ×0.25+0.75·los = 0.4.
- Damage = dmg · (1−d/R)^1.1 · occl.; same-team ×0.27–0.30 (player self), enemies take ×0.75–1.25
  by archetype (blast_resist: Bulwark 0.32 then ×1.15, Sapper 0.75 then ×1.25, Trooper 0.85, Stinger 0.9).
- Detonation sources: HAVOC rocket (power 21 r 8.8 dmg 118, airburst ×1.1), THUMPER blast (16.5 / 5.5 / 44), THUMPER launch (19.5 / 6.4 / 22, self ×0), ground slam (up to 60 / r ~7, self ×0), barrel (21 / 8.0 / 95),
  Sapper (20 / 6.8 / 56), Bulwark stomp (15 / 5.6 / 34), Bulwark death (16 / 6.5 / 0 — free wave jump),
  bot death puff (7 / 3.0 / 0).
- Rocket jump at feet: Δv ≈ 9–10 m/s vertical, apex ≈ 2 m at standing chest height, higher when
  blast is closer/lower; self-damage ≈ 24 HP.

### 5.4 Style
Points: kill 100, heavy 300, parry 180, parry kill 140, wave rider 70, airburst 90, weak point 40,
double/triple/multi 60/100/150, barrel kill 40, wave clear 120. Thresholds D 0, C 80, B 200, A 380,
S 620, SS 900, SSS 1250. Decay 34 pts/s after 2.6 s idle. Rank S+ → +25% dash recharge.

### 5.5 Enemies (see README for full behaviour, numbers in scripts/enemies/bot_*.gd)
Trooper 70 HP / 4.7 m/s; Stinger 55 HP / 8.4 m/s lunge 23 m/s; Sapper 42 HP / 6.6 m/s; Bulwark
420 HP / 3.3 m/s (HP scale +3% per wave). Difficulty = 0.86 + 0.04·wave (fire cooldown divisor).

### 5.6 Waves (timelines in `game_flow.gd` WAVES)
1: 3 trooper · 2: 3+2+1 · 3: 2T2S, 2 sapper, 1T2S · 4: Bulwark + 2T, 2S, 2 sapper · 5: 4T, 3S, 2 sapper, T+S ·
6: Bulwark, 3T, 3S, 2 sapper, T · 7: 3T2S, 3 sapper, Bulwark, 2S, T · 8: 2 Bulwark, 3T, 3 sapper, 2S, T ·
9: 4T2S, Bulwark, 3 sapper, 3S, T · 10: 2 Bulwark, 3T, 3S, 4 sapper, 2T, 2S.
Alive cap 8, spawn warnings 0.85 s at gates (flash + light), intermission 4.5 s, +20 HP per clear.

## 6. Scope

- **In scope (done):** one arena, 3 weapons, 4 bots, 10 waves, parry, dash, slide, wave-jump,
  style system, full UI flow (title/pause/defeat/victory), procedural audio + announcer, exports.
- **Out of scope:** multiplayer, meta-progression, controller support, save games, level editor.

## 7. Known limitations / next ideas

- Bot & weapon models are stylised hard-surface robots (script-built in Blender), not photoreal.
- One arena; more arenas would be new layouts in `tools/blender/layout.py`.
- Possible additions: grapple/coil alt-melee, endless mode, leaderboard, accessibility options.
