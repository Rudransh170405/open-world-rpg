# Dependency Verification Report

**Date:** 2026-12-19 · **Auditor:** technical direction · **Project:** `/home/user/rpg`
Related: [TECHNICAL_AUDIT](TECHNICAL_AUDIT.md) · [RISKS_AND_DECISIONS](RISKS_AND_DECISIONS.md)

Every claim below was checked by running something; the test scripts are in
[`audit/scripts/`](audit/scripts/) and can be re-run with
`godot --headless --path <project> --script <absolute path to script>`.

**Test environment limits:** Linux x86-64 cloud container, 4 CPU cores, 15 GiB RAM,
**no GPU** (no `/dev/dri`, no NVIDIA driver). Headless runs use Godot's dummy renderer.
Visual checks used `xvfb-run` with the OpenGL3 (Compatibility) driver in software. Nothing
about Forward+ (Vulkan/D3D12) rendering, GPU memory or GPU frame time could be measured
here.

## Summary

| # | Dependency | Installed? | Integrated into `rpg`? | Works with Godot 4.8? | Verdict |
|---|---|---|---|---|---|
| 1 | Godot 4.8 (official) | Yes, `/usr/local/bin/godot` | It is the engine | Yes, `4.8.stable.official.6b1d9928d` | **Keep** |
| 2 | Jolt Physics | Built into Godot 4.8 (Jolt 5.6.0). Separate clone (5.7-dev) is unused | Yes, `3d/physics_engine="Jolt Physics"` | **Yes**, runtime-verified | **Keep the built-in module.** The separate clone is not a dependency |
| 3 | Terrain3D | Built from `main` (1.2.0-dev, `ea9067b`), Linux **debug** library only | Yes, `addons/terrain_3d`, plugin enabled | **Runtime yes. Editor brush UI has a 4.8 bug** | **Keep, with conditions** (pin version, build release and Windows libraries, patch the bug) |
| 4 | Voxel Tools | Source clone (1.7.1-dev). Custom engine build: see §4 | **No** | See §4 | **Recommend dropping** |
| 5 | Effekseer | Main repo (tool source) + EffekseerForGodot4 built for Linux x86-64 | **No** (tested only in a throwaway project) | **Yes** for load/play/render in Compatibility. Forward+ not verified | **Defer.** Default to Godot `GPUParticles3D` |
| 6 | Recast Navigation | Built into Godot 4.8 (Recast 1.6.0). Separate clone unused | Yes, via `NavigationServer3D` (built in) | **Yes**, bake + path query verified | **Keep the built-in module.** The separate clone is not a dependency |
| 7 | awesome-gamedev-agent-skills | 83 skills in `.agents/skills`, symlinked in `.claude/skills` | Yes, referenced by `CLAUDE.md` | Godot skills say "verified on 4.8-stable" | **Keep.** 35 skills are for other engines (noise) |

---

## 1. Godot 4.8

