# Game Architecture — Open World RPG

**Status:** proposal, awaiting approval · **Date:** 2026-12-19 · **Engine:** Godot 4.8 (standard build), GDScript, Jolt
Related: [Technical audit](TECHNICAL_AUDIT.md) · [Roadmap](DEVELOPMENT_ROADMAP.md) · [Risks and decisions](RISKS_AND_DECISIONS.md)

Nothing here exists in code yet. This is the target shape. Numbers marked **[A]** are
assumptions to be confirmed by measurement or by the open decisions in
[RISKS_AND_DECISIONS](RISKS_AND_DECISIONS.md).

---

## 1. Principles

1. **Data, not objects, is the truth.** Definitions are `Resource` files (`*Def`). Runtime
   state is plain data owned by a small number of stores. Nodes are disposable views that
   are built from data when a world cell loads, and thrown away when it unloads.
2. **One pawn model for player and NPC.** A *controller* (player input or AI) produces an
   *intent*. A *pawn* (character or vehicle) executes it. NPCs drive cars and shoot guns
   through exactly the same code as the player.
3. **Composition over inheritance.** Actors are scenes assembled from small component
   nodes (health, hurtbox, inventory, interaction). There is no deep `Enemy → Soldier →
   Sniper` class tree.
4. **Signals up, calls down, a bus only across domains.** See §5.6.
5. **Everything has a level of detail.** Rendering, AI, animation, physics and audio each
   degrade with distance under an explicit budget.
6. **GDScript by default, C++ only on evidence.** A system moves to a GDExtension only after
   a profiler shows it over budget and an algorithmic fix has been tried.
7. **Every system is testable headless.** Logic lives in classes that can run in a
   `SceneTree` test without a renderer.

## 2. Runtime layers

```
┌──────────────────────────────────────────────────────────────────────┐
│ UI layer         HUD · menus (screen stack) · map · dialogue/subtitle │  reads state, sends commands
├──────────────────────────────────────────────────────────────────────┤
│ Narrative        MissionDirector · DialogueRunner · CutscenePlayer    │  orchestrates gameplay
├──────────────────────────────────────────────────────────────────────┤
│ Gameplay         Controllers → Pawns (Character, Vehicle)             │
│                  Components: Health, Hurtbox, Inventory, Stats,       │
│                  Interaction, Faction, WeaponHolder                   │
│                  Simulation: Population, Traffic, Combat, Wanted      │
├──────────────────────────────────────────────────────────────────────┤
│ World            WorldStreamer (cells) · Terrain3D · TimeOfDay ·      │
│                  Weather · Navigation regions · Road graph            │
├──────────────────────────────────────────────────────────────────────┤
│ Core services    Events · GameFlow · Save · Settings · Input contexts │  no gameplay knowledge
│ (autoloads)      · Audio · UIRouter · Log                             │
├──────────────────────────────────────────────────────────────────────┤
│ Engine           Godot 4.8 · Jolt · NavigationServer3D (Recast) ·     │
│                  Terrain3D (GDExtension)                              │
└──────────────────────────────────────────────────────────────────────┘
Dependencies point DOWN only. Core never references gameplay types.
```

### 2.1 Top-level flow (GameFlow state machine)

```
Boot → Splash → MainMenu ⇄ Settings
                 │ new/continue
                 ▼
             Loading ──► InWorld ⇄ Paused
                 ▲        │  ▲
                 │        ▼  │
                 └──── Cutscene / Dialogue (sub-states that suspend player control)
```

`GameFlow` owns `get_tree().paused`, the active input context and screen pushes. No other
system pauses the game.

### 2.2 Main scene tree (in-world)

```
Main (Node)                         ← main_scene, persists for the session
├── World (Node3D)                  ← world.gd: owns streaming and simulation for this map
│   ├── Environment                 WorldEnvironment, Sun, TimeOfDay, Weather
│   ├── Terrain3D                   all regions resident (no streaming in Terrain3D)
│   ├── Cells (Node3D)              WorldStreamer adds/removes cell scenes here
│   ├── Navigation (Node3D)         per-cell NavigationRegion3D instances
│   ├── Simulation (Node)           PopulationManager, TrafficManager, CombatDirector, Wanted
│   ├── Actors (Node3D)             spawned characters and vehicles (pooled)
│   ├── Missions (Node)             active mission scenes
│   └── CameraRig                   single camera director (top_level)
└── UIRoot (CanvasLayer)            HUD + screen stack
```

