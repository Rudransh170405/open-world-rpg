# Technical Audit — Open World RPG

**Date:** 2026-12-19 · **Scope:** environment, engine, plugins, modules, skills, project state
**Companion docs:** [Dependency verification](DEPENDENCY_VERIFICATION.md) (evidence) ·
[Architecture](GAME_ARCHITECTURE.md) · [Roadmap](DEVELOPMENT_ROADMAP.md) ·
[Risks and decisions](RISKS_AND_DECISIONS.md)

No project file was changed by this audit. The only additions are the files under `docs/`,
including a `.gdignore` so Godot does not import the evidence scripts.

---

## 1. Executive summary

- **The foundation is sound.** Godot 4.8 runs, Jolt is active, Terrain3D works at runtime
  with Jolt collision, and Godot's built-in navigation (Recast) bakes and paths correctly. A
  `VehicleBody3D` drives under Jolt.
- **Two of the six downloaded repositories are not dependencies at all.** Jolt and
  Recast already ship inside Godot 4.8. The standalone clones are newer, unused source trees.
- **Voxel Tools does not fit this game.** It needs a custom-compiled engine and custom
  export templates forever, and it duplicates Terrain3D. A GTA-style world needs no voxel
  terrain. Recommendation: drop it.
- **Effekseer works but is optional.** It loads, plays and renders in Godot 4.8, but it adds
  a second VFX pipeline, a second authoring tool and an unverified Forward+ path. Default to
  Godot's `GPUParticles3D`, and adopt Effekseer only if the VFX artist works in it.
- **Terrain3D is the right terrain, with three conditions.** It has no streaming (all
  terrain stays resident, about 12.8 MiB RAM per km² at 1 m spacing), it was built from the
  development branch with only a Linux debug library, and its editor brush panel has a Godot
  4.8 bug.
- **The project is an empty shell.** It has no main scene, no commits, no input map, no
  collision layer names, physics interpolation off, and a `CLAUDE.md` that points to a binary
  that does not exist.
- **Hardware targets are unknown,** and no GPU was available for this audit. Every
  rendering and VRAM number in these docs is a budget to verify, not a measurement.

## 2. Environment inspected

| Item | Finding |
|---|---|
| Machine | Linux x86-64 container, 4 cores, 15 GiB RAM, **no GPU**. Not representative of any player or developer machine |
| Godot | `/usr/local/bin/godot` → official `4.8.stable.official.6b1d9928d`, standard (non-.NET), single precision |
| Export templates | none installed |
| Custom Godot + Voxel build | **Dropped (D-01).** Not pursued further. For the record, it was built and working at `/home/user/repos/godot-src/bin/godot.linuxbsd.editor.x86_64` (Linux editor only, no export templates). (the old `CLAUDE.md` pointed to a path that never existed; fixed) |
| Python tooling | SCons 4.11.1 and `zstandard` installed with pip for the source builds |
| Source clones (`/home/user/repos`) | JoltPhysics (56 MB), Terrain3D (88 MB), Effekseer (126 MB), godot_voxel (87 MB), recastnavigation (12 MB), awesome-gamedev-agent-skills (16 MB). Added during setup: EffekseerForGodot4 and godot-src (4.8-stable, for the Voxel build) |

## 3. Project inspection (`/home/user/rpg`)

```
rpg/
├── project.godot          name, features ["4.8","Forward Plus"], Terrain3D plugin enabled, Jolt
├── CLAUDE.md              skills routing + engine notes (one inaccuracy, see below)
├── .gitignore             ".godot/" only
├── skills-lock.json       83 skills pinned to 47ad654
├── addons/terrain_3d/     Terrain3D 1.2.0-dev, Linux debug .so only
├── .agents/skills/        83 skill folders
├── .claude/skills/        83 symlinks → .agents/skills
├── .godot/                editor cache (created by headless runs)
└── docs/                  ← this audit
```

| Area | State | Issue |
|---|---|---|
| Git | Repository initialised on `master`, **0 commits**, everything untracked | No history, no `.gitattributes`, no LFS |
| `project.godot` | 3 sections | No `main_scene` (checker WARNING), no `[input]`, no `[layer_names]`, physics interpolation `false`, occlusion culling `false` |
| `CLAUDE.md` | Routes to the `router` skill (correct) | Stated a Voxel build path that did not exist. **Fixed** after D-01 (2026-12-19) |
| Documentation | none before this audit | — |
| Gameplay code | none | — |
| Scripts | 26 (all Terrain3D editor tools) | All compile (skill check) |

## 4. Verification results (detail in [DEPENDENCY_VERIFICATION](DEPENDENCY_VERIFICATION.md))

| Claim | Status | How |
|---|---|---|
| Jolt is enabled | **Verified** | setting present, `JoltPhysicsServer3D` registered only when set, drop test |
| Terrain3D works | **Verified at runtime**, editor panel bug | heightmap import, height readback, Jolt collision on terrain |
| Voxel Tools integrated and compatible | **Dropped (D-01).** Not integrated. (The custom build compiled and passed a dig test before the decision) | custom engine build |
| Effekseer integrated and compatible | **Compatible, not integrated** | load, play, render (Compatibility renderer, software) in a throwaway project |
| Recast navigation available | **Verified (built-in)** | runtime bake + path query |
| Skills installed | **Verified**, loaded in new sessions | file inventory, skill checkers run |
| Vehicles under Jolt | **Verified** | `VehicleBody3D` drive test |

## 5. Technology evaluation

Rated against the game: a third-person open world with driving, gunplay, many NPCs,
missions, dialogue and cinematics.

