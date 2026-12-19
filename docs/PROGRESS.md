# Progress

Current milestone: **M2 Streaming + city core** (not started) · M0 and M1 done · Rules: [DECISIONS.md](DECISIONS.md) wins over every other doc.

## M0 steps

| # | Step | Status | Evidence |
|---|---|---|---|
| 1 | DECISIONS §6 doc corrections | ✅ done 2026-12-19 | `grep VOXEL_\|godot-voxel` finds nothing outside DECISIONS.md; CLAUDE.md rewritten |
| 2 | Repo hygiene | ✅ done 2026-12-19 | `.gitignore`, `.gitattributes` (16 LFS patterns, `git check-attr` confirms `.png`/`.so` → lfs); clones moved to `/home/user/repos/_archive/` (JoltPhysics, recastnavigation, godot_voxel, Effekseer, EffekseerForGodot4, godot-src) |
| 3 | Terrain3D pin (D-03) | ✅ done 2026-12-19 | **v1.1.0-stable** passes `t3d_test.gd` on 4.8 (height 10.00/10.00, ball rests at 5.40). Release zip download blocked in cloud, so built from the tag: Linux debug+release, Windows debug+release (MinGW). `double_slider.gd` 4.8 patch applied. See `addons/terrain_3d/PINNED.md`. Windows DLL load test pending on laptop |
| 4 | project.godot settings + placeholder main scene | ✅ done 2026-12-19 | Mobile renderer, Jolt 60 Hz, physics interpolation on, occlusion culling on, 12 layer names, 24 input actions (OnFoot + Vehicle, physical keycodes, `device -1`, look_* gamepad-only), `main.tscn` placeholder. Checks: project checker 0 errors 0 warnings; `check_3d_scene.gd` 0 problems; 300-frame headless run 0 error lines; layer/action check 24 actions 0 bad. Reproducible with `tools/setup/m0_project_settings.gd` |
| 5 | Test runner + CI | ✅ done 2026-12-19 | `tests/runner.gd` + `TestCase`; 4 tests / 89 checks pass with a clean log (0 ERROR/WARNING lines). **Runner proven:** a deliberately wrong value and a deliberate crash both reported FAIL with exit 1; after removing that file, exit 0. `.github/workflows/ci.yml`: import → project checker → compile check → tests; fetches only the Linux Terrain3D `.so` from LFS, cached by object id; Godot cached |
| 6 | Export templates + Windows export | ✅ done 2026-12-19 | 4.8-stable templates installed (Windows + Linux x86_64 only). `export_presets.cfg`: Windows Desktop + Linux, embedded PCK, `tests/` and `tools/` excluded. Windows export exit 0: `rpg.exe` (PE32+ x86-64 GUI, 104.7 MB) + `libterrain.windows.release.x86_64.dll`. Linux export exit 0 and **launches**: 60 headless frames, Terrain3D classes registered. `rpg.exe` can only be launched on the laptop. Known harmless Terrain3D export-plugin message, see PINNED.md |
| 7 | GitHub repo + push | ✅ done 2026-12-19 | Repo **public** (your choice) at `Rudransh170405/open-world-rpg`, pushed to `main` with LFS objects (41, 33 MB). The cloud environment "open-world-rpg" allows `lfs.github.com`. First CI run 50471270041 green in 23 s: project checker 0/0, 32 scripts compile, 4 tests passed. Windows clone: `git lfs install`, then `git clone https://github.com/Rudransh170405/open-world-rpg`. **CI fail proof:** a deliberately failing test on branch `ci-fail-proof` turned CI red (run 50472887812: "4 passed, 1 failed", exit 1). The local branch is deleted. The remote branch could not be deleted from this session (the proxy blocks it), so delete it on GitHub |

## Laptop checklist (only doable on the Windows dev laptop)

