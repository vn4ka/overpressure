# Playtest Log

Scripted runs live in `dev/playtests/<name>/` (ignored by git): `report.json`, `metrics.json`,
`run.log`, `*.png`.

## Commands

```bash
tools/kit/check.sh --full          # unit tests + GLB validation + all 12 playtests
python3 tools/playtest/playtest.py --scenario tests/playtest_arsenal.json --out dev/playtests/arsenal
godot --path .                     # human play: F3 overlay, F12 screenshot
wf-recorder -g "$(slurp)" -f dev/screenshots/session.webm   # record a human session (Hyprland)
```

## Log

| Date | Scenario | Result | Notes |
| --- | --- | --- | --- |
| 2026-12-20 | unit tests (33) | PASS | blast maths incl. rocket-jump apex window, nav grid, style, audio kit, Dev/Game autoloads |
| 2026-12-20 | `combat` | PASS | start → trooper spawn → aim → shotgun blast (1 hit = 108 dmg ≥ 70 HP) → kill, ammo 7/8, style C |
| 2026-12-20 | `arsenal` | PASS | 77 steps: TREMOR rocket jump (WAVE RIDER, apex ≈ 3.9 m), parry reflects bolt (+180 style, 1 parry), charged LANCE vs Bulwark shield (blocked, 0 kills, shield FX), barrel chain kills trooper, shotgun airburst detonates own rocket (AIRBURST +90), dash+slide travel 12 m |
| 2026-12-20 | `waves` | PASS | wave 1 spawns 3 troopers from gates after intermission; 3 kills → wave cleared (+20 HP, intermission); wave 4 spawns Bulwark; wave 10 fast-forwarded → cleared → VICTORY screen (SSS rank) |
| 2026-12-20 | `ai` | PASS | stationary player is killed by wave-1 troopers (bolts + lead + tokens) within ~9 s; a Stinger rush deals 18 dmg in 2.4 s |
| 2026-12-20 | `showcase` | PASS | title screen, 6-bot gallery (2 Troopers, 2 Stingers, Sapper, Bulwark), unfreeze → bots engage (player at 23 HP, sapper detonates) — screenshots reviewed |
| 2026-12-20 | exported Linux build + `combat` | PASS | 187 FPS avg, screenshots identical to editor run |
| 2026-12-20 | `features` (v1.1) | PASS | bhop on held jump (2 hops, 18 m in 2.3 s), aerial ground slam kills a frozen Sapper (+90 AERIAL SLAM, no self damage), REAVER 2-hit combo kills a Trooper, THUMPER RMB self-launch: hp stays 100, y > 1 m, WAVE RIDER +70; settings tabs screenshots reviewed (GPU line: RTX 5060 Ti, 8192 compute embers) |
| 2026-12-20 | `title_ui` (v1.1.1 fix) | PASS | real LMB clicks through Input.parse_input_event: SETTINGS button opens the menu and stays on TITLE (no accidental deploy), DEPLOY button starts the game, empty-space click deploys, pause → settings → close keeps pause state |

## Metrics snapshot (1280×720-class window, RTX 5060 Ti, Forward+)

| Scenario | Frames | Avg FPS | p95 frame | Draw calls avg |
| --- | --- | --- | --- | --- |
| combat | ~200 | ~150 | 5.5 ms | 425 |
| arsenal | ~1480 | ~184 | 5.4 ms | 490 |
| waves | ~2280 | ~189 | 5.0 ms | 516 |
| ai | ~5050 | ~319 | 5.0 ms | 524 |
| showcase | ~1650 | ~272 | 5.0 ms | 619 |

The 150 ms max spike in every run is the first rendered frame (texture/asset upload).

## Feedback template (human, 5–10 minutes)

1. Movement feel: speed, dash, slide, rocket-jump accessibility.
2. Weapon feel and balance: which weapon carried, which felt weak; ammo/reload pacing.
3. Bot behaviour: did Troopers flank/juke, did Stingers/Sappers/Bulwark feel fair and readable?
4. Explosion readability: shockwave visibility, damage feedback, wave-jump timing.
5. Audio mix: SFX dominance, music level, announcer clarity.
6. Bugs / softlocks; difficulty curve per wave; one thing to change next.

## v2.0 verification log (2026-12-20)

