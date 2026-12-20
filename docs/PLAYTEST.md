# Playtest Log

Scripted runs live in `dev/playtests/<name>/` (ignored by git): `report.json`, `metrics.json`,
`run.log`, `*.png`.

## Commands

```bash
tools/kit/check.sh --full          # unit tests + GLB validation + all 5 playtests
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
