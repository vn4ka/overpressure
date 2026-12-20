# Playtest Log

Human and scripted playtests. Scripted runs live in `dev/playtests/<name>/` (ignored by git);
summarise findings here after every session.

## How to run

```bash
# agent/scripted: presses keys, checks state, saves screenshots + metrics, exit code 0/1
python3 tools/playtest/playtest.py --scenario tests/playtest_smoke.json --out dev/playtests/smoke

# human: just play
godot --path .          # F3 = debug overlay, F12 = screenshot (saved to dev/screenshots/)
```

Record a human session (Wayland/Hyprland):

```bash
wf-recorder -g "$(slurp)" -f dev/screenshots/session.webm   # or full screen: wf-recorder -f out.webm
```

## Log

| Date | Build / commit | Who | What was tested | Result & notes | Actions |
| --- | --- | --- | --- | --- | --- |
| 2026-12-20 | starter | agent (scripted) | `tests/playtest_smoke.json` on `scenes/main.tscn` | PASS — 14 steps, 3 checks, 2 shots, avg 177 FPS, p95 5.1 ms, RTX 5060 Ti | baseline green |
| | | | | | |

## Feedback template (human, 5 minutes)

1. What was fun / clear in the first 60 seconds?
2. Where did you get confused, stuck, or bored?
3. Controls/camera feel: too fast / too slow / floaty / stiff?
4. Visual issues (readability, clipping, lighting, UI).
5. Audio issues (mix, annoying repetition, missing cues).
6. Bugs / crashes (what you did, what happened).
7. One thing to change next.