| Date | Scenario / artifact | Result | Notes |
| --- | --- | --- | --- |
| 2026-12-20 | `campaign` | PASS | start ch1 (Docklands) → `debug_begin_transit 3` → state TRANSIT, HUD overlay visible, interplanetary warp/planet approach screenshots reviewed (frigate, ringed Kepler-442b, starfield, warp streaks) → SPACE skips → chapter 3 on `kepler` world / TIDAL SHELF, crystal setpiece + pearl skyline screenshot → clear 3 waves (Wardens included) → results screen with next chapter info → save chapter 4 → Enter → sub-orbital transit → DATA SPIRE → title shows `CONTINUE · CH.04` → Kepler→Vesta transit → chapter 5 CRYO VAULT → final wave (18) → CORE PURGED ending, save cleared |
| 2026-12-20 | `systems` | PASS | REAVER + parry: normal parry kills 70 HP Trooper via 78 dmg blade strike; with `parry_melee=false` same parry leaves Trooper at 70 HP; `debug_blast` throws a rigid-body scrap prop (>0.6 m) and spawns ≥3 physical debris chunks; WARDEN hovers ≥2 m and takes shotgun damage |
| 2026-12-20 | `waves` (updated) | PASS | chapter-local waves (3 per chapter, 18 flat), ch2 Foundry, ch6 Core final wave → ending (`campaign_finished`) |
| 2026-12-20 | `features` / `title_ui` / `combat` / `arsenal` / `ai` / `showcase` | PASS | re-run on the open-world build (`showcase` gallery shows Troopers, Stinger, Sapper, Bulwark, GPU embers and the new Breacher viewmodel) |
| 2026-12-20 | `tools/kit/check.sh --full --exports` | PASS | 47 unit tests, 15 GLBs, 9 playtests, Linux/Windows/Web exports (Linux 201 MB, Windows 228 MB, Web 78 MB) |
| 2026-12-20 | exported Linux build + `campaign` | PASS | 104 steps, 13 screenshots, 7/7 checks, 172 FPS avg, 0 script errors — transit shaders, planet, worlds, bots and campaign run in the release binary |

## v2.1 verification log — feedback pass (2026-12-20)

| Date | Scenario / artifact | Result | Notes |
| --- | --- | --- | --- |
| 2026-12-20 | `arsenal` (rewritten for VULCAN + HAVOC) | PASS | VULCAN auto fire kills Trooper; Overcharge Burst spends 5 rounds and kills; HAVOC rocket jump → WAVE RIDER + self-damage > 30 HP left; remote detonate → AIRBURST; barrel chain kill; dash + slide travel check |
| 2026-12-20 | `combat` (VULCAN) | PASS | hold-to-fire kills Trooper, ammo ≤ 42 |
| 2026-12-20 | `systems` (+ bounds regression) | PASS | parry/blade on-off, rigid prop + debris, WARDEN, plus launch (45, 32, 0) at the map edge and 3 slam + wave-jump chains into the wall: player stays at x ≤ 59.3, y ≤ 46, still PLAYING |
| 2026-12-20 | `campaign` / `waves` / `features` / `title_ui` / `ai` / `showcase` | PASS | all 9 playtests green; screenshots reviewed for all 6 chapters (Docklands warm night, Tidal Shelf teal crystals, Cryo Vault icy blue, Core crimson reactor), transit shots (ship nose-forward, ringed planet), title screen, VULCAN/HAVOC/REAVER/THUMPER viewmodels |
| 2026-12-20 | performance / lighting | PASS | draw calls in gameplay ~400–850 (was 2500–4500), campaign avg ~188 FPS (was 172), showcase ~330 FPS; root cause of over-bright scenes fixed (old world lights were never freed across `load_world`) |
| 2026-12-20 | `tools/kit/check.sh --full --exports` | PASS | 47 unit tests, 14 GLBs, 9 playtests, Linux/Windows/Web exports |


## v2.2 verification log — production polish pass (2026-12-21)

