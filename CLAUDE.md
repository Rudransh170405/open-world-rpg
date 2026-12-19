# Open World RPG (Godot 4.8)

Read `docs/DECISIONS.md` and `docs/PROGRESS.md` before any task. `DECISIONS.md` wins over every other doc.

For any game-development task, load the `router` skill first and follow the skill it points to.

- Engine: official Godot 4.8 (`/usr/local/bin/godot` in the cloud container; the Windows dev laptop is the real target).
- Physics: Jolt (built into Godot 4.8, set in project.godot).
- Terrain: Terrain3D addon in `addons/terrain_3d` (version to be pinned in M0, see D-03).
- Navigation: Godot's built-in NavigationServer3D (based on Recast).
- Not used: Voxel Tools (D-01), Effekseer (D-02).
