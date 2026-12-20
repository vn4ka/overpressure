# Roadmap & Milestones

> Update after every work session. Tick boxes only with evidence (test/playtest/commit).

## M0 — Toolchain & starter (DONE)
- [x] Godot 4.8 + export templates (Linux/Windows/Web), starter project, devkit autoloads
- [x] Scripted playtest harness, unit test runner, `tools/kit/check.sh`
- [x] Blender → glb pipeline + validator, SFX generator, Piper TTS, loudness meter, asset library

## M1 — Game definition
- [ ] `docs/GDD.md` filled: pitch, pillars, core loop, controls, scope
- [ ] `docs/ART_BIBLE.md` filled: style, palette, budgets
- [ ] Technical spike of the riskiest mechanic/art need, with playtest screenshots
- [ ] `docs/DECISIONS.md`: engine/scene architecture choices recorded

## M2 — Vertical slice (5–15 min of play)
- [ ] Core loop playable start → finish (win + lose states)
- [ ] Player controller feels right (movement, camera, feedback)
- [ ] First art pass consistent with the art bible
- [ ] HUD / menus / pause / settings / save
- [ ] Music + SFX pass, loudness measured
- [ ] `tests/playtest_*.json` covering the golden path; 60+ FPS

## M3 — Content complete
- [ ] All content listed in GDD section 7 implemented
- [ ] Balance pass, edge cases, save/load mid-run
- [ ] Performance pass (draw calls, memory, load times)
- [ ] Credits + asset registry complete

## M4 — Release candidate
- [ ] Full playthrough by a human, bug list burnt down
- [ ] Builds exported for target platforms, smoke-tested
- [ ] `tools/kit/check.sh --exports` green; store page/capsule/trailer

## Backlog (unsorted ideas)
- ...