### Godot 4.8 (engine)
- **Provides:** the renderer (Forward+), animation (AnimationTree, IK modifiers such as
  `TwoBoneIK3D` and `LookAtModifier3D`, retargeting), audio (`AudioStreamInteractive`),
  navigation, threaded resource loading, `WorkerThreadPool`, visibility ranges (HLOD),
  occlusion culling, and physics interpolation. All of these classes were confirmed present.
- **Fit:** good for a mid-scale open world built carefully. It has **no built-in world
  partition or streaming**, no HLOD baker, no crowd or traffic system and no sequencer
  beyond `AnimationPlayer`. Those must be built (see Architecture).
- **Risks:** single-precision floats limit precision far from the origin (about 0.5 mm at
  4 km, 1 mm at 8 km). Large-world coordinates need a custom double-precision build of the
  engine and every GDExtension.

### Jolt Physics
- **Provides:** fast, stable 3D rigid bodies, ray and shape queries, vehicles and ragdolls.
- **Installed:** yes, as Godot's built-in module (Jolt 5.6.0). **Works with 4.8:** yes.
- **Fit:** right for vehicles, props and ragdolls in a dense world.
- **Risks:** low. Known behaviour differences (joint softness ignored, collision margins,
  ray `face_index`) are documented in the `godot-physics` skill.
- **The standalone clone is unnecessary.** It could only be used by rebuilding Godot.

### Terrain3D
- **Provides:** editable, painted, clipmap-LOD terrain up to 65.5 km per side, an instancer
  for foliage and rocks, collision, holes and navmesh source geometry.
- **Installed:** yes. **Works with 4.8:** runtime yes, editor brush panel has a defect.
- **Fit:** strong for countryside, hills and coast. Cities sit on flattened terrain
  regions, with roads and buildings as meshes.
- **Risks:** (1) **no streaming**, so world size is capped by memory; (2) development-branch
  build; (3) platform libraries must be built and versioned; (4) GDExtension ABI must be
  rebuilt for each Godot minor upgrade; (5) a single-maintainer-team project.

### Voxel Tools
- **Provides:** destructible and diggable voxel terrain, caves, procedural generator graphs.
- **Installed:** source only. **Dropped (D-01).** A custom engine build compiled and passed a dig test, but is not pursued.
- **Fit: poor.** Hand-crafted open-world cities and countryside are heightmap and mesh
  content. Caves and tunnels can be meshes, or holes punched in Terrain3D.
- **Risks: high.** Every developer and CI job needs the custom editor, every platform
  needs custom export templates, every Godot upgrade becomes a rebuild project, and the
  plugin version is unfinished. It overlaps Terrain3D (two terrain systems).

### Effekseer
- **Provides:** a mature, artist-friendly VFX tool and runtime with many ready-made
  effects.
- **Installed:** plugin built for Linux only. **Works with 4.8:** yes (load, play,
  Compatibility render).
- **Fit:** optional. Godot's `GPUParticles3D` plus shaders cover muzzle flashes, impacts,
  smoke, fire, rain and sparks, with collision, attractors, and native sorting and fog.
- **Risks: medium.** A third-party render path (draw order with Godot transparency, fog,
  TAA and FSR is unverified on Forward+), per-platform native libraries, and a separate
  editor tool for artists.

### Recast Navigation
- **Provides:** navmesh baking and pathfinding through `NavigationServer3D`.
- **Installed:** built into Godot (Recast 1.6.0). **Works:** yes.
- **Fit:** right for pedestrians and on-foot NPCs. **Not** the right tool for road
  traffic, which follows a lane graph.
- **Risks:** large-world baking must be chunked per cell and done offline.
- **The standalone clone is unnecessary.**

### awesome-gamedev-agent-skills
- **Provides:** 83 agent playbooks with verification scripts. The 16 Godot skills are
  current for 4.8, and their checkers ran clean on this project.
- **Fit:** useful for disciplined implementation. `godot-physics`, `godot-resources`,
  `save-systems`, `game-ai`, `rpg`, `performance-optimization` and
  `godot-gdscript-headless-testing` shaped the architecture.
- **Risks:** low. 35 skills are for other engines (context noise only). There are gaps
  (vehicles, streaming, crowds, cinematics), so those areas rely on this architecture doc.

## 6. Overlaps and unnecessary items

| Overlap | Resolution |
|---|---|
| Jolt clone vs Godot's built-in Jolt | Use the built-in module. Delete or archive the clone (reference only) |
| Recast clone vs Godot's built-in Recast | Use `NavigationServer3D`. Delete or archive the clone |
| Voxel Tools vs Terrain3D (two terrain systems) | Keep Terrain3D, drop Voxel Tools |
| Effekseer vs `GPUParticles3D` (two VFX pipelines) | Default to `GPUParticles3D`. Effekseer only by explicit decision |
| `repos/Effekseer` (tool source) vs `EffekseerForGodot4` (plugin) | Only the plugin is ever needed in the project. The tool source is not |
| `.agents/skills` + `.claude/skills` | Same files (symlinks). Fine. Consider removing the non-Godot skills to cut noise |

## 7. Required corrections before production (none applied; awaiting approval)

1. Correct `CLAUDE.md` (Voxel binary path, plugin status).
2. Decide Terrain3D version: pin to a commit or tag, patch `double_slider.gd`, build
   `linux.release`, `windows.debug/release` (and macOS if needed).
3. Set `application/run/main_scene`, named physics layers, the input map, and physics
   interpolation.
4. First commit, `.gitattributes` with Git LFS for binary assets, and a CI headless test job.
5. Install export templates (or custom ones, if a custom engine is kept).
6. Collect hardware targets (see [Architecture §6](GAME_ARCHITECTURE.md#6-technical-targets)).
