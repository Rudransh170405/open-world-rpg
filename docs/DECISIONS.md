# Decisions — Open World RPG

**Date:** 2026-12-19 · **Status:** approved (technical direction, signed off by the project owner)
Related: [Risks and decisions](RISKS_AND_DECISIONS.md) · [Architecture](GAME_ARCHITECTURE.md) · [Roadmap](DEVELOPMENT_ROADMAP.md)

This file closes every open decision in `RISKS_AND_DECISIONS.md §2` and the hardware
questions in `GAME_ARCHITECTURE.md §6.1`. Where this file and another doc disagree,
**this file wins**. Change a decision only by editing this file, with a dated line in §5.

---

## 1. The game we are actually building

**One developer plus Claude Code.** That fact sets the scope more than any technology choice.

- **Pitch:** a compact, stylised, third-person crime open world. One dense city district
  plus a strip of hills and coast road. Walk, drive, shoot, run missions, get chased.
- **"GTA-style" means the loop, not the size:** free roam → steal a car → mission →
  wanted level → escape. A small world that is dense and reactive beats a big empty one.
- **World: 6 × 6 km (36 km²)**, about 45 % of GTA V's land area. Laid out as rings:
  - **City core** ~1.5 × 1.5 km: dense streets, shops, police station, missions.
  - **Suburbs + industrial** around it: lower density, repeated house/warehouse blocks.
  - **Countryside** (most of the map): hills, forest, farms, a lake, a coast road, a small
    village, dirt tracks. Cheap to render, filled procedurally (trees, rocks, fences via the
    Terrain3D instancer and placement scripts).
  - **A highway loop** connecting everything, so driving across the map feels big (~3–4 min).
- Built **inside-out**: the grid and coordinates cover 6 × 6 km from day one, but the core
  is filled first (M1 1 km² greybox → M2 city core → M2b full map).
- **Life:** random killable pedestrians everywhere in town; **animals** in the countryside
  (see §4a).
- **Art:** **stylised low-poly**, built on free CC0 packs (Kenney, Quaternius, Kay Lousberg)
  and simple shaders. (Overruled by the owner on 2026-12-29: the look is **realistic**, see D-08 and D-11.)
- **Content target for the slice:** 5 story missions, 2 side activities, 3 drivable
  vehicles, 2 weapons + melee, 1 faction of enemies, police with 3 wanted levels.

## 2. Closed decisions

