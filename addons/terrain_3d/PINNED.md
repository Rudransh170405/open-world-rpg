# Terrain3D — pinned version

| | |
|---|---|
| Version | **v1.1.0-stable**, tag commit `629bbd6` (2026-11-02), godot-cpp `60b5a41` |
| Decision | D-03 in [docs/DECISIONS.md](../../docs/DECISIONS.md) |
| Engine | Godot 4.8-stable (standard build) |
| Local patch | `src/double_slider.gd`: Godot 4.8 renamed `interface/editor/display_scale` and `custom_display_scale` to `interface/editor/appearance/...`. Diff: [`double_slider_godot48.patch`](double_slider_godot48.patch). Drop it when upstream fixes it |

## Why built from source
D-03 asked for the official prebuilt release zip, but GitHub release downloads are blocked
in the cloud session. The same tag was built from source instead. It's the same code; only
the Windows compiler differs (MinGW instead of MSVC).

## Libraries

| File | Built with | Status |
|---|---|---|
| `libterrain.linux.debug.x86_64.so` | `scons platform=linux target=template_debug` | `docs/audit/scripts/t3d_test.gd` passes on Godot 4.8 |
| `libterrain.linux.release.x86_64.so` | `scons platform=linux target=template_release` | loaded by the Linux release export (M0 step 6: Terrain3D classes registered in `--verbose` output) |
| `libterrain.windows.debug.x86_64.dll` | `scons platform=windows use_mingw=yes target=template_debug` (MinGW-w64 GCC 13, posix threads) | **not load-tested yet: needs the laptop** |
| `libterrain.windows.release.x86_64.dll` | same, `target=template_release` | **not load-tested yet: needs the laptop**. Imports only `KERNEL32.dll` and `msvcrt.dll` |

Not built: macOS, Android, iOS, web (not targets, D-09).

## Laptop check (required to close D-03)
Open the project in **Godot 4.8 standard under the Mobile renderer** (the project setting,
D-13). Add a `Terrain3D` node to a test scene: there should be no errors in Output, the terrain should draw,
and one sculpt stroke should work. If the DLL fails to load, download the official v1.1.0-stable release zip
on the laptop and replace only `bin/*.dll`.

## Known upstream issue (harmless, not patched)
`src/export_plugin.gd:21` prints `SCRIPT ERROR: Invalid call. Nonexistent function 'get_version' in base 'Nil'` during **headless** exports: it reads the editor's selected terrain, which is null. The plugin does nothing anyway (its own comment says so) and the export succeeds. Not patched, to keep local changes to the one approved patch.

## Re-verify on every bump
Run the test runner (`tests/runner.gd`, which includes the Terrain3D integration test) plus
the laptop check above.

## Laptop check (2026-12-19)
Windows DLLs load on the dev laptop (i5-1135G7, Iris Xe) under the Mobile renderer: editor shows the Terrain3D panel, no errors, and the exported `rpg.exe` runs.