## 3. Systems

Each block lists **responsibility**, **owns**, **talks to** and **key decisions**.

### 3.1 Input management
- **Responsibility:** turn devices into named actions; switch action contexts.
- **Owns:** the `InputMap` (actions named by intent: `move`, `look`, `sprint`, `jump`,
  `aim`, `fire`, `interact`, `enter_vehicle`, `accelerate`, `brake`, `handbrake`,
  `steer`...), the context stack (`OnFoot`, `Aiming`, `Vehicle`, `Menu`, `Dialogue`,
  `Cutscene`), rebinding saved to `user://input.cfg`, and the last-used device for glyphs.
- **Talks to:** `PlayerController` reads actions **only through** `InputContexts` and
  never reads raw keys.
- **Decisions:** a radial deadzone plus response curve on sticks; buffered presses in
  game time (`input-systems` skill); keyboard and gamepad parity from day one; physical
  key codes for AZERTY safety.

### 3.2 Player controller and pawns
- **`Controller` (Node):** `PlayerController` or `AIController`. Each physics tick it
  writes a `PawnIntent` (move vector in camera space, look target, action flags). It
  *possesses* exactly one pawn at a time.
- **`CharacterPawn` (CharacterBody3D):** a `CharacterMotor` sub-node handles ground,
  air, slope, step-up, swim and climb states (hierarchical FSM). It turns intent into
  velocity and calls `move_and_slide()` in `_physics_process`.
- **Enter/exit vehicle:** the controller swaps possession (character → vehicle), the
  character becomes a passenger attachment and the camera mode changes. The same code path
  serves NPC drivers.
- **Decisions:** `CharacterBody3D`, not a `RigidBody3D` character (deterministic
  control); physics interpolation **on**; the controller never touches animation directly.

### 3.3 Camera system
- **Responsibility:** one `Camera3D` owned by `CameraRig`, driven by stacked *camera
  behaviours* with blending: `OrbitFollow` (on foot, `SpringArm3D` collision), `OverShoulder`
  (aim), `VehicleChase` (speed-based distance and FOV), `Cinematic` (animated),
  `Scripted` (mission shots).
- **Rules:** follow the target's **interpolated** transform in `_process`; smooth with
  `1 - exp(-rate*dt)`; pitch clamped to about -80°/+45°; shake added last as an offset;
  hard cut and smoothing reset on teleport (`camera-systems` skill).
- **Talks to:** reads the possessed pawn and the input `look` action. `CutscenePlayer`
  takes ownership through a priority stack.

### 3.4 Character animation
- **Pipeline:** one humanoid skeleton (`SkeletonProfileHumanoid`) with retargeting at
  import, so every character shares one `AnimationLibrary`.
- **Runtime:** `AnimationTree` with a locomotion state machine (`BlendSpace2D` for
  strafe/aim, `BlendSpace1D` for run speed), an upper-body layer (aim, fire, reload) using
  filters, and one-shots for hit reactions. Driven by **gameplay state**, not by input.
- **Procedural:** `TwoBoneIK3D` feet on slopes, `LookAtModifier3D` heads, hand IK on
  weapons and steering wheels, `PhysicalBoneSimulator3D` ragdoll on death (Jolt).
- **Animation LOD:** near: full tree every frame; mid: tree advanced at reduced rate
  (manual `advance()`); far: no `AnimationTree`, baked vertex-animation crowd impostors (§3.8).
- **Root motion:** off for locomotion (code-driven velocity); on only for authored
  actions (vaults, takedowns).

### 3.5 Vehicle framework
- **`VehiclePawn`** wraps the physics body plus `VehicleDef` data (mass, engine curve,
  gears, grip, seats, damage). Seats are `Marker3D`s with enter/exit animations.
- **Physics model:** start on `VehicleBody3D` (verified under Jolt: 71 km/h in 5 s, stable).
  Evaluate a custom raycast-suspension `RigidBody3D` once handling is tested
  (decision D-05).
- **Vehicle LOD:** *Physical* (within about 150 m **[A]**, full Jolt body); *Kinematic*
  (traffic beyond that, following lane splines with no physics body); *Parked* (frozen body
  or just a mesh).
