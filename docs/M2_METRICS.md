# M2 metrics

Measured, not guessed (DEVELOPMENT_ROADMAP M2, DECISIONS §3–5). Cell, streaming and memory
numbers come from the headless integration tests (`METRIC` and indented lines in the test log;
the same tests run in CI). Headless memory is Godot's **static (CPU-side) memory**; video memory
and frame times come only from the dev laptop (steps 7–8).

## City core (`tools/world/build_city_core.gd`, seed in `CityLayout`)

| Metric | Value |
|---|---|
| Area | 6 × 6 cells of 256 m = 1536 m square (cells −3…2); terrain 2 × 2 km at 2 m (16 Terrain3D regions) |
| Content | 419 buildings, 2835 props (lamp posts, bins), 12 m roads every 128 m |
| Build time | ~6–7 s for everything, byte-identical on rebuild (CI checks) |
| Files | 912 KB for 36 cells × 4 files (`cell.scn`, `cell_hlod.scn`, `cell_nav.res`, `cell_data.tres`); terrain 1.5 MB |

## Streaming (`world/world_streamer.gd`)

| Metric | Value | Source |
|---|---|---|
| `add_child` of one full cell | median 0.26–0.43 ms, max 0.4–1.0 ms (budget 2 ms) | `test_city_cells.gd` |
| Per-frame streaming work, 45 m/s drive across the core | p99 0.3–0.9 ms; worst frame 1.7–2.5 ms (one add or free can't be split; this cloud CPU is shared) | `test_world_streamer.gd` |
| Holes in the 3 × 3 around the focus at 45 m/s | 0 in 1867 frames | 〃 |
| Border flapping | 0 unloads over 120 border crossings | 〃 |

## Memory (CPU side, headless)

| Item | Measured | Budget (DECISIONS §3) |
|---|---|---|
| One full cell | ~0.5–0.6 MiB | — |
| Full ring at the centre (25 cells, 4918 nodes) | 14.3 MiB | streamed world ≤ 950 MiB |
| All 36 HLODs (always resident) | 0.85 MiB | 〃 |
| Terrain, 4 km² (2 × 2 km at 2 m) | 14.8 MiB | terrain ≤ 130 MiB |
| Terrain extrapolated to 36 km² (M2b) | **≈ 133 MiB** (× 9) | **over by ~3 MiB**: see note |

**Terrain note (for M2b, no change now):** D-04 estimated ≈ 115 MiB for 36 km². The measured
14.8 MiB per 4 km² includes Terrain3D's height, control and colour maps plus their mipmaps.
Options when the full map is built:
- drop or halve the colour map (greybox uses material colours)
- keep the outer countryside at a coarser spacing
- accept 133 MiB against the 950 MiB world budget's headroom

That is a decision for you at M2b.

## Leak test (`test_streaming_leaks.gd`, M2 exit criterion)

After a warm-up tour, two more tours (serpentine over all 36 cells plus far-corner jumps) give
**250 loads and 250 unloads**. The figures relative to the baseline:

| Monitor | After 250 cycles |
|---|---|
| Objects | +0 |
| Nodes | +0 |
| Resources | +0 |
| Orphan nodes | +0 |
| Static memory | +0.05 MiB (tolerance 0.25) |

Cell scenes are no longer cached after unload. ✓

**Found and fixed on the way:** creating and freeing an `OccluderInstance3D` leaks inside
Godot 4.8's raycast occlusion culler. It cost about 0.2 MiB per 108 cell loads (≈ 170 bytes per
occluder), and nothing on the script side grew. Moving, resizing or hiding an existing occluder
doesn't leak. So cells now carry their occluder boxes as data, and the WorldStreamer places
them from a pool that only grows: 363 occluders after a full tour. Measured over 8 rounds of
108 loads: +0.00–0.05 MiB per round after the first, against +0.13–0.36 MiB per round before.
Building occluders on the instantiate worker also raced the culler ("uninitialized RID"
errors). The pool runs on the main thread, which fixes that too.

## Laptop (step 8)

| Run | p50 | p95 | p99 | max | > 33 ms | memory |
|---|---|---|---|---|---|---|
| Core route, vsync off | | | | | | |
| Core route, vsync on | | | | | | |
| 20-minute soak | | | | | | flat? |
