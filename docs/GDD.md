# Game Design Document — OVERPRESSURE

- Version: 2.2 — 2026-12-21 (Production polish pass: PC-shooter settings, boss, elites, weather/hazards, modes, meta)

## 1. Pitch

A 6-chapter open-world campaign across three planets: every explosion is a physically modelled
expanding shockwave you can ride, you travel between worlds on an interplanetary frigate, drop
into neon industrial districts, and fight six kinds of coordinated robots (five archetypes + elite
variants + the final OVERPRESSURE CORE boss) with a plasma assault rifle, rapid rocket launcher,
plasma cleaver and kinetic shock launcher. Parry everything, bunny-hop, ground-slam and out-style
the rogue AI OVERPRESSURE from rank D to SSS. Beyond the campaign: Training Range, Endless mode
over the open city, New Game+, three difficulty levels and saved per-chapter bests.

### Campaign structure
- **ARC-9** (Earth orbital arcology): Ch1 DOCKLANDS // NIGHT RAIN (rain, zone archetype *stack*) →
  Ch2 FOUNDRY // MOLTEN (embers + ash, flame vents, zone *street*)
- **KEPLER-442b** (tidal ocean world): Ch3 TIDAL SHELF // GLASS REEF (spores, zone *arena*) →
  Ch4 DATA SPIRE // VIOLET GRID (violet motes, laser grid, elites debut, zone *vertical*)
- **VESTA-9** (ice moon / forge colony): Ch5 CRYO VAULT // WHITEOUT (snow, black ice grip 0.42,
  zone *street*) → Ch6 CORE // MELTDOWN (ash, elite-only waves, boss wave, zone *arena*)
- Each chapter = 3 waves in one zone of the planet's 120 × 120 m open district, voiced
  intro/outro + 18 unique wave lines + 9 reactive quips, theme/weather/hazard, save slot.
- **Open-world objective**: 3 orange broadcast relay pylons per district; shooting one down
  EMP-staggers nearby bots, heals 25 HP and awards RELAY DOWN style.
- Interplanetary transit cutscene between planets; sub-orbital dropship transit between chapters
  of the same planet; final chapter ends with the Overpressure Core boss fight and reactor blackout.

## 2. Pillars

1. **Explosions are physics, not triggers.** Blasts travel at 85 m/s, respect cover, reflect off
   the floor (Mach stem) and launch everyone — you included. Wave-jumping is a skill.
2. **Every attack can be answered.** Bolts, lunges, sapper fuses, Bulwark slams and the boss'
   laser sweep / shockwave rings can all be parried, dashed, jumped or ridden.
3. **Movement is the defence.** Fast momentum, two air dashes with i-frames, slide-hops,
   hold-Space bunny-hop and aerial ground slam keep you alive across open districts; throwable
   scrap crates, barrels and 3–4 map hazards make the environment part of the fight.
4. **Every world feels different.** Three planets with their own palettes, skylines, weather
   particles (rain, embers/ash, spores/motes, snow), sky shader (stars, moon, drift clouds),
   district archetypes, special hazards (flame vents, laser rows, ice), and enemy mixes.

## 3. Core loop

Read the district (zone archetype, gates, cover, relays, hazard timers) → pick range with
movement → burst / rocket / slash / thump → parry or dodge the answer → ride the blast to
reposition → keep the style rank alive across 3 waves, clear the chapter, fly to the next world,
break the Overpressure Core in three phases to finish the campaign. Then chase best scores,
Endless waves or NG+.

## 4. Controls

Keyboard + mouse and gamepad (Xbox layout), all rebindable in SETTINGS → CONTROLS:
WASD move, mouse aim, LMB fire, RMB alt-fire (Overcharge Burst / rocket remote detonate /
self-launch), Space jump (hold = bunny-hop, wave jump), Shift dash, Ctrl slide / air slam,
F parry (+ REAVER blade strike when `parry_melee` is on), R reload, 1–4 / Q / wheel weapons,
E interact, Esc pause. Gamepad: RT fire, LT alt-fire, A jump/bhop, B slide/slam, X reload,
Y parry, RB dash, LB / D-pad weapons, Start pause, right stick aim (deadzone 0.25).

**Shooter settings** (persisted in `user://settings.cfg`): mouse sensitivity 0.2–3.0×, FOV 80–120°,
invert Y, screen shake, FOV kick, slow-motion & hitstop toggle, difficulty (easy / normal / hard),
graphics quality/upscaler/render scale/MSAA/AA/SSAO/glow/fog/shadows/particles/vsync/FPS/fullscreen,
audio buses, key rebinding. Difficulty scales enemy HP (×0.82 / 1.0 / 1.22), damage taken
(×0.6 / 1.0 / 1.35) and enemy aggression (×0.8 / 1.0 / 1.15).

## 5. Systems