- **Traffic** uses a **road lane graph** (`Curve3D` lanes, junction nodes, `AStar3D` over
  junctions), authored with the city. It does not use the navmesh.

### 3.6 Physics and collision
- **Engine:** Jolt, 60 Hz tick **[A]**, `max_physics_steps_per_frame` 8 (default),
  interpolation on.
- **Named layers** (in `project.godot [layer_names]`):

| Bit | Name | Is | Scans (mask) |
|---|---|---|---|
| 1 | `world_static` | buildings, props baked static | — |
| 2 | `terrain` | Terrain3D | — |
| 3 | `world_dynamic` | physics props, debris | 1,2,3,5,6 |
| 4 | `player` | player character | 1,2,3,5,6,10 |
| 5 | `npc` | NPC characters | 1,2,3,4,5,6 |
| 6 | `vehicle` | vehicles | 1,2,3,4,5,6 |
| 7 | `hitbox` | Area3D damage sources | 8 |
| 8 | `hurtbox` | Area3D receivers on actors | — |
| 9 | `interactable` | doors, pickups, NPC talk zones | — |
| 10 | `trigger` | mission and streaming volumes | 4 |
| 11 | `projectile` | slow projectiles (rockets) | 1,2,3,5,6,8 |
| 12 | `camera_block` | geometry the camera collides with | — |

- **Rules:** bullets are **ray queries**, not bodies; static world uses the simplest
  shapes (boxes and convex; trimesh only for terrain-like meshes); sleeping on; props far
  from the player are frozen or replaced by static meshes.

### 3.7 Combat framework and weapons
- **Damage pipeline:** `DamageEvent` (amount, type, source id, hit point, impulse) →
  `Hurtbox` (body-part multiplier) → `HealthComponent` → `StatsComponent` modifiers
  (armour uses the ratio formula `dmg*K/(K+def)` from the `rpg` skill) → signals `damaged`
  and `died` → upward to the actor, with cross-domain facts sent to `Events`.
- **Weapons:** a `WeaponDef` resource (fire mode, rate, damage curve over distance, spread,
  recoil pattern, magazine, ammo type, projectile or hitscan, VFX and SFX refs) plus a
  `WeaponInstance` (ammo, attachments, condition). The `WeaponHolder` component on a pawn
  owns the equipped instance and exposes `fire()`, `reload()` and `aim()` to *any* controller.
- **Hit detection:** hitscan through `PhysicsDirectSpaceState3D.intersect_ray` against
  `world_static | terrain | hurtbox` from the camera-aligned aim ray, corrected from the
  muzzle; projectiles pooled.
- **Melee:** animation-timed hitbox windows through Call Method tracks.
- **CombatDirector:** limits how many NPCs attack the player at once (attack tokens), so
  fights stay readable and cheap.

### 3.8 NPC architecture, AI and navigation
- **Layers** (`game-ai` skill): *perceive* (sensor at 5–10 Hz writes the blackboard:
  target, last known position, heard-at) → *decide* (hierarchical FSM: Ambient, Alert,
  Combat, Flee, Dead; behaviour trees inside Combat when transitions stop fitting one
  screen) → *path* (`NavigationAgent3D` / lane graph) → *steer* → *animate*.
- **Simulation tiers** (the population budget):

| Tier | Range **[A]** | Representation | AI rate | Physics | Animation |
|---|---|---|---|---|---|
| T0 Hero | < 40 m or in combat | full actor scene | 10 Hz decide, perceive 5–10 Hz | `CharacterBody3D` | full `AnimationTree` |
| T1 Near | 40–120 m | full actor, reduced | 2–4 Hz | kinematic on navmesh | tree at 15 Hz |
| T2 Far | 120–400 m | `MultiMesh` crowd impostor | path follow only | none | vertex animation texture |
| T3 Virtual | off-screen / beyond | data record only | schedule ticks (1/s) | none | none |

- **PopulationManager:** spawns and despawns by zone density tables (time of day, district)
  with a hard actor budget **[A: 40 T0+T1 pedestrians, 25 physical vehicles]**. It promotes
  and demotes tiers with hysteresis, and spawns behind the camera.
- **Persistence:** ambient NPCs are disposable. *Named* NPCs (quest-givers, vendors) have a
  stable `persistent_id`, a schedule and a saved state.
