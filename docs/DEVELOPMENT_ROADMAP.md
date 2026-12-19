# Development Roadmap

**Date:** 2026-12-19 · **Status:** proposal, awaiting approval
Related: [Architecture](GAME_ARCHITECTURE.md) · [Risks and decisions](RISKS_AND_DECISIONS.md)

Team size is unknown, so milestones are ordered by **dependency and risk**, not by
calendar. Each milestone ends with measurable exit criteria and a playable or runnable
proof. Nothing moves to the next milestone until its exit criteria pass on the agreed
hardware.

**The riskiest questions come first:** does traversal feel good, does the world stream
without hitches, and do the numbers hold on target hardware. Content and breadth come
last, because they are the most expensive to redo.

```
M0 Foundation ─► M1 Traversal slice ─► M2 World streaming ─► M3 Combat + NPCs ─►
M4 Narrative (missions/dialogue/cinematics) ─► M5 RPG + save complete ─►
M6 Environment, audio, UI polish ─► M7 Vertical slice ─► Production (content) ─► Ship
```

---

## M0 — Foundation (project hygiene, no gameplay)

**Goal:** a repository that every later milestone can trust.

- Close the blocking decisions: D-01 (Voxel), D-02 (Effekseer), D-03 (Terrain3D version),
  plus the hardware targets (Architecture §6.1).
- Terrain3D: pin, patch the 4.8 `display_scale` bug, build `linux.release` and
  `windows.debug/release` (macOS if targeted), record them in `PINNED.md`.
- `project.godot`: main scene placeholder, `[layer_names]`, input map skeleton, physics
  interpolation on, occlusion culling on.
- Folder skeleton (Architecture §5.1), autoload stubs with no logic, `Events` catalogue.
- Git: first commit, `.gitattributes` + LFS, CI job (import → static checks → headless
  test runner), with the runner proven by a deliberately failing test.
- Correct `CLAUDE.md`; remove or archive unused clones.
- Export templates installed; one empty export builds for each target platform.

**Exit criteria:** CI green on `main`; a fresh clone opens in the editor on Linux and
Windows with Terrain3D loading; an exported build launches; decisions D-01..D-03 recorded.

## M1 — Traversal vertical slice (on foot + driving, 1 km²)

**Goal:** prove the core feel and the pawn and controller model.

- 1 × 1 km greybox: Terrain3D hills, a flat block of road, simple box buildings.
- Input contexts; `PlayerController` → `CharacterPawn` (walk, run, sprint, jump, slopes,
  steps); `CameraRig` (orbit + vehicle chase); placeholder humanoid with locomotion
  `AnimationTree`.
- `VehiclePawn` on `VehicleBody3D`: enter, drive, exit; vehicle chase camera.
- Debug overlay (FPS, frame ms p95, physics ms, draw calls) and the perf harness on a
  recorded route.
- Headless tests: character lands and walks on terrain; enter/exit vehicle round trip;
  camera does not clip through a wall in a scripted path.

**Exit criteria:** play from spawn, walk to a car, drive 1 km and get out with no
error lines in the log; character movement metrics documented (speeds, jump height,
measured not guessed); p95 frame time under budget on recommended hardware for the
route; vehicle handling signed off in a playtest.

## M2 — World streaming

**Goal:** prove the world can grow.

- `WorldStreamer` with the 256 m cell grid, rings and hysteresis; threaded load,
  time-sliced instantiation; cell delta persistence.
- `tools/` bakers: cell navmesh, HLOD proxy, occluders.
- 4 × 4 km greybox (16 km²) with roads and repeated building blocks; per-cell navigation.
- Leak test: load and unload 50 cells, node and object counts back to baseline.

**Exit criteria:** drive across 4 km at top speed with **no frame over 33 ms caused by
streaming** (p99 measured); memory flat after a 20-minute drive; terrain and cell memory
within budget (Architecture §6.6).

## M3 — Combat and NPCs

- Damage pipeline, hurtboxes, `WeaponHolder`, two weapons (hitscan pistol and rifle), melee.
- NPC actor, perception, hierarchical FSM, `NavigationAgent3D` per cell, `CombatDirector`.
- `PopulationManager` with tiers T0–T2, and traffic on a lane graph (kinematic far,
  physical near).
- Ragdoll death, hit reactions, basic wanted/alert response.

**Exit criteria:** a 10-NPC firefight in a street at target FPS; the AI flicker check
passes (< 2 transitions/s per agent); the stuck check passes (no agent stalled > 2 s);
the population budget holds while driving through a dense block.

## M4 — Narrative systems

- `MissionDirector` + objective types; one complete mission: talk → drive → fight →
  cutscene → reward.
- `DialogueRunner` (format per D-07), choices, flags, barks, line IDs + string table.
- `CutscenePlayer` with role binding and skip.

**Exit criteria:** the mission plays start to finish, can fail and retry, can be aborted
with **zero leftover spawned nodes**, and its dialogue graph validator passes.

## M5 — RPG systems and save/load complete

- Stats with modifier stack, XP and levels, items and equipment, shop, currency.
- `SaveService` with versioned JSON, atomic writes, autosave, migration test fixture.
- Balance script (hits to kill and minutes per level table) in CI.

**Exit criteria:** equip/unequip round trip exact on every item; save in mid-mission
or mid-drive → quit → reload restores the same state (automated round-trip test + manual
relaunch); an old-version save fixture migrates.

## M6 — Environment, audio, UI

- TimeOfDay, weather presets, wetness and wind globals, street lights.
- Audio buses, pools, interactive music, vehicle engine audio, ambience zones.
- UI screen stack, HUD, map, pause, settings (graphics, audio, controls with rebinding).

**Exit criteria:** full day/night and weather cycle inside frame budget; all menus
gamepad-navigable (headless focus check); loudness measured within target.

## M7 — Vertical slice

A polished 1 km² district at final quality: art direction, lighting, a main mission and a
side activity, final-quality character and vehicle. **This is the go/no-go gate for full
production:** it gives real per-km² costs (art hours, memory, frame time) used to size the
final world.

## Production and beyond (not planned in detail yet)

Content production per district, tooling hardening, optimization passes, platform
exports, localization, QA, store builds (`steam-publish` if Steam).

---

## First implementation milestone (recommendation)

**Approve M0, then M1.** M0 is mechanical (a few days of setup for one engineer) and
removes the integration landmines found in the audit. M1 answers the question that
everything else depends on: whether moving through the world on foot and by car feels right in this
pawn and controller architecture. Combat, NPCs and missions all build on M1's pawn, camera
and input code, so building them first would mean rebuilding them later.