| Check | Result |
|---|---|
| Binary | `/usr/local/bin/godot` → `/opt/godot/Godot_v4.8-stable_linux.x86_64` (138.9 MB, stripped ELF x86-64) |
| Version | `4.8.stable.official.6b1d9928d` |
| Source | Official GitHub release zip `4.8-stable` |
| Build flavour | Standard (GDScript only, **no .NET/C#**), single-precision floats |
| Export templates | **Not installed.** No export possible yet |
| Renderer in project | Forward+ (`config/features` has `"Forward Plus"`; `rendering_method` = `forward_plus`) |

## 2. Jolt Physics

**What it provides:** rigid-body simulation, character and vehicle collision, ray and shape
queries, joints, ragdolls. It is faster and more stable than GodotPhysics3D for large
scenes.

**Evidence** ([`jolt_test.gd`](audit/scripts/jolt_test.gd), [`vehicle_test.gd`](audit/scripts/vehicle_test.gd)):

| Test | Result |
|---|---|
| `project.godot` setting | `3d/physics_engine="Jolt Physics"` ✔ |
| `JoltPhysicsServer3D` registered at runtime | `true` with the project setting. `false` in a control project set to GodotPhysics3D, so the setting really switches the server ✔ |
| 1 m box dropped from 5 m onto a static floor, 3 s | rests at y = 0.980 (GodotPhysics3D control: 0.990), sleeping ✔ |
| `VehicleBody3D`, 1200 kg, 4 wheels, engine_force 3000 N for 5 s | 53.1 m travelled, 71 km/h, upright (dot 1.000) ✔ |
| Engine-bundled Jolt version | 5.6.0 (`e77f175`), per `thirdparty/README.md` of the 4.8-stable source |
| Cloned `jrouwe/JoltPhysics` | 5.7-dev (`e1e237b`). **Not used by anything.** Using it would mean rebuilding Godot |

**Notes:** the 0.02 m resting offset is Jolt's collision margin behaviour, documented in the
`godot-physics` skill. Jolt ignores some joint softness properties. See that skill's Jolt
section before building ragdolls or joints.

## 3. Terrain3D

**What it provides:** clipmap heightmap terrain with sculpting and texture-painting tools in
the editor, up to 32 textures, a foliage/mesh instancer, collision, navmesh source
geometry and holes. Max world 65.5 × 65.5 km, as 1024 regions.

**Evidence** ([`t3d_test.gd`](audit/scripts/t3d_test.gd), [`t3d_mem.gd`](audit/scripts/t3d_mem.gd)):

| Test | Result |
|---|---|
| GDExtension loads in 4.8 | `Terrain3D` class instantiates, `get_version()` = `1.2.0-dev` ✔ |
| Import a 512×512 ramp heightmap | 9.3 ms, 4 regions created ✔ |
| Read height back at x = 200 | 10.00 (expected 10.00) ✔ |
| Jolt sphere dropped on terrain (dynamic collision) | rests at 5.40 = terrain height + radius, and rolls downhill as expected ✔ |
| RAM cost of terrain data | **12.8 MiB per km²** at 1 m vertex spacing (53.5 MiB for 4.19 km²). GPU memory not measurable here; expect a similar order |
| Skill checker `check_godot_project.py` | 0 errors in 103 files |
| Skill compile check (`check_scripts_compile.gd`) | 26 scripts, 0 broken |

**Defects and gaps found:**

1. **Godot 4.8 editor bug.** `addons/terrain_3d/src/double_slider.gd:25,29` read
   `interface/editor/display_scale` and `interface/editor/custom_display_scale`. Godot 4.8
   renamed them to `interface/editor/appearance/...` (`editor_settings.cpp:1328-1329`). The
   editor prints `SCRIPT ERROR: Trying to assign value of type 'Nil' to a variable of type
   'int'` when the Terrain3D panel opens. This affects the brush slider UI only, not
   runtime. It's a two-line fix, either patched locally or taken from upstream.
2. **Only `libterrain.linux.debug.x86_64.so` exists.** `terrain.gdextension` also expects
   `linux.release`, `windows.*` and `macos.*` libraries. **A release export fails to load
   the terrain**, and a Windows artist cannot open the project.
3. **Built from `main` (1.2.0-dev), not a stable tag.** The last stable tag is
   `v1.1.0-stable`. Its compatibility with 4.8 is not verified.
4. **No region streaming.** The docs state streaming is "in progress" (PR #675). Every
   region stays in RAM and VRAM for the whole session. At 12.8 MiB/km²: 16 km² ≈ 205 MiB,
   64 km² ≈ 820 MiB RAM at 1 m spacing, or ≈ 205 MiB at 2 m spacing.

## 4. Voxel Tools (godot_voxel)

**What it provides:** voxel terrain (blocky and smooth/SDF), LOD terrain, runtime
digging and building, procedural generator graphs.

| Check | Result |
|---|---|
| Distribution form | **C++ engine module.** The GDExtension version is listed by the author as unfinished ("Make GDExtension work" in README roadmap) |
| Consequence | Requires **a custom-compiled Godot editor and custom export templates for every platform**, rebuilt on every Godot upgrade |
| Version | `master`, 1.7.1-dev. Last tag `v1.7` (2026-08-20) |
| Custom build | **Dropped (D-01). Not pursued.** For the record: **succeeded**: Godot 4.8-stable + Voxel 1.7.1-dev compiled to `/home/user/repos/godot-src/bin/godot.linuxbsd.editor.x86_64` (170.7 MB, `4.8.stable.custom_build.6b1d9928d`) in 33 min on 4 cores. [`voxel_test.gd`](audit/scripts/voxel_test.gd): `VoxelTerrain` generated a flat SDF world and `VoxelTool.do_sphere` dug it (SDF −2.00 → +2.99) ✔. Terrain3D also runs on this custom build ✔. **No export templates were built**, and the binary is not on `PATH` |
| Integrated into project | **No** |

## 5. Effekseer

**What it provides:** a particle-effect runtime and a separate standalone authoring tool
(Effekseer Editor) that is popular for stylised, anime-style VFX.

Two repositories are involved:

- `repos/Effekseer` (126 MB): the **authoring tool and C++ runtime source**. Not needed to
  use effects in Godot. Artists download the Effekseer Editor binary instead.
- `repos/EffekseerForGodot4` (cloned during this audit to test integration): the **Godot
  plugin**. Built as `libeffekseer.x86_64.so` (template_release, Linux). The 32-bit build
  failed (no 32-bit toolchain) and isn't needed.

**Evidence** ([`efk_test.gd`](audit/scripts/efk_test.gd), [`efk_render_scene.gd`](audit/scripts/efk_render_scene.gd)), in a throwaway copy, **not** in `rpg`:

| Test | Result |
|---|---|
| `EffekseerEmitter3D`, `EffekseerEffect`, `EffekseerSystem` registered | ✔ |
| Import sample `.efkefc` files | ✔. Some demo effects reference textures missing from the demo repo (data issue, not a plugin issue) |
| Load + play an effect, `is_playing()` true | ✔ |
| Draws in Compatibility renderer (software GL) | ✔. Laser, particles and plane effects visible: [screenshot](audit/effekseer_render_compat.png) |
| Effects using custom Effekseer materials (`ef_fire01`) | Only embers drew. Inconclusive (missing demo textures) |
| Forward+ rendering, sorting against Godot transparency, fog, TAA | **Not verified** (no GPU) |
| Plugin built against | godot-cpp synced to **4.6-stable** API (`compatibility_minimum = 4.2`). GDExtension is forward-compatible, and loading in 4.8 is confirmed |

## 6. Recast Navigation

**What it provides:** navmesh generation (Recast) and path queries (Detour).

| Check | Result |
|---|---|
| In Godot 4.8 | Yes: `thirdparty/recastnavigation` **1.6.0** (`6dc1667`) powers `NavigationServer3D` (`modules/navigation_3d`) |
| Runtime bake from colliders | 8 polygons in 14.6 ms (40×40 m floor + wall) ✔ |
| Path around a 30 m wall | 6 points, 45.4 m (straight line 16 m), so the detour is correct ✔ |
| Terrain3D integration | `Terrain3D.generate_nav_mesh_source_geometry()` exists. Terrain is un-navigable until painted "navigable" (Terrain3D docs/navigation.md) |
| Cloned `recastnavigation/recastnavigation` | master `9f4ce64` (2026). **Not used by anything.** Godot's copy is 1.6.0 |

## 7. Game-development skills

| Check | Result |
|---|---|
| Source / version | `gamedev-skills/awesome-gamedev-agent-skills` @ `47ad654` (2026-12-18), installed by `npx skills add` |
| Location | `.agents/skills/` (83 folders). `.claude/skills/` holds 83 symlinks to them. Locked in `skills-lock.json` |
| Composition | 16 Godot · 16 disciplines · 9 genres · 6 workflows · router · **35 for other engines** (Unity 9, Unreal 6, Roblox 8, web 7, others 5) |
| Godot 4.8 currency | Godot skills state "Last verified: 2026-12-16 on Godot 4.8-stable". The bundled checkers ran clean on this project |
| Loaded in the current Claude session | Loaded in new sessions |
| Gaps for this game | No skill for vehicles, open-world streaming, crowds and traffic, cinematics or cutscenes, Terrain3D or Effekseer |