- **Navigation:** one `NavigationRegion3D` per world cell, **baked offline** by a tool
  script (Terrain3D `generate_nav_mesh_source_geometry()` + cell meshes), loaded with the
  cell and stitched by edge connection. No runtime baking except small dynamic obstacles.
- **Factions:** a relation matrix (`FactionDef`) read by perception to pick hostility.

### 3.9 Mission framework
- **`MissionDef`** (resource): id, prerequisites (flags, level, time window), giver,
  ordered or parallel **objectives** (`GoTo`, `Kill`, `Collect`, `Deliver`, `Drive`,
  `Escort`, `Talk`, `Survive`, `Custom`), fail conditions, rewards, and the mission scene to
  load.
- **`MissionDirector`** (world node): availability (`Locked → Available → Active →
  Completed/Failed`), loads the mission scene (spawners, triggers, cutscene refs) into
  `Missions`, evaluates objectives from `Events`, and **cleans up everything it spawned** on
  fail or abort.
- **State saved:** mission status and each objective's counters (not just "completed").
- **Free-roam content** (side activities, random encounters) uses the same objective types.

### 3.10 Dialogue framework
- **Runtime:** `DialogueRunner` (core-agnostic) yields `Line(speaker, line_id, vo)`,
  `Choices`, `Command` or `End`. The UI renders lines and choices; game commands are
  dispatched to registered handlers (`give_item`, `start_mission`, `set_flag`).
- **Variables** live in `WorldState` (shared with missions and saves), never in the UI.
- **Line IDs and string tables from day one** (`tr()`), with voice-over keyed by line ID.
- **Barks:** a separate, cheap system (context tags + cooldowns) for combat callouts and
  ambient chatter.
- **Authoring format:** decision D-07 (custom resource graph vs the Dialogue Manager addon).
  Yarn Spinner for Godot needs C#, which this project does not use.

### 3.11 Cinematic system
- **Cutscene = scene file** with an `AnimationPlayer` holding camera tracks, actor
  transform and animation tracks, audio tracks and Call Method tracks (dialogue lines,
  VFX, events).
- **Role binding:** cutscene actors are *roles* bound at play time to live NPCs or
  spawned stand-ins, so the world state stays continuous.
- **`CutscenePlayer`:** enters `GameFlow.Cutscene` (input context `Cutscene`, HUD hidden,
  letterbox), takes camera priority, supports skip (seek to end and apply the end state),
  and restores control. In-engine only; no pre-rendered video by default.

### 3.12 Inventory and RPG systems
- **Stats** (`rpg` skill): base attributes stored; derived stats computed from a
  **modifier stack** (flat, then additive %, then "more" multipliers), removed **by
  source id**. One rule for current HP when max HP changes.
- **Items:** an `ItemDef` (template, shared) and an `ItemInstance` (unique id, stack
  count, durability, rolled affixes). Inventory and equipment hold instances; saves hold
  instance data plus def ids.
- **Progression:** XP table tuned from minutes-per-level targets, quest XP sized to keep
  the critical path at level; skills and perks as modifier sources.
- **Economy:** currencies as stats on the player profile; shops are `ShopDef` data.
- **Verification:** a balance script prints per-level hits-to-kill and time-to-level and
  fails outside targets; an equip/unequip round-trip test on every item.

### 3.13 World management and streaming
See §6.3 for numbers.
- **Grid:** square cells of **256 m [A]**, aligned with Terrain3D regions. Each cell is
  a folder `world/cells/x_z/` with `cell.tscn` (static content), `cell_hlod.tscn` (merged
  proxy), `cell_nav.res` (baked navmesh) and `cell_data.tres` (spawn tables, POIs).
- **Rings** around the streaming focus (player or camera):
  - *Active* (current cell + 8 neighbours): full content, physics, AI.
  - *Visual* (to 3 cells **[A]**): static rendering only; dynamic props frozen.
  - *Far*: HLOD proxy per cell, plus terrain, always loaded.
- **Loading:** `ResourceLoader.load_threaded_request` per cell; instantiate off-tree;
  `add_child` in **time-sliced batches (≤ 2 ms per frame [A])**; unload with hysteresis
  (load at radius R, unload at R + 1 cell).