### 5.1 Player
- 100 HP. Ground speed 8.6 m/s, accel 95, friction 70 (both × `Arena.floor_grip`: 0.42 on Cryo
  ice), air accel 30 (cap 9.5), gravity 26, jump 9.6 m/s, coyote 0.12 s, jump buffer 0.12 s.
- Dash: speed 31 m/s for 0.16 s, 2 charges recharging 1.2 s each (×1.25 at rank S+), i-frames 0.17 s.
- Slide: 13 m/s boost, friction 12 (× grip), lowered capsule (0.95 m), slide-hop keeps momentum.
- Wave jump: within 0.24 s after an upward blast impulse, jump → +3.4 m/s extra (WAVE RIDER +70).
- Parry: 0.24 s window, 0.42 s cooldown, 3.1 m, front cone; heals 12; hitstop 55 ms + slow-mo 0.3 s
  at 0.35× (disabled by the slow-motion setting); successes trigger +180 style and OVERPRESSURE quips.
- Camera: FOV from settings (92° default), optional speed/dash FOV kick, zoom to base−34° (min 50°),
  trauma-based shake (off with SCREEN SHAKE), land dip, recoil.

### 5.2 Weapons
| Weapon | Mag / reload | Damage | Notes |
| --- | --- | --- | --- |
| 1 VULCAN plasma rifle | 45 / 1.35 s | 13 per pulse, ~12.8 rps hitscan (range 65 m, 1.3° spread) | hold LMB auto fire; RMB Overcharge Burst: spends 8 rounds → 5 piercing shots × 20 dmg (1.1 s cd) — burst/pierce tool, less ammo-efficient than base fire |
| 2 HAVOC rocket launcher | 6 / 1.35 s | blast power 21 r 8.8 dmg 118 | hold LMB streams 62 m/s rockets (0.5 s interval, shootable, rocket jumps ×0.24 self dmg); RMB remote detonate mid-air → AIRBURST |
| 3 REAVER plasma cleaver | melee (no ammo) | 3-hit combo 55 / 60 / 95, range 3.0–3.5 m, 55°/72° arcs | deflects enemy bolts; finisher launches bots; parry with REAVER + parry_melee adds a 48 dmg / 3.4 m / 76° parry slash |
| 4 THUMPER shock projector | 3 cells / 1.9 s regen | LMB blast power 22 r 6.0 dmg 38 | LMB applies heavy concussive STAGGER (1.2 s heavies, 0.85 s others; breaks Bulwark guard/volleys/stomps, interrupts Sappers); RMB self-launch: power 19.5 r 5.4, 12 dmg, 1.5 s cd, ZERO self-damage, launches the player; WAVE JUMP window |

Elite variants (`<kind>_elite`): gold-trimmed, 1.13× scale, 1.62× HP, 1.25× projectile damage,
Troopers 5-round bursts, Wardens 5-bolt salvos, Stingers 35% faster lunge recovery, +50% score.
The earlier Breacher / Lance / Tremor weapons were removed in v2.1 in favour of VULCAN + HAVOC.

Weak points: Trooper head ×2.0, Stinger head ×1.5, Sapper core ×1.4, Bulwark back core ×2.2,
Warden eye ×1.6 (front tower shield blocks weapon fire entirely; explosives ×1.15 on Bulwark).

### 5.3 Blast model (numbers in `scripts/systems/blast.gd`)
- Impulse = power · radial_falloff(d) along the radial direction, radial_falloff = (1−d/R)^1.35 / (1+0.05d).
- Ground reflection: if blast height above floor < 1.25 m, image source mirrored below the floor
  contributes 0.35 × power × radial_falloff(d_img) over R×1.08, biased upward.
- Occlusion: ray origin→target vs world; blocked ⇒ impulse ×0.2, damage ×0.25+0.75·los = 0.4.
- Damage = dmg · (1−d/R)^1.1 · occl.; same-team ×0.27–0.30 (player self), enemies take ×0.75–1.25
  by archetype (blast_resist: Bulwark 0.32 then ×1.15, Sapper 0.75 then ×1.25, Trooper 0.85, Stinger 0.9).
- Detonation sources: HAVOC rocket (power 21 r 8.8 dmg 118, airburst ×1.1), THUMPER blast (22 / 6.0 / 38),
  THUMPER launch (19.5 / 5.4 / 12, self ×0), ground slam (up to 60 / r ~7, self ×0), barrel (21 / 8.0 / 95),
  relay EMP (18 / 6.2 / 46 str 0), Sapper (20 / 6.8 / 56), Bulwark stomp (15 / 5.6 / 34),
  Bulwark death (16 / 6.5 / 0 — free wave jump), boss meltdown ring (26 / 9.5 / 12, team 1),
  bot death puff (7 / 3.0 / 0), boss death finale (34 / 16.0 / 0).
- Rocket jump at feet: Δv ≈ 9–10 m/s vertical, apex ≈ 2 m at standing chest height, self-damage ≈ 24 HP.

