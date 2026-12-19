# Technical Risks and Unresolved Decisions

**Date:** 2026-12-19
Related: [Audit](TECHNICAL_AUDIT.md) · [Dependency verification](DEPENDENCY_VERIFICATION.md) · [Architecture](GAME_ARCHITECTURE.md)

## 1. Technical risks

Likelihood (L) and impact (I): H / M / L.

| ID | Risk | L | I | Evidence | Mitigation |
|---|---|---|---|---|---|
| R-01 | **Scope.** A "GTA 6-style" world is far beyond any small team's content capacity; the technology is not the bottleneck | H | H | Team size unknown | Size the world from M7's measured cost per km²; start at 4 × 4 km |
| R-02 | **Terrain3D has no streaming.** All terrain stays in RAM and VRAM | H | M | Terrain3D docs; measured 12.8 MiB/km² | Cap world at 16 km² at 1 m spacing (or 2 m spacing); track upstream PR #675 |
| R-03 | **Terrain3D built from the development branch** (1.2.0-dev), not a stable tag | M | M | `ea9067b` on `main` | Pin a commit, run the verification scripts on every bump |
| R-04 | **Terrain3D editor bug on 4.8** (renamed editor settings) | H (certain) | L | `double_slider.gd:25,29` vs `editor_settings.cpp:1328` | Two-line patch, recorded in `PINNED.md`; drop it once upstream fixes it |
| R-05 | **Missing platform binaries.** Only `linux.debug` exists for Terrain3D; release exports and Windows editors would fail to load it | H (certain) | H | `addons/terrain_3d/bin/` | Build all targets in CI; commit through LFS |
| R-06 | **GDExtension ABI drift** on Godot upgrades (Terrain3D, Effekseer) | M | M | Effekseer built on the 4.6 API; Terrain3D on 4.8 | Upgrade Godot only at milestone boundaries; rerun the audit scripts |
| R-07 | **Custom engine build** if Voxel Tools (or double precision) is kept: custom editor, custom templates for every platform, rebuilt each upgrade | H if kept | H | Voxel Tools is an engine module | Drop Voxel Tools (D-01); avoid double precision (D-04) |
| R-08 | **Float precision** far from the origin (single precision) | M | M | about 1 mm at 8 km, about 2 mm at 16 km | World within ±4 km; origin shifting only if the world grows |
| R-09 | **Streaming hitches.** Godot has no built-in world partition; `add_child` must run on the main thread | H | H | engine design | Time-sliced instantiation, HLOD, cell size tuning, p99 gate in M2 |
| R-10 | **Shader and pipeline compile stutter** on first sight of materials | M | M | `performance-optimization` skill | Shader baker at export, warm-up during loading, monitors in the perf harness |
| R-11 | **GDScript CPU cost** for crowds, traffic and AI at scale | M | M | not yet measured | Tiered simulation; move proven hotspots to C++ GDExtension only with profiler evidence |
| R-12 | **Effekseer render path** (sorting, fog, TAA, Forward+) unverified on GPU | M | M | only Compatibility software render tested | Default to `GPUParticles3D`; if adopted, GPU test before committing art to it |
| R-13 | **No GPU in the audit environment.** All rendering, VRAM and GPU-time figures are estimates | H (certain) | M | container has no `/dev/dri` | Repeat the perf harness on target hardware in M1 |
| R-14 | **Vehicle handling quality** with `VehicleBody3D` may not reach the arcade-sim feel expected | M | M | basic drive test only | M1 playtest gate; custom raycast vehicle is the fallback (D-05) |
| R-15 | **Navigation at world scale** (baking time, region stitching) | M | M | 14.6 ms for a tiny test area | Offline per-cell baking, edge connections, sidewalk-only navmesh |
| R-16 | **Content pipeline** (characters, retargeting, LODs, HLOD) needs tools that do not exist yet | H | M | — | Tools are milestone deliverables (M2 bakers) |
| R-17 | **Agent-skill noise.** 35 skills for other engines can misroute agents | L | L | inventory | Remove non-Godot skills, or rely on the router |
| R-18 | **Console ports** need licensed third-party porting for Godot | M if consoles | H | platform policy | Decide platforms before M2 (D-09) |

## 2. Unresolved decisions

Each needs an owner and a date. Recommendations come first.

| ID | Decision | Options | Recommendation | Blocks |
|---|---|---|---|---|
| D-01 | Voxel Tools | (a) drop it · (b) keep a custom engine build | **(a) drop.** No voxel need in a city RPG; avoids R-07 | M0 |
| D-02 | Effekseer | (a) `GPUParticles3D` only · (b) adopt Effekseer · (c) decide when a VFX artist joins | **(c), with (a) as the default.** Revisit with the VFX artist | M3 VFX |
| D-03 | Terrain3D version | (a) pin `main` @ `ea9067b` + patch · (b) `v1.1.0-stable` (4.8 compatibility unverified) | **(a)**, re-verify on each bump | M0 |
| D-04 | World size and precision | (a) 4 × 4 km, single precision · (b) larger + origin shifting · (c) double-precision build | **(a)**, revisit after M7 | M2 |
| D-05 | Vehicle physics | (a) `VehicleBody3D` · (b) custom raycast `RigidBody3D` vehicle | **Start (a)**, switch only if the M1 playtest fails | M1 |
| D-06 | Language | (a) GDScript only · (b) GDScript + C++ GDExtension hotspots · (c) C# | **(a) now, (b) on evidence.** (c) needs the .NET build and has no web export | M0 |
| D-07 | Dialogue authoring | (a) custom Resource/JSON graph · (b) Dialogue Manager addon (GDScript) · (c) Ink through a GDScript runtime | **Decide at M4**; prefer (b) if writers want text scripting, otherwise (a) | M4 |
| D-08 | Dynamic global illumination | SDFGI · VoxelGI per interior · none (ambient + SSAO/SSIL) | **Profile on target GPU in M6** | M6 |
| D-09 | Target platforms and hardware | PC (Windows/Linux), Steam Deck, consoles | **Needs your input** (Architecture §6.1) | M0 |
| D-10 | GDExtension binaries in Git | (a) CI-built, committed through LFS · (b) each developer builds | **(a)** | M0 |
| D-11 | Art style and fidelity | stylised vs realistic | **Needs your input.** It drives every budget | M7 |
| D-12 | Multiplayer | none · co-op later | **None.** Retrofitting networking is a rewrite; decide now if it is ever wanted | M0 |