- **Persistence of world changes:** a per-cell delta in `WorldState`
  (`{cell: {object_id: state}}`: destroyed, looted, opened), applied after cell load.
- **Origin and precision:** keep the playable world within **±4 km of the origin [A]**
  (≈ 0.5 mm float precision at the edge). No origin shifting at first; double precision is
  decision D-04.

### 3.14 Environment and weather
- **TimeOfDay:** game clock (configurable minutes per day), drives sun and moon rotation
  and colour, sky, ambient, street-light groups, and NPC schedules (through `Events.hour_changed`).
- **Weather:** `WeatherDef` presets (fog density, cloud cover, rain or snow rate, wind,
  wetness) blended over time; rain particles follow the camera; global shader uniforms
  (`wetness`, `wind_dir`, `wind_strength`) feed materials and foliage.
- **Lighting:** dynamic sun required (day/night), so no world-wide `LightmapGI`; dynamic
  GI choice is decision D-08 and needs GPU profiling.

### 3.15 Audio
- **Buses** (`audio-design`): `Master ← Music ← MusicDuck`, `SFX` (`World`, `Weapons`,
  `Vehicles`, `Footsteps`), `Ambience`, `Voice`, `UI`. Every player is on a bus; sliders
  map to dB through a squared curve.
- **Pools:** `AudioStreamPlayer3D` pool with per-category polyphony caps and distance
  culling; randomizer streams for footsteps and impacts.
- **Music:** `AudioStreamInteractive` for exploration, combat and chase states; ducking
  under voice through the `MusicDuck` bus.
- **Vehicles:** layered engine loops pitched by RPM.
- **Ambience:** zone emitters per cell, swapped by time of day and weather.

### 3.16 UI
- **`UIRouter`** autoload: a screen stack (push, pop, replace); only the top takes input;
  focus restored on pop; gamepad navigable; reference resolution 1920×1080 with `expand`.
- **HUD** is event-driven (health, ammo, wanted, objective, minimap) and never polls
  gameplay nodes.
- **Map and minimap:** pre-rendered map texture per district plus markers. No second
  live camera **[A]**.
- **Localization** via `tr()` everywhere; text containers sized to content.

### 3.17 Save and load
- **`SaveService`** (`save-systems` skill): JSON with an integer `version`; step-by-step
  migrations; atomic write (temp, `.bak`, rename); slots + autosave at safe boundaries
  (mission start and end, sleeping, entering an interior), throttled.
- **Contents:** `PlayerProfile` (stats, XP, currencies), inventory and equipment instances,
  `WorldState` (flags, dialogue variables, cell deltas, named NPC states), `MissionState`,
  time of day and weather, player transform plus vehicle, settings saved separately.
- **Collection:** stores serialize themselves; in-world nodes that persist implement
  `get_save_data()` / `apply_save_data()` and carry a `persistent_id` (group `saveable`).
  **No node paths in saves.**
- **Loading** goes through `GameFlow.Loading`: apply stores → stream cells around the saved
  position → apply cell deltas → spawn the player → fade in.

### 3.18 Interaction between systems (key flows)

```
Player shoots NPC:
 PlayerController ─intent─► CharacterPawn ─► WeaponHolder.fire() ─ray─► Hurtbox(NPC)
   ─► HealthComponent.damaged ─► AIController (perception: attacked) ─► Combat state
   ─► Events.npc_killed(id, killer) ─► MissionDirector (Kill objective) · Wanted · Stats(XP) · HUD

Player enters car:
 Interaction(enter_vehicle) ─► PlayerController.possess(VehiclePawn) ─► InputContexts.push(Vehicle)
   ─► CameraRig.set_mode(VehicleChase) ─► Audio(engine loop) ─► HUD(vehicle widgets)

Cell load:
 WorldStreamer(focus moved) ─► threaded load ─► time-sliced add ─► NavigationRegion3D enabled
   ─► WorldState.apply_cell_delta(cell) ─► PopulationManager(spawn table) ─► Events.cell_loaded
```

## 4. Autoloads (in order)