- [x] Install **Godot 4.8 standard** (not the .NET build).
- [x] Install **Git for Windows** with Git LFS, then `git lfs install`.
- [x] Clone the repo, open it in the editor: Terrain3D loads (Terrain3D panel present), Rendering Method = mobile, no errors in Output/Errors, placeholder scene runs (2026-12-19).
- [x] Run the Windows export (`rpg.exe`): placeholder scene shows (2026-12-19). Export templates installed on the laptop (Windows x86_64).
- [x] Fill the exact CPU / iGPU into DECISIONS.md §3: i5-1135G7 + Iris Xe, 7.7 GB RAM.

## How to run tests

```
godot --headless --path . --import
godot --headless --path . --script res://tests/runner.gd          # all
godot --headless --path . --script res://tests/runner.gd -- unit  # one folder
```

## Log

- 2026-12-19 — M0 started.

**M0 complete 2026-12-19.** All cloud steps and the laptop checklist pass. Windows Terrain3D DLLs confirmed loading. Next: M1.

## M1 steps

Plan: walk + drive in a 1 × 1 km greybox (DEVELOPMENT_ROADMAP M1, DECISIONS §5). Each step: built and tested headless in the cloud, `m1:` commit pushed to `main`, then a short laptop check by the owner.

| # | Step | Status | Evidence | Laptop check |
|---|---|---|---|---|
| 1 | Character asset | ✅ done 2026-12-19 | Quaternius *Ultimate Animated Character* `Casual_Male` (CC0, `LICENSE.txt` + `SOURCE.md`), fetched through the Google Drive connector. Import: `root_scale` 0.55 → 1.83 m tall; Idle/Walk/Run loop. `test_character_asset.gd` 18 checks pass. CI now pulls this file from LFS too. **Deviation:** no `SkeletonProfileHumanoid` retarget: this rig's feet are IK bones parented to the root, so a humanoid bone map can't match its hierarchy. The shared-library retarget moves to when we adopt a humanoid-rig pack (e.g. Quaternius *Universal Animation Library*) | `git pull`, open `assets/characters/quaternius/casual_male.gltf`, Animation panel: Idle/Walk/Run play |
| 2 | 1 × 1 km greybox | ✅ done 2026-12-19 | `tools/greybox/build_m1_greybox.gd` (seeded, from `world/m1/m1_layout.gd`) writes `world/m1/m1_greybox.tscn` + 4 Terrain3D regions (2 × 2 × 512 m, 2 m spacing, LFS). Flat zone with a 10 m road loop (two 800 m straights, ≈ 2.2 km lap), 74 box buildings on layer 1, test course (steps 0.2/0.35/0.5 m, ramps 30/45/50°), spawn + car markers, sun 2 cascades/80 m, fog, hills outside. `main.tscn` boots it with a preview camera. Checks: project checker 0/0; 300-frame run 0 errors; `test_m1_greybox.gd` 14 checks pass (flat road, hills, terrain collision on layer 2 under the road). Scene check: 62 "behind the camera" notes are expected in an open world, plus 1 Terrain3D internal node. **Learned:** Terrain3D collision settings only stick once the node is in the tree; it rebuilds dynamic collision in its process step. **Deviation:** no single 1 km straight fits in 1024 m, so the 1 km drive is 1.2 straights of the loop | `git pull`, F5: the town and test course from near the spawn. Open `world/m1/m1_greybox.tscn`: the terrain shows a checker pattern, hills at the edges |
| 3 | Input + controller + character | ✅ done 2026-12-19 | `InputContexts` autoload (context stack, radial deadzone 0.2 + curve 1.5, mouse look in code, Esc frees / click recaptures the mouse). `PawnIntent` → `PlayerController` (camera-relative) → `CharacterPawn` + `CharacterMotor` (grounded/airborne, coyote 0.1 s, buffer 0.1 s, variable jump, 45° slope limit, step-up 0.35 m by measured lift). Tuning in `default_movement.tres`. `game/game.gd` spawns the player in `main.tscn`. Tests: `test_character_motor.gd` (lands, walk/run/sprint, steps, slopes, jump) + `test_input_contexts.gd`, 10 passed. **Measured:** walk 1.80, run 5.00, sprint 7.50 m/s; steps 0.20 ✓ 0.35 ✓ 0.50 ✗; ramps 30° ✓ 45° ✓ 50° ✗; jump 1.26 m full / 0.59 m tap, 0.67 s airtime. Greybox ramps rebuilt as wedges with 4 m platforms | See step 4 |
| 4 | CameraRig | ✅ done 2026-12-19 | `camera/camera_rig.tscn`: top-level rig, Pivot → SpringArm3D (0.2 m sphere, mask world_static + terrain + camera_block, player excluded) → Camera3D. `OrbitFollow` behaviour: pivot 1.6 m, arm 4 m, FOV 70, pitch −80°/+45°, smoothing `1 − exp(−rate·dt)` on the interpolated target. Hard cut when the target jumps > 10 m. `game.gd` spawns it; movement is relative to the rig's yaw. `test_camera_rig.gd`: walking along a wall 2 m behind the player, the camera never enters geometry (arm shortened to 1.86 m), pitch clamps at −80°, and a teleport puts the pivot on the player the next frame | **Steps 3 + 4 together:** `git pull`, F5. Click the game window to capture the mouse. WASD + mouse (or a gamepad): run around, Shift sprint, Space jump (tap = small hop). Walk to the orange test course just ahead: two low steps climb, the 0.5 m one blocks; 30° and 45° ramps climb, 50° doesn't. Back up against a building: the camera moves in rather than going through. Esc frees the mouse. Tell me how it feels (speeds, jump, camera distance, mouse sensitivity) |
| 5 | Locomotion animation | ✅ done 2026-12-19 | `tools/anim/build_locomotion_tree.gd` → `actors/character/locomotion_tree.tres`: state machine Locomotion (BlendSpace1D on speed: Idle 0, Walk 1.8, Run 5.0, Run 7.5 + TimeScale for sprint) ↔ Air (Jump clip), 0.1 s cross-fades. `CharacterAnimator` drives it from motor state and speed only; root motion off. Model faces −Z (checked: left foot on −X). `test_character_animation.gd` 8 checks: idle → run (blend ≈ 5, leg bone animating) → jump enters Air → landing returns to Locomotion. **No Fall/Land clips in this pack:** falling off a ledge plays Jump too | **Steps 3–5 together** (see step 4's list), plus: the character idles, walks with a half-pushed stick, runs, sprints faster, jumps. Watch the feet at walk and run: do they slide? |
| 6 | Vehicle + enter/exit | ✅ done 2026-12-19 | `actors/vehicle/sedan.tscn` (`VehiclePawn` on `VehicleBody3D`, boxes + 4 wheels, rear-wheel drive) with `VehicleDef` tuning in `default_sedan.tres`: speed-sensitive, rate-limited steering, brake/reverse on one trigger, handbrake (rear brake + low rear grip), horn and camera-reset hooks. `PlayerController`: F finds a car within 2 m, possesses it (driver hidden, collision off, carried at the seat), input context → Vehicle; exit only below 3 m/s, at the first free spot: driver side → passenger side → roof. `VehicleChase` camera: behind the car, recentres 1.5 s after you stop looking, 6→8.5 m and FOV 70→84 with speed. Car moved to the start of the north 800 m straight. `test_vehicle.gd` 19 checks. **Measured (first tuning):** 0–100 km/h 6.2 s, 120 km/h after 510 m, 120→0 km/h in 48.9 m (3.3 s); full lock at half throttle turns 124° in 3 s; no drift without steering; enter → drive → exit with the driver side blocked exits on the passenger side | `git pull`, F5. Walk to the red car (just ahead, on the road), press **F**. W/S (or RT/LT) drive and brake/reverse, A/D steer, Space handbrake, V recentres the camera. Drive the loop (about 2.2 km), stop, F to get out. Tell me how the handling feels: too twitchy, too slow, too floaty? |
| 7 | Debug overlay + perf harness | ✅ done 2026-12-19 | **F3 overlay** (`ui/debug_overlay.gd`): FPS, frame ms + rolling p95 (300 frames), physics/process ms, draw calls, primitives, objects, RAM, VRAM, speed, active renderer. **Perf harness** (`game/route_runner.gd`, in `game/` so exports include it): `-- --perf-route` makes an autopilot walk to the car, get in, drive 1 km of the loop, stop and get out; writes a per-frame CSV and appends one `PERF` line to `user://perf/summary.txt` (first 2 s skipped). Fails if the car leaves the road. Cloud headless run: route ok, 1000 m in 58.7 s, max 2.4 m off the centreline, clean log; the exported Linux build runs it too. CI now runs it on every push and fails on any ERROR/WARNING line. Fixed: camera rig had physics interpolation on (warning spam). `test_debug_overlay.gd` covers percentile and off-road maths | **Perf run (D-13), on the laptop**, everything else closed. Use the console Godot from the 4.8 zip, in the project folder (PowerShell). **After every `git pull`, first run the import once** (or open the editor), so Godot refreshes its class list in `.godot/` (not in git):<br>`& "C:\path\to\Godot_v4.8-stable_win64_console.exe" --headless --path . --import`<br>Then run each command once:<br>`& "C:\path\to\Godot_v4.8-stable_win64_console.exe" --path . --resolution 1280x720 -- --perf-route`<br>`& "C:\path\to\Godot_v4.8-stable_win64_console.exe" --path . --resolution 1280x720 --rendering-method forward_plus -- --perf-route`<br>Each takes about 1 minute and closes itself. Then send me the two lines from `%APPDATA%\Godot\app_userdata\Open World RPG\perf\summary.txt` |
| 8 | Metrics, playtest, sign-off | ✅ done 2026-12-19 | `docs/M1_METRICS.md` complete. **Laptop perf (720p, route completed both times):** Mobile p50/p95/p99/max 16.67/16.67/16.99/33.33 ms, 0 frames > 33 ms; Forward+ 16.67/24.10/38.49/54.69 ms, 50 frames > 33 ms → **Mobile kept (D-13)**. Handling signed off by the owner, no tuning changes. **Learned:** after `git pull`, run `--import` (or open the editor) before command-line runs so `.godot/`'s class list is current | done |

**M1 complete 2026-12-19.** Exit criteria: spawn → car → 1 km → exit with a clean log (CI route check + laptop); movement metrics measured (docs/M1_METRICS.md); p95 16.67 ms ≤ 33.3 ms on the dev laptop under Mobile; handling signed off. Next: M2 (plan first, with approval).

## M2 steps

Plan: streaming + 1.5 × 1.5 km greybox city core on the 6 × 6 km grid (DEVELOPMENT_ROADMAP M2, DECISIONS §4–5). Same workflow as M1. After every `git pull`, run `--import` once (or open the editor) before command-line runs.

| # | Step | Status | Evidence | Laptop check |
|---|---|---|---|---|
| 1 | World grid | ✅ done 2026-12-19 | `world/world_grid.gd` (`WorldGrid`): 256 m cells, −12…11 on both axes (±3 km), floor-based lookup (negatives correct), Chebyshev rings, cell folder and file paths. `test_world_grid.gd` 17 checks pass | none |
| 2 | City core generator + cell bakers | ⏳ | | |
| 3 | WorldStreamer | ⏳ | | |
| 4 | WorldState (cell deltas) | ⏳ | | |
| 5 | Leak test + memory budget | ⏳ | | |
| 6 | Game integration | ⏳ | | |
| 7 | M2 perf harness | ⏳ | | |
| 8 | Laptop runs + sign-off | ⏳ | | |