| Date | Scenario / artifact | Result | Notes |
| --- | --- | --- | --- |
| 2026-12-21 | unit tests (52) | PASS | + voice mapping (18 unique wave lines + quips), joypad bindings, shooter settings/difficulty helpers, bests/NG+ meta, chapter modifiers/weather/zone archetypes/relays/elites/boss |
| 2026-12-21 | `title_ui` (extended) | PASS | real clicks: SETTINGS, HOW TO PLAY guide, TRAINING (mode=training, state=PLAYING), ENDLESS (mode=endless), DEPLOY/empty-click, pause+settings; screenshots 00_title, 01_settings_via_real_click, 02b_how_to_play, 02c_training_range, 02d_endless_wave, 03_pause_settings reviewed |
| 2026-12-21 | `features` (extended) | PASS | bhop, slam, REAVER, THUMPER launch (hp 100, y>1, wave rider); settings open hides play HUD and restores it; HOW TO PLAY tab; weather/hazard/grip checks per chapter (ch1 rain, ch2 vents+embers, ch4 lasers+motes, ch5 snow+grip 0.42, ch6 ash); screenshots 11_chapter4_spire_lasers, 12_chapter6_core_ash reviewed |
| 2026-12-21 | `waves` | PASS | wave 18 = OVERPRESSURE CORE boss (alive enemies `["overpressure_core"]`, boss bar `PHASE 1 / 3 · SHIELD 100%`), force clear → reactor blackout, boss-dead quip, CORE PURGED ending, best saved, NG+ unlocked, save cleared |
| 2026-12-21 | `systems` (updated) | PASS | parry + REAVER blade = 48 dmg (Trooper 70 → 22 HP, alive), parry_melee=false leaves 70 HP; relay destruction: relays 3 → 2, hp 50 → 75, relays_destroyed=1; prop throw + debris, WARDEN, bounds chains |
| 2026-12-21 | `arsenal` / `combat` / `ai` / `campaign` / `showcase` | PASS | Overcharge now spends 8 rounds (ammo 37); HAVOC rocket jump/airburst/barrel chain, VULCAN auto fire, AI pressure, full campaign + transits + ending, 6-bot gallery |
| 2026-12-21 | transit visuals | PASS | planet seam/rectangle artifact eliminated with analytic sine-warped noise; banded ring shader; whole planet + ring + lit frigate in frame; dark transit panel; `campaign/03_transit_planet_approach.png`, `10_transit_kepler_to_vesta.png` reviewed |
| 2026-12-21 | music loudness | PASS | `measure.py assets/audio/music/*.ogg --target -16`: all 6 loops OK (−16.0 LUFS for the 5 combat/boss tracks, −16.4 amb_loop; true peaks ≤ −1.0 dBTP) |
| 2026-12-21 | `tools/kit/check.sh --full --exports` | PASS | 52 unit tests, 14 GLBs (validator OK), 9 playtests (combat 153.6 FPS / arsenal 179.3 / waves 187.0 / features 172.7 / title_ui 184.6 / campaign 187.8 / systems 185.1 / ai 292.9 / showcase 330.5), Linux 201 MB / Windows 228 MB / Web 85 MB exports; gdlint clean |
| 2026-12-21 | exported Linux build (`build/linux/game.x86_64`) + `waves` | PASS | 64 steps, 0 failed, 186.4 FPS avg, 0 script errors — boss wave, CORE PURGED ending, NG+ unlock + title NEW GAME+ verified in release binary |
| 2026-12-21 | exported Linux build + `campaign` | PASS | 104 steps, 13 screenshots, 187.3 FPS avg, 0 script errors — transit planet/ring/ship, all 6 chapters, results with saved best, ending verified in release binary |
| 2026-12-21 | `layout.py` validation + world rebuild | PASS | arc9 96 obstacles / kepler 98 / vesta 96, 0 problems each; 0 problems for gates/relays/barrels; rebuilt GLBs 10.5–10.9 MB with 4/3/3 facade palettes |
| 2026-12-21 | gdlint / gdformat | PASS | 0 problems across addons, scripts and tests |

## v2.2 metrics snapshot (1280×720-class window, RTX 5060 Ti, Forward+)

| Scenario | Frames | Avg FPS | p95 frame | Draw calls avg | Notes |
| --- | --- | --- | --- | --- | --- |
| combat | ~270 | 154 | 5.6 ms | ~1100 | short run includes boot/title frames; 3 troopers |
| arsenal | ~1830 | 179 | 5.6 ms | ~904 | VULCAN/HAVOC/REAVER/THUMPER + settings |
| waves | ~2900 | 187 | 5.0 ms | ~667 | 3 chapters + boss fight + ending + NG+ |
| features | ~2165 | 173 | 5.6 ms | ~756 | weather/hazard chapters + settings/guide |
| title_ui | ~2806 | 185 | 5.6 ms | ~607 | title, guide, training, endless, pause |
| campaign | ~6150 | 188 | 5.0 ms | ~404 | 6 chapters, transits, ending |
| systems | ~3010 | 185 | 6.4 ms | ~611 | parry, relay, debris, warden, bounds |
| ai | ~4645 | 293 | 5.0 ms | ~800 | enemy pressure |
| showcase | ~2020 | 331 | 5.0 ms | ~1911 | 6-bot gallery with shadow-casting bots in view |