| # | Name | Responsibility | Must NOT |
|---|---|---|---|
| 1 | `Log` | levelled logging, categories, on-screen debug toggle | — |
| 2 | `Settings` | user settings (graphics, audio, controls), `user://settings.cfg` | hold game progress |
| 3 | `Events` | typed cross-domain signals (catalogue §5.6) | contain logic or state |
| 4 | `InputContexts` | action context stack, rebinding, device tracking | know about pawns |
| 5 | `GameFlow` | top-level state machine, pause, scene changes, loading screen | contain gameplay rules |
| 6 | `SaveService` | slots, serialization, migration, atomic IO | know concrete gameplay classes (stores register with it) |
| 7 | `Audio` | buses, pools, music state | — |
| 8 | `UIRouter` | screen stack, focus | — |

Gameplay stores (`WorldState`, `PlayerProfile`, `MissionState`) are **children of
`World`**, not autoloads, so a world can be torn down and rebuilt cleanly. They register
with `SaveService` when created.

## 5. Project conventions

### 5.1 Folder structure

```
res://
├── addons/                 third-party only (terrain_3d, [effekseer]); never edited except pinned patches
├── core/                   autoloads + framework, no gameplay knowledge
│   ├── events/ flow/ save/ settings/ input/ audio/ ui_router/ log/ util/
├── gameplay/               feature folders: scene + script + local resources together
│   ├── actors/             character_pawn, components/ (health, hurtbox, inventory, stats, ...)
│   ├── controllers/        player/, ai/ (fsm, sensors, behaviours)
│   ├── vehicles/
│   ├── combat/             damage, weapons/, combat_director
│   ├── rpg/                stats, items, progression, shops
│   ├── interaction/
│   ├── missions/           director, objectives/, mission scenes
│   ├── dialogue/           runner, barks
│   ├── cinematics/
│   └── simulation/         population, traffic, wanted
├── world/
│   ├── main_world.tscn
│   ├── terrain/            Terrain3D data directory + assets
│   ├── cells/<x_z>/        cell.tscn, cell_hlod.tscn, cell_nav.res, cell_data.tres
│   ├── roads/              lane graph data
│   └── environment/        time_of_day, weather, sky
├── data/                   definitions only (.tres): items/ weapons/ vehicles/ npcs/ factions/ missions/ dialogue/ weather/
├── assets/                 imported source art by type: characters/ props/ buildings/ vehicles/ animations/ textures/ materials/ audio/ vfx/ fonts/
├── ui/                     screens/ hud/ widgets/ theme/
├── tests/                  unit/ integration/ perf/ + runner.gd
├── tools/                  @tool scripts: cell baker, HLOD baker, nav baker, validators
└── docs/                   (.gdignore'd)
```

### 5.2 Scene organisation
- One root script per scene; scenes are small and composable (`godot-nodes-scenes`).
- An actor scene is a body root, then components as children, then visuals and a
  `CollisionShape3D`.
- Cell scenes contain **only static and placed content**. Spawners reference definitions;
  they never embed live NPCs.
- Use `%UniqueName` for deep internal references and `@export` for wiring between scenes.
  Never use `get_node("../../..")`.

### 5.3 Naming
| Thing | Convention | Example |
|---|---|---|
| Files and folders | `snake_case` | `character_pawn.gd`, `character_pawn.tscn` |
| `class_name` | `PascalCase` | `CharacterPawn`, `WeaponDef` |
| Definition resources | `<Thing>Def` class; file `<id>.tres` | `data/weapons/pistol_9mm.tres` |
| Nodes in scenes | `PascalCase` | `HealthComponent`, `CameraRig` |
| Signals | past tense, `snake_case` | `damaged`, `mission_completed` |
| Private members | leading `_` | `_velocity` |
| Constants and enums | `UPPER_SNAKE` | `MAX_SEATS` |
| Ids | `StringName`, lowercase, dotted namespaces | `&"weapon.pistol_9mm"` |
| Groups | namespaced | `&"rpg.saveable"`, `&"ai.npc"` |

Static typing everywhere (`godot-gdscript`); warnings that the default project treats as
errors stay errors.

### 5.4 Resource management
- Definitions are `Resource` subclasses saved as text `.tres` (diffable). Large generated
  data (navmesh, HLOD, terrain) is binary `.res`.
- **Duplicate before mutating** a shared definition (`godot-resources`). Runtime instances
  are separate classes (`ItemInstance`), not mutated defs.
- `preload` only for small, always-needed resources. Everything per-cell or per-mission is
  loaded with threaded loading.
