# Progress

Current milestone: **M0 Foundation** · Rules: [DECISIONS.md](DECISIONS.md) wins over every other doc.

## M0 steps

| # | Step | Status | Evidence |
|---|---|---|---|
| 1 | DECISIONS §6 doc corrections | ✅ done 2026-12-19 | `grep VOXEL_\|godot-voxel` finds nothing outside DECISIONS.md; CLAUDE.md rewritten |
| 2 | Repo hygiene | ✅ done 2026-12-19 | `.gitignore`, `.gitattributes` (16 LFS patterns, `git check-attr` confirms `.png`/`.so` → lfs); clones moved to `/home/user/repos/_archive/` (JoltPhysics, recastnavigation, godot_voxel, Effekseer, EffekseerForGodot4, godot-src) |
| 3 | Terrain3D pin (D-03) | ⏳ | |
| 4 | project.godot settings + placeholder main scene | ⏳ | |
| 5 | Test runner + CI | ⏳ | |
| 6 | Export templates + Windows export | ⏳ | |
| 7 | Private GitHub repo + push | ⏳ | |

## Laptop checklist (only doable on the Windows dev laptop)

- [ ] Install **Godot 4.8 standard** (not the .NET build).
- [ ] Install **Git for Windows** with Git LFS, then `git lfs install`.
- [ ] Clone the repo, open it in the editor: Terrain3D loads **under the Mobile renderer**, no errors in Output.
- [ ] Run the Windows export (`rpg.exe`): placeholder scene shows.
- [ ] Fill the exact CPU / iGPU into DECISIONS.md §3.

## Log

- 2026-12-19 — M0 started.