| ID | Decision | Choice | Why |
|---|---|---|---|
| D-01 | Voxel Tools | **Dropped.** Clone archived, not used | Custom engine build forever (R-07); no voxel need |
| D-02 | VFX | **`GPUParticles3D` only.** Effekseer not adopted | One pipeline; no VFX artist; unverified Forward+ path |
| D-03 | Terrain3D | **First try the official `v1.1.0-stable` release (ships prebuilt Windows binaries)** with the audit's `t3d_test.gd` on the dev laptop. If it fails on 4.8, fall back to `main` @ `ea9067b` + the `double_slider.gd` patch, cross-compiled for Windows (MinGW) by Claude Code. Record whichever wins in `addons/terrain_3d/PINNED.md`. If neither works on the iGPU, replace Terrain3D with a plain heightmap mesh (enough for 4 km²) | The dev machine is Windows; avoid needing a local C++ toolchain |
| D-04 | World size / precision | **6 × 6 km, single precision, centred on origin (±3 km), no origin shifting.** Terrain at **2 m vertex spacing** (≈ 115 MiB RAM for 36 km²), 1 m only if the core needs it and memory allows | ±3 km keeps float error under 0.5 mm (R-08); 2 m spacing keeps resident terrain within the iGPU RAM budget (R-02) |
| D-05 | Vehicle physics | **`VehicleBody3D` first.** Custom raycast vehicle only if the M1 playtest fails handling | Verified under Jolt; cheapest start |
| D-06 | Language | **GDScript only.** C++ GDExtension only with profiler evidence | One toolchain; Claude Code iterates fastest here |
| D-07 | Dialogue | **Dialogue Manager addon (GDScript)**, confirmed at M4 | Text-scripted dialogue is faster to write and for Claude Code to generate than a custom graph |
| D-08 | Global illumination and effects | **On the laptop none:** sun, sky ambient and sky reflections, distance fog, shaders that do what light would (Mobile renderer). **Since 2026-12-29 also "Ultra"** (Settings, Picture; `game/graphics.gd`): Forward+ with SSAO, SSIL, SSR, volumetric haze, 4x MSAA, far shadows, for PCs with a real graphics card. No SDFGI (too dark until it has settled, not checkable here) | The laptop stays the target; the owner wants the best picture a PC can give |
| D-09 | Platforms | **PC only: Windows (primary) + Linux.** No consoles. Steam Deck = nice-to-have, not a target | Console ports need licensed porters (R-18) |
| D-10 | GDExtension binaries | **Built locally once per pin bump, committed through Git LFS.** CI builds later if needed | Solo dev; keep CI simple |
| D-11 | Art style | **Realistic** (owner's call 2026-12-29, was stylised low-poly): surfaces from scans or generated photo-like textures, sky with real clouds, cars with clear coat, rooms behind the windows, trees with leaves; geometry stays light, the detail is in shaders | The owner asked for GTA 6 graphics. That isn't reachable with one laptop GPU and no art team; this goes as far that way as 30 FPS allows |
| D-12 | Multiplayer | **None, ever.** | Retrofitting networking is a rewrite |
| D-13 | Renderer | **Mobile renderer (Vulkan)**, not Forward+. In M1 the perf harness runs once under Forward+ and once under Mobile on the dev laptop; keep Mobile unless Forward+ is within 10 %. **Measured 2026-12-19 (M1 route, 720p, dev laptop): Mobile p95 16.67 ms (vsync-capped), Forward+ p95 24.10 ms with 50 frames > 33 ms → Mobile kept** (docs/M1_METRICS.md) | Dev machine has integrated graphics and 8 GB shared RAM; Mobile is Godot's lighter desktop-capable renderer |

## 3. Technical targets (replaces Architecture §6.1–6.2 assumptions)

| Item | Value |
|---|---|
| Dev machine | **Windows laptop, integrated graphics (no dedicated GPU), 8 GB RAM shared with the iGPU.** Exact: **Intel Core i5-1135G7** (11th gen, 4 cores / 8 threads, 2.4 GHz base) with **Intel Iris Xe Graphics**; 7.7 GB usable RAM (≈ 90 % used with the editor open) |
| Minimum spec | **= the dev laptop** → **30 FPS @ 720p** (render scale 0.75–1.0, FSR 1 upscale to 1080p allowed) |
| Recommended spec | Any dedicated GPU from GTX 1650 up, 16 GB RAM → 60 FPS @ 1080p. Not testable by us; budgets are designed so it follows from hitting the minimum |
| Renderer | Mobile (Vulkan), see D-13 |
| Shadows | Sun only, 2 cascades, max 80 m; no shadowed omni/spot lights |
| Physics | Jolt, 60 Hz, interpolation **on** |
| RAM budget (game process) | **≤ 2.5 GB total**: engine + code 500 MiB · terrain ≤ 130 MiB · streamed world meshes/textures ≤ 950 MiB · characters + animation ≤ 300 MiB · audio ≤ 200 MiB · UI ≤ 100 MiB. Editor + Claude Code + browser need the rest |
| Textures | Low-poly + small palette textures (≤ 512 px, one shared atlas where possible), VRAM-compressed |

**All work from M1 onward runs on the dev laptop**, not a cloud container: playtesting and
frame times are only real there. **Daily habit:** close the browser and other heavy apps while
running the game; 8 GB is tight with the editor open.

## 4. Scope cuts to the architecture (until a milestone proves we need them)

The architecture stays the target shape. These parts are **deferred or simplified**:

| Architecture section | Change |
|---|---|
| §3.4 Animation | No vertex-animation crowd impostors. Mid/far NPCs just cull or use visibility ranges |
| §3.8 NPC tiers | Only **T0, T1, T3**. Budgets (iGPU): ≤ 6 T0, ≤ 15 T0+T1 pedestrians, ≤ 8 physical vehicles, ≤ 20 kinematic traffic cars. Raise only after measuring headroom |
| §3.5 Traffic | One lane graph for the district's road loop + junctions; no highways |
| §3.11 Cinematics | `AnimationPlayer` cutscenes with skip. Role binding only for the player + 1 NPC |
| §3.12 RPG | Health, armour, money, 3 upgradable stats, weapon/vehicle unlocks. No affixes, no XP levels |
| §3.13 Streaming | **Required** (36 km²). `WorldStreamer` with **256 m cells**, active ring 3 × 3, visual ring **2 cells** (not 3, for the iGPU), HLOD + distance fog beyond. Terrain itself stays resident (Terrain3D has no streaming); buildings, props, foliage, nav and spawners stream per cell |
| §4 Autoloads | Created only when the first system needs them, not as empty stubs |
| §5.10 Git | Trunk + short branches, no PR process required (solo); still squash-merge feature branches |

## 4a. Pedestrians and animals

**Pedestrians (killable):**
- Spawn around the player from per-district density tables (more downtown, fewer in suburbs,
  almost none in countryside), with varied looks from modular character parts.
- Behaviours: wander sidewalks, idle, phone, react to gunfire/crashes (flee, cower, some
  fight back or call police), get hit by cars.
- **Killable by anything:** guns, melee, cars, explosions. Death → ragdoll; bodies despawn
  after 60 s or when out of view. Killing raises the wanted level if witnessed.
- Same pawn/controller/health code as enemies (Architecture §1.2), just a different
  `NpcDef` and AI profile.

**Animals (killable):**
- Countryside and edges of town: **deer, rabbits, cows, boars, dogs, birds**
  (birds as cheap flocks, no physics).
- Simple AI on the same framework: `Wander → Graze/Idle → Alert → Flee`, plus `Attack`
  for boars and stray dogs. Spawned by biome tables (forest, farm, field, town edge).
- Killable, ragdoll or a death animation; cows/deer can be hit by cars.
- Counts **inside** the NPC budget: ≤ 8 animals active near the player on the iGPU.

## 5. Revised roadmap

| Milestone | Goal | Exit criteria (summary) |
|---|---|---|
| **M0** Foundation | Repo hygiene, Terrain3D pinned, CI, decisions recorded | CI green; opens on Windows with terrain; empty export launches |
| **M1** Traversal slice | Walk + drive in 1 × 1 km greybox | Spawn → car → drive 1 km → exit, no errors; movement metrics measured; p95 frame time under budget on dev machine; handling signed off |
| **M2** Streaming + city core | `WorldStreamer`, cell bakers, 1.5 × 1.5 km greybox city core on the 6 × 6 km grid | Drive the core at top speed, p99 < 33 ms on the dev laptop; memory flat over 20 min; 50-cell load/unload leak test passes |
| **M2b** Full map | Terrain for all 36 km², highway loop, suburbs, countryside, village, procedural foliage/props | Drive edge to edge at top speed with no streaming hitch > 33 ms; total RAM within budget |
| **M3** Combat + NPCs + animals | Weapons, damage, enemy AI, **killable pedestrians**, **animals**, traffic, police wanted 1–3 | 6-NPC firefight at 30 FPS on the dev laptop; no stuck agents > 2 s; police chase works |
| **M4** Missions | MissionDirector, dialogue, cutscene, 1 full mission | Mission plays, fails, retries, aborts with zero leftovers |
| **M5** Save + progression | Save/load anywhere safe, money, stats, unlocks | Save mid-drive → reload restores state; old-save fixture migrates |
| **M6** Environment, audio, UI | Day/night, rain, music states, engine audio, HUD, minimap, menus | Full cycle inside frame budget; menus gamepad-navigable |
| **M7** Vertical slice | Art pass on the district, 5 missions, 2 side activities | Playable 30–45 min start to finish; measured cost per km² |

## 6. Doc corrections

- `TECHNICAL_AUDIT.md` / `DEPENDENCY_VERIFICATION.md`: replace `VOXEL_BUILD_RESULT`,
  `VOXEL_BUILD_SUMMARY` and `VOXEL_SHORT` with **"Not pursued — Voxel Tools dropped (D-01)."**
- `TECHNICAL_AUDIT.md §4`: "Skills installed — verified, **loaded in new sessions**"
  (not "now loaded in session").
- `CLAUDE.md`: remove the `godot-voxel` path; add "Read `docs/DECISIONS.md` and
  `docs/PROGRESS.md` before any task."

## 7. Change log

- 2026-12-19 — All decisions D-01..D-12 closed; scope set to solo + Claude Code.
- 2026-12-19 — Dev machine is a Windows iGPU laptop with 8 GB RAM: added D-13 (Mobile renderer), made the laptop the minimum spec, cut GI/post effects (D-08), lowered NPC budgets, changed D-03 to try prebuilt Windows Terrain3D first.
- 2026-12-19 — Owner wants a big map: world set to 6 × 6 km (city core + suburbs + countryside + highway), terrain at 2 m spacing, streaming reinstated (M2/M2b), killable pedestrians and animals added (§4a).
- 2026-12-19 — §6 applied. The Voxel placeholders had already been filled with the measured build result, so they now read "Dropped (D-01)" and keep that evidence for the record.
- 2026-12-19 — Audio: from M3 on, every new action gets a rough placeholder sound when it is built (generated, CC0, same file names later), starting with melee and guns, then the car. Final audio is still M6. Agreed with the owner on a call.
- 2026-12-19 — Melee is a martial-arts moveset (punch and kick strings, clinch, running moves) keyframed in-house, inside the existing "2 weapons + melee" scope.
- 2026-12-20 — Owner's call: **no guns for the player** (fists and, later, superpowers only; the hitscan code stays for powers and enemies). **Police are replaced by supernatural / powerful enemies** (M3 steps 4 and 8 renamed).
- 2026-12-20 — Owner's call: the owner's own **mocap packs** (martial arts, Xsens weapon takes, Eric Jacobus motion library, Rokoko magic pack, superhero pack) go in the repo under `assets/anims/user_mocap/`. The owner states they are free for everyone to use; no licence file is required. Recorded in its `SOURCE.md`. This overrides the CC0-only asset rule for these packs.
- 2026-12-20 — The player's **temporary body** is the realistic mannequin from the owner's mocap file (Mixamo skeleton, 1.7 m), because the planned Quaternius base body is on itch.io, which the cloud environment can't reach. The final look comes from the character-design discussion; animations live on this skeleton and carry over.
- 2026-12-20 — Owner's call: the **player body is the owner's own avatar** (a realistic 1.91 m man, Mixamo skeleton without a bone prefix), replacing the temporary mannequin. **The player character's art is realistic** (lean fighter; street clothes, and the powers add armour and effects). This overrides D-11 for the player character; the world's art style is unchanged until it is discussed.
- 2026-12-20 — Owner's call: the owner's **117 avatar animations** (Mixamo, free for use for all) are all used in the game. The raw files (1.4 GB) stay in the owner's Google Drive folder and are not committed. The repo holds the avatar once plus the built library `actors/character/anims/avatar_anims.res` (see `assets/characters/avatar/SOURCE.md`).
- 2026-12-20 — Mocap clips play where they make sense (fight start, knockdown get-up, win, calm, crowd), not all on one key: T is a taunt that fits the moment.
- 2026-12-20 — Owner's call: the player's **arsenal** starts with fists, sword and shield, great sword and lightning magic (slots 1-4), each fighting with the owner's clips. Weapon and shield models are made by a tool script (`tools/weapons/build_arsenal_models.gd`); sounds are generated placeholders (`tools/audio/make_sfx.py`) until the sound step.
- 2026-12-20 — Owner's call: the arsenal adds a katana, knife, war hammer, bow (real arrows) and fire bombs (slots 4-8). **Lightning belongs to the hammer only** (the thunder hammer); the standalone Lightning weapon and the lightning bomb are dropped. The superhero affinities (Rift, Storm, Focus, Holy Armour) are still planned separately.
- 2026-12-20 — Owner's call: the great sword, katana and knife are removed. The arsenal is fists, sword and shield, thunder hammer, bow and bombs (slots 1-5). Each weapon has its own swing sound.
- 2026-12-20 — Owner's call: the powers plan is approved (powers on an energy meter, flight, then Focus, Holy Armour, Rift and Storm, each with a meter, a short cinematic and an outfit Claude builds in game; Storm channels its lightning through the hammer). **Every ranged and supernatural attack is aimed:** hold aim (R / LT) for the over-shoulder camera and crosshair, attack fires at it; the hammer gathers lightning while aiming and sends it where aimed. AI enemies that attack the player come before the powers, for testing them, with health and rage meters on the HUD.
- 2026-12-20 — Owner's call: The Witcher 3 PC layout (replaces the standard mouse layout made the same day): left click fast attack, Shift + left click strong attack, right click hold to aim and left click fires (owner, same day), middle click block, Alt dodge, Q cast power (any weapon, auto-target), hold Tab radial menu with slowed time, wheel switches weapons, mouse thumb buttons dodge / strong attack. Keyboard and pad alternates stay.

- 2026-12-20 — Owner's call: the one-punch ultimate (Saitama style) is triggered by a **full rage meter**, not by a long flawless combo. Every affinity and ultimate also gets its own sounds (placeholder audio per feature, rule 3).
- 2026-12-20 — Owner's call: Space is dodge and roll; jump moves to C (flight rises with the jump key). The car's handbrake stays on Space.
- 2026-12-20 — Owner's call: the pedestrian budget (§3.8) is raised from ≤ 15 to **about 40 around the player, adjustable** (`PopulationManager.max_peds`, `--peds=N`); the nearest 8 think fast, the rest at a low rate. **Not yet measured on the laptop** (iGPU): if it drops below 30 FPS lower `--peds`. Any pedestrian the player hurts becomes an enemy.
- 2026-12-22 — Owner's calls: enemies take turns with pauses (The Witcher 3 feel); the player never falls until he dies; in Rift mode right click selects and left click swaps; the city's people are realistic, varied avatars like the player's (no low-poly versions): Microsoft Rocketbox, MIT; the game gets deep romantic relationships with adult characters and a companion who travels with the player.
- 2026-12-22 — Romance, as the owner asked (deep relationships, not a few exchanges): only adult characters, scenes stay tasteful (talks, dates, hugs, kisses). Love interests can't be killed. Relationships are written to their own file until the M5 save takes them over.
- 2026-12-22 — Owner's call: **the story and a full open world now**, ahead of M4/M5. Direction: cracks open across the city, Shades come out, the hero survived one and pays for his powers with his humanity; dark, with choices that have no clean answer (The Witcher 3). This replaces the slice target of "5 story missions, 2 side activities, 30-45 min": the main story is at least 3 hours, plus careers and free activities. Consequences decided with it: missions, cutscenes and talks are written as plain text scripts read by our own `StoryBook` (**D-07 closed: no Dialogue Manager addon**); still no XP levels, growth is money and training in three stats.
- 2026-12-22 — Romance goes deep (desire, conflict, nights together, a chapter of the main story with the woman he loves most), but the camera stays outside the bedroom: a fade, then the morning after. No erotic or explicit scenes and no private shows.
- 2026-12-22 — Owner's calls: every car is drivable; people don't stop a car, they are run over and die; the whole city (not only the part near the spawn) gets the CITY_VISION treatment now, from generated geometry without textures. Moving traffic stays on hold; the 6 × 6 km countryside stays M2b.
- 2026-12-22 — Owner's calls: **moving traffic is off hold and built**; the game opens with an ordinary day before the first crack, with a narrator and a start menu; dialogue short and natural, Cole speaks and flirts too; every line gets a recorded voice ("don't let the character read"); lock-on; hand in hand, a slow walk, a kiss where the lips meet.
- 2026-12-22 — Voices: recorded ahead with Kokoro-82M (open model, Apache 2.0) into `assets/audio/voice`, never the computer's own text-to-speech (it sounded robotic). Those files are plain git, not LFS, and not imported by Godot (thousands of tiny files): an exported game needs the folder beside its pack (M6).
- 2026-12-22 — The club is a **dance club** (clothed dancers, bar, DJ, flirting), not a strip club: same line as "no erotic scenes".
- 2026-12-22 — Keys: P phone, Esc menu, Tab tap = lock on and hold = quick menu, N walk.
- 2026-12-22 — Owner's calls after watching his own play-through: **a scene begins only where it belongs** (every part of the first day starts with a way he goes himself, never a cutscene on the doorstep); **plain writing** (a joke must be understood at first reading); **the work under the timing ring is seen** (`Handwork`: the onion flies, the girder goes up); romance talks hotter (whispering, an evening before the night), still suggestive and never explicit, fade at the door as before. A line that has a recording never appears without it: speakers wait for each other.
- 2026-12-22 — Night, dusk and the crack must stay readable: strong ambient light, lit windows and lamps (global shader value `lamps`), a soft light on faces in talks. The window scales its text with the resolution (`canvas_items`). On the other side of a crack (mood `other`) there are no passers-by and no traffic.
- 2026-12-22 — Owner's calls: **no black screens and no cuts between places**, in the whole game. Near: people walk to their marks and the camera glides. Far, or when time passes: the camera rises over the roofs, travels and comes down (`Stage.fly`, `Stage.lift`). `( fade )` in a script means that flight. This also replaces the fade of the romance rule above: the camera goes up over the city, and it still stays outside the bedroom.
- 2026-12-22 — Owner's calls: **the city can be used whenever he wants**, not only in missions (`Pastimes`): exercise, food, dancing, benches, shops, games. New places get something to do when they are built. The owner wants gameplay, environment and character behaviour (not theme) inspired by GTA 6 and RDR2.
- 2026-12-22 — Cole's flat is left on foot: over the roof terrace, down a real staircase, out of the front door (`Stairwell`). Nobody waits at the door; Vassil stays at the market.
- 2026-12-22 — Keys: I = things he feels like doing, O = greet somebody (Shift + O rude). While he is at a pastime: E once more, W A S D ends it, the mouse still turns the camera (context `PASTIME`).
- 2026-12-22 — Owner's calls: **the story must be easy to follow**. The narrator (Otto) tells it in the past and in the third person ("Cole", "he"), never "you"; people say what they mean; every mission says what was learned and what comes next. Each main mission has a recap (`=` lines, `=[condition]` for a branch), shown in the menu under "The story so far"; `StoryBook.check(main)` fails without one.
- 2026-12-22 — Owner's calls: **every lot of the city can be used**. Shops, lobbies, the library, the cinema foyer and the police desk are rooms open to the street (`Rooms`), with somebody behind the counter (`keeper`); doors can be knocked on. A new lot writes what can be done there with `_use(...)`; `test_every_lot_has_something` fails for a lot that is only scenery.
- 2026-12-22 — No cuts is now a test (`test_no_cuts.gd`): the whole story is played with the camera, on both sides of the choices, and fails on a camera jump or an opaque cover. Tests run with `--fixed-fps 60` (each step is 1/60 s for the game, as fast as the machine can).
- 2026-12-22 — Owner's call (the girl with the coin only stood there): **what the narrator says is also seen**. Scenes have small deeds (`StageBits`: `( NIA coin 3 8 )`, away, kneel, lie, hold, touch, into, put, crowd, ...; the list is at the top of `story/stage_bits.gd`). A new narrator line that tells of a deed gets the deed in the script too, or is written as something that can't be seen.
- 2026-12-22 — Owner's calls: **what can be seen at body height is solid, and the camera never leaves the room he is in.** Three rules, each with a test. (1) `Venues.solids()` makes everything between knee and head solid by itself, chairs and goods as the body `Small`, which doesn't push the camera; what is built in code outside the cells uses `SmallSolids` (`test_solid.gd` looks at every drawn triangle of the city). (2) The camera (`CameraArm`, in place of `SpringArm3D`) is swept from his head to its pivot and back along the arm in every rendered frame; code that moves the pivot goes through `CameraRig.move_pivot` (`test_no_seeing_through.gd`). (3) Moves go round things and over them, never through: whoever is walked by a scene or a pastime plans the way with `Footing`; in a climb or vault `HipsHold` keeps the body outside the box (`test_parkour_course.gd`). A bone read outside `skeleton_updated` shows the clip without `HipsHold`.
- 2026-12-29 — Owner's calls: **the countryside and its terrain now** (M2b: 6 × 6 km island, `world/land/`), and **realistic graphics** (D-08, D-11 changed). Built from one plan (`Land`), by `tools/world/build_land.gd`; 418 streamed cells instead of 36; the old city-only terrain is gone. The parkour course moved to the south side of the first street because the road out of the city runs there.
- 2026-12-31 — Owner's call: **day, night and rain now** (first part of M6). The clock runs only while nobody holds the light: missions and scenes hold a mood (`set_mood`), `Story` lets go. A main mission begins in the light the one before it ended in. Wet streets mirror lamps by a sum over 12 lights in the ground's shader, because the Mobile renderer has no reflections. New ground shaders include `world/wet.gdshaderinc`.
- 2026-12-31 — Owner's go-ahead: **supernatural hunters now** (M3 step 8). They are Meridian's collectors, so they belong to the story, not police. Only powers seen by people bring them, never fists or driving; they never disturb missions or jobs, and can be switched off in Settings. Agreed next after this: better fights, then a minimap with a route.
- 2026-12-31 — Owner's go-ahead: **better fights now** (M3 step 5). Physics takes over a body by `CharacterPawn.fall()`; the only way in, so the rules sit there: the player falls only when he dies, companions never, bosses only from a very strong push. Survivors always get up by themselves. The old knock-down and death clips stay as the fallback (more than 7 bodies, water, no floor below). Next as agreed: a minimap with a route.
- 2026-12-31 — Owner's go-ahead: **minimap with a route now** (taken out of M6). The way always comes from `RoadMap`; a new road in `Land.ROADS` is in it by itself, and `build_map.gd` must be run again so the pictures show it. His own mark goes before the story's target.
- 2026-12-31 — Owner's go-ahead: **more to do in the country now.** New pastimes that need more than a clip are an `Activity` in `story/outdoors/`, named in `Pastimes.OWN`. While he rides or is in a boat the game goes on (`Pastimes.roaming()`), but missions wait for him to stand on his feet. A hit under 18 leaves him in the saddle. What he has out there is kept in `Profile.country`. Agreed next: Cole's own life in the city, then speed, controller and a Windows build.
- 2026-12-31 — Owner's go-ahead: **Cole's own life in the city now.** In `data/city/menus.txt` a thing sold with `wear` is a piece of `Look.ALL`, with `own` a thing of `FlatThings`: whatever is bought is seen, on him or in the flat (`test_every_piece_exists`). Seven activities at home and at his car are `Activity` classes like those in the country. Women ring only when he is free, never in a mission or a hunt. A second flat is not planned. Agreed next: speed, controller support and a Windows build.
- 2026-12-31 — Owner's go-ahead: **boss fights like in God of War and Black Myth: Wukong**, with talk before them. A step `> boss NAME HEALTH STYLE at PLACE` with a style of `BossBook` is a big fight; without one it stays the plain fight as before. Every special move must be shown by a mark, orb or beam before it hurts; one mistake costs once (`StrikeMark.MERCY`). The fight picks open ground near its place itself (`BossArena.open_ground`). `( giant NAME SIZE )` in a scene shows somebody as big as in the fight. Agreed next: speed, controller support and a Windows build.