- Import presets: VRAM-compressed textures, mipmaps on, LOD generation on meshes,
  Ogg Vorbis for music and ambience, WAV for short SFX.

### 5.5 Autoload architecture
See §4. Rule: an autoload is allowed only if it is genuinely global and has no
per-world state. Everything else lives under `World` and is found through an explicit
reference or a typed registry on `World`.

### 5.6 Signals and events
- **Local:** a child emits, its owner connects. A parent calls methods on children it owns.
- **Groups:** broadcast to categories (`call_group` only for idempotent, optional calls).
- **`Events` bus:** only **facts** that several domains care about, typed and
  catalogued in `core/events/events.gd`:
  `player_spawned(pawn)`, `possession_changed(controller, pawn)`, `actor_damaged(id, event)`,
  `actor_killed(id, killer_id)`, `item_acquired(item_id, count)`, `mission_state_changed(id, state)`,
  `objective_updated(mission_id, objective_id, progress)`, `dialogue_started(id)`,
  `dialogue_ended(id)`, `crime_committed(type, position, perpetrator_id)`,
  `cell_loaded(cell)`, `cell_unloaded(cell)`, `hour_changed(hour)`, `weather_changed(id)`.
- **Never** request or command through the bus ("please spawn X"). Commands are method calls
  on the owning service.

### 5.7 Data-driven configuration
- All tunables live in `*Def` resources or a feature's `*_config.tres`. **No magic numbers
  in gameplay scripts.**
- Every def has a stable `id` and a validator (`tools/validate_data.gd`) run in CI: unique
  ids, references resolve, ranges are sane.

### 5.8 Dependency boundaries
- `core/` imports nothing from `gameplay/`, `world/` or `ui/`.
- `gameplay/` features talk through components, signals, `Events` and defs. A feature may
  import another feature's **public** class (`class_name`) but never its internals.
- `ui/` reads state through signals and initial getters, and acts through commands.
- `data/` defs reference assets and other defs, never world cells or scenes with gameplay
  state.
- `addons/` is third-party. Wrap third-party APIs (Terrain3D, Effekseer) behind a thin
  adapter in `world/` or `gameplay/` so a replacement touches one file.

### 5.9 Testing strategy
| Level | Tool | Runs | Examples |
|---|---|---|---|
| Static | skill checkers: `check_godot_project.py`, `check_scripts_compile.gd`, data validator | every commit (CI) | broken paths, parse errors, bad def references |
| Unit | headless `SceneTree` runner (`godot-gdscript-headless-testing`), exits non-zero on failure | every commit | stat modifiers, damage formula, save migration, objective logic, dialogue graph validation |
| Integration | headless scenes, fixed FPS | every commit | character lands on terrain, enter/exit vehicle, cell load/unload leaves no orphans, save → load round trip |
| Performance | `frame_stats.gd`-style harness on a fixed route (`performance-optimization`) | nightly + before merge of engine-level changes | p95 frame time in a benchmark district (CPU side headless; GPU on target hardware) |
| Manual | playtest checklist per milestone | milestone end | feel, readability |

Each runner is verified by breaking one assertion and watching CI go red.

### 5.10 Git workflow
- **Trunk-based:** `main` always opens and passes CI; short-lived `feature/<topic>`
  branches; squash-merge through pull requests.
- **Git LFS** for `*.glb *.gltf *.fbx *.blend *.png *.jpg *.exr *.hdr *.wav *.ogg *.mp3
  *.res *.so *.dll *.dylib`.
- `.gitignore`: `.godot/`, `*.tmp`, export output, `user://` copies.
- **Pinned third-party:** Terrain3D (and Effekseer if adopted) at a recorded commit, with a
  `addons/<name>/PINNED.md` listing version, local patches and build commands.
  GDExtension binaries are built by CI for each platform and committed through LFS, so
  artists never compile.
- Commit messages: imperative, with the feature area prefix (`vehicles: add seat enter
  animation`).

## 6. Technical targets

### 6.1 Hardware information still required
Nothing below can be finalised without:
1. **Target platforms:** PC only (Windows? Linux? Steam Deck?), and whether consoles are
   planned (Godot console ports go through licensed third parties).
2. **Minimum and recommended PC spec:** GPU model and VRAM, CPU cores and threads, system
   RAM, storage (SSD required?).