The 150 ms max frame in every editor playtest is first-frame startup (asset upload); relay
shadow-casting was removed (3 pylons alone were ~520 shadow-pass draw calls) and weather runs on
GPUParticles3D. Gameplay scenes sit at ~600–800 draw calls; the short title/boot samples and the
6-bot gallery are higher because they draw the full city + many shadowed bot parts.

## v3.0 verification log — "ПОТОК / FLOW" (2026-12-21)

| Date | Scenario / artifact | Result | Notes |
| --- | --- | --- | --- |
| 2026-12-21 | unit tests (67) | PASS | 52 v2.2 + `test_hud_feed` 4 + `test_mechanics` 5 + `test_worldgen` 5; `test_runner` now awaits coroutine tests; `test_audio` audits all script-referenced SFX (87 wavs) |
| 2026-12-21 | worldgen sweep probe | PASS | 100 seeds/planet unique signatures = 100/100/100; 200 seeds/planet `validate()==[]` (0 failures); generate 2–10 ms per planet (budget 800 ms) |
| 2026-12-21 | `hud` | PASS | 52 steps, 6 shots: feed cascade + ×N merge, subtitle/plate separation, rank-up/S/SSS panel + streaks, motion off, scale 1.2, weapon swap pop, boss bar ghost/phase/shield, nav ticks |
| 2026-12-21 | `mechanics` | PASS | 72 steps, 9 shots: pressure 60→100→vent blast, wave parry (hp stays 100, +250, pressure +25), wave dash refund + speed 34 + 0.9 s cd, tether pull 14→10.1 m, disarm Trooper/Bulwark (speed ×0.75), Relay Overload pickup ring + zone slow, Mag-Line |
| 2026-12-21 | `worldgen` | PASS | 157 steps, 22 shots: ARC-9 seeds 424242/777123 (squall telegraph+strike, overpass data core collect 180, pause/results seeds), KEPLER seeds 313131/828282 (low tide −4.4 → surge → high −0.35), VESTA seeds 515151/626262 (roofed hall grip 1.0 vs ice 0.42, whiteout fog ×2.5, boss arena wave 3), Endless 5-wave sector shift transit → wave 6 on new planet/seed with score kept, title seed; draw calls 494/673/582/500/378/379, gen 32–145 ms |
| 2026-12-21 | legacy suite (`combat arsenal waves systems ai features title_ui campaign showcase`) | PASS | all 9 scenarios green on generated worlds after walk-whitelist fix (`point_in_walk` full-floor), merged bot rigs and single-bucket kit MultiMesh; `systems` prop test now uses `debug_place_player_near_prop` / `debug_blast_at_prop`; `title_ui` Endless weather check uses `debug_weather_matches_world` (random planet) |
| 2026-12-21 | v3.0 metrics snapshot (1280×720, RTX 5060 Ti) | PASS | `worldgen` avg 188 FPS, p95 5.0 ms, draw calls avg 368 / max 849 (≤900); in-combat samples ≤673; other scenarios 150–330 FPS |
| 2026-12-21 | `tools/kit/check.sh --full --exports` | PASS | 67 unit tests, 17 GLBs (validator 0 errors), 12 playtests (combat 16 / arsenal 90 / waves 64 / features 110 / title_ui 83 / campaign 104 / systems 108 / hud 52 / mechanics 72 / worldgen 157 / ai 15 / showcase 28 steps, 0 failed), exports: Linux 201 MB, Windows 228 MB, Web 110 MB; gdformat + gdlint clean |
| 2026-12-21 | exported Linux build (`build/linux/game.x86_64`) — `worldgen` ×2 | PASS | 157 steps, 22 shots, 8/8 checks, 0 failed, 0 script errors; avg 187.0 / 187.9 FPS, p95 5.0 ms, draw calls avg 368–373 / max 849 (≤900), generation events 32–145 ms |
| 2026-12-21 | exported Linux build — `mechanics` ×2 | PASS | 72 steps, 9 shots, 4/4 checks, 0 failed, 0 script errors; avg 153.9 / 151.5 FPS, p95 5.56 ms (short 5 s sample; 150 ms boot spike included); after adding Mag-Line snag auto-detach (0.3 s no-progress release) so debris on the pull line cannot pin the player |

### Deferred / notes
- Stinger disarm consciously deferred (cut-order priority after mandatory scope); Stinger keeps parry-stagger.
- `title_ui` once showed a transient auto-deploy flake (state 1 right after boot); rerun passed and probe reproduced clean title behavior three times — likely a synthetic focus/input hiccup in the harness, not a regression.