### 5.4 Style
Points: kill 100, elite 180, heavy 300, boss 800, parry 180, parry kill 140, wave rider 70,
airburst 90, relay 150, weak point 40, double/triple/multi 60/100/150, barrel kill 40,
wave clear 120, slam 60/aerial 90, blade 50, thump 35. Thresholds D 0, C 80, B 200, A 380,
S 620, SS 900, SSS 1250. Decay 34 pts/s after 2.6 s idle. Rank S+ → +25% dash recharge.

### 5.5 Enemies (`scripts/enemies/`)
Trooper 70 HP / 4.7 m/s; Stinger 55 HP / 8.4 m/s lunge 23 m/s; Sapper 42 HP / 6.6 m/s; Bulwark
420 HP / 3.3 m/s, Warden 62 HP hovering sentinel. HP scale +3% per flat wave; squad difficulty
= (0.86 + 0.035·flat wave) × difficulty aggression × NG+ (×1.12, HP ×1.25).
**OVERPRESSURE CORE** (ch6 wave 3 boss, 1500 HP, hovers above the reactor): phase 1 (100–66%)
regenerating 300-point energy shield (absorbs 75% damage, shatters after burst damage → 2.2 s
stagger + 10 s reboot), 5-bolt aimed fans, trooper/stinger summons; phase 2 (66–33%) adds a
telegraphed rotating triple laser sweep (jump to dodge) and elite summons; phase 3 (<33%)
meltdown: telegraphed radial shockwave rings (wave-jump them), rapid volleys, bulwark elites.
Boss HUD bar shows HP, phase and shield %. Destruction triggers the reactor blackout finale.

### 5.6 Waves & modes
- Campaign: 18 waves (3 per chapter) in `scripts/data/campaign.gd`; alive cap 8; spawn warnings
  0.85 s at the zone gates; intermission 4.5 s; +20 HP per clear. Ch1–3 teach archetypes (Warden
  debuts ch3); ch4 adds elite variants; ch5 combines elites with ice; ch6 wave 3 is the boss.
- **Endless**: procedural escalating waves across both districts/gates of the ARK-9 district
  (elites from wave 4, denser groups), +15 HP per clear, saved best wave/score.
- **Training Range**: quiet Docklands district with respawning dummies of every archetype; free
  aim/movement/parry practice.
- **New Game+**: unlocked after the campaign; all chapters replay with ×1.25 enemy HP, ×1.12
  aggression and tougher shield/elite pressure.
- **Bests**: per-chapter best score/rank/time/difficulty and endless best wave/score saved in
  `user://saves/bests.json`, shown on results and the title footer.

### 5.7 Chapter modifiers, weather & districts
- **Zone archetypes** (4): *stack* (Docklands: container cover cluster), *street* (Foundry, Cryo:
  8 m corridor walled by containers, staggered barriers, flank platforms), *arena* (Tidal Shelf,
  Core: open circular arena, cardinal containers, corner catwalks), *vertical* (Data Spire:
  catwalk chain 2.9 → 5.6 → 8.2 m + corner containers).
- **Weather** (particles follow the camera): rain (Ch1), embers + ash (Ch2), floating spores (Ch3),
  violet motes (Ch4), snow (Ch5), ash + embers (Ch6). Sky shader adds stars, moon disc/halo and
  drifting clouds per chapter; hologram billboards show the OVERPRESSURE taunt of the chapter.
- **Hazards**: Foundry **vents** (6 floor vents, 6.4 s cycle, 1.9 s telegraph ring, 0.85 s burn:
  20 dmg player / 30 dmg bots + updraft); Spire **laser rows** (3 rows, 5.6 s cycle, 0.9 s warning,
  0.28 s burn: 22 dmg unless jumped over); Cryo **black ice** (floor grip 0.42); Core palette
  desaturated/lifted toward crimson-slate for enemy/telegraph contrast + reactor blackout after
  the boss dies (ambient/fog/moon dimmed, lamps/wall/gate lights off).

## 6. Scope

- **In scope (done):** 6 chapters across 3 open districts, 4 weapons, 5 archetypes + elites +
  boss, parry/dash/slide/wave-jump/slam, style system, weather/hazards/relays/holograms, full
  UI (title/pause/results/transit/settings/how-to-play), Training Range, Endless, NG+, saved
  bests, keyboard+mouse+gamepad, 3 difficulties, procedural audio (75 SFX, 6 music loops, 41
  voice lines), Linux/Windows/Web exports.
- **Out of scope:** multiplayer, online leaderboards, level editor, extra languages.

## 7. Known limitations / next ideas

- Bot & weapon models are stylised hard-surface robots (script-built in Blender), not photoreal.
- City blocks mix 3–4 procedural window-grid facades per planet (8 facade palettes in total,
  with distinct window grids: ribbon, tall glass, punched, industrial) plus warehouse/industrial walls.
- Possible additions: accessibility options (colour-blind palettes, subtitles size), daily
  challenge seeds, weapon skins, replay recorder / photo mode.