3. **Target resolutions and upscaling** (1080p, 1440p, 4K; FSR 2 or TAA acceptable?).
4. **Developer machines** (OS, GPU), because the GDExtension builds and editor
   performance depend on them.
5. **Team size and disciplines**, which bound world size and content volume more than
   the tech does.

### 6.2 Frame rate and rendering
- **Target:** 60 FPS at "recommended" spec, at 1080p with upscaling allowed; **floor**:
  stable 30 FPS at "minimum" spec. **[A]**, pending §6.1.
- **CPU frame budget at 60 FPS (16.67 ms)** **[A]**: gameplay scripts 3 ms · AI and
  simulation 2 ms · physics 3 ms · animation 2 ms · streaming main-thread work 1.5 ms ·
  UI 1 ms · render submit and culling 3 ms · slack 1.2 ms.
- **Renderer:** Forward+ (Vulkan / D3D12). Mobile and Compatibility are out of scope.
- **Lighting:** one shadowed directional sun with 4 cascades, tuned distances; few
  shadowed omni/spot lights near the camera; emissive and unshadowed lights for city night.
  Dynamic GI: D-08.
- **Culling:** occlusion culling **on** (baked occluders per cell), visibility ranges on
  every placed mesh, automatic mesh LOD.

### 6.3 World partitioning and streaming
- Cell 256 m **[A]**; active ring 3×3 cells (768 m); visual ring to 3 cells (1.8 km);
  HLOD beyond.
- **Terrain memory is resident:** 12.8 MiB RAM per km² at 1 m vertex spacing (measured).
  The world size decision follows from that:

| Playable area | Vertex spacing 1 m | Vertex spacing 2 m |
|---|---|---|
| 4 × 4 km (16 km²) | ≈ 205 MiB RAM | ≈ 51 MiB |
| 8 × 8 km (64 km²) | ≈ 820 MiB RAM | ≈ 205 MiB |

  VRAM of a similar order **[A]**, not measured (no GPU). Recommendation: **start with a
  4 × 4 km world at 1 m spacing**, centred on the origin.

### 6.4 NPC simulation
Tiered as in §3.8. Starting budgets **[A]**: ≤ 15 T0, ≤ 40 T0+T1 pedestrians,
≤ 300 T2 impostors, ≤ 25 physical vehicles + ≤ 60 kinematic traffic cars. Tune on target
hardware.

### 6.5 LOD strategy
| Domain | Near | Mid | Far |
|---|---|---|---|
| Meshes | full + auto LOD | auto LOD | HLOD merged proxy per cell |
| Terrain | Terrain3D clipmap (built in) | — | — |
| Foliage | Terrain3D instancer with visibility ranges | — | culled |
| Characters | full skeleton + tree | reduced tree rate | VAT impostors / culled |
| Vehicles | Jolt body | kinematic spline | mesh only or culled |
| AI | 10 Hz | 2–4 Hz | 1 Hz virtual |
| Audio | full | reduced voices | culled |

### 6.6 Memory management
- Budgets **[A]** for an 8 GB system RAM minimum: engine + code 600 MiB · terrain ≤ 250 MiB ·
  streamed cells ≤ 1.5 GiB · characters and animation ≤ 500 MiB · audio ≤ 300 MiB ·
  UI ≤ 150 MiB.
- Pool frequently spawned objects (projectiles, impact VFX, audio players, NPC actors) **only
  after** measuring allocation cost; pools disable processing and physics when idle.
- A leak check in integration tests: load and unload 50 cells and assert that node and
  object counts return to baseline.

### 6.7 Physics optimization
- Simple collision shapes; static world merged per cell; no per-frame body creation.
- Far vehicles and props are kinematic, frozen or removed (§6.5).
- Raycasts for bullets, sensors staggered across frames; physics layers keep broadphase
  pairs low.
- Watch `Performance.PHYSICS_3D_*` monitors in the perf harness. Jolt solver steps stay
  at defaults until measured.

### 6.8 Asset loading
- Threaded loading for cells, missions and cutscenes; time-sliced instantiation.
- **Shader and pipeline precompilation:** use Godot's shader baker at export and warm
  materials during the loading screen; watch the pipeline-compilation monitors for
  first-use hitches.
- Import settings enforced by a validator (texture compression, mesh LOD, audio format)
  so budgets hold as content scales.
