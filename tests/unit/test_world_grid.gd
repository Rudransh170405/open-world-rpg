extends TestCase
## WorldGrid: cell lookup (including negatives and edges), world bounds, rings and paths.

func test_cell_of() -> bool:
	assert_eq(WorldGrid.cell_of(Vector3(0, 0, 0)), Vector2i(0, 0), "origin -> 0_0")
	assert_eq(WorldGrid.cell_of(Vector3(255.9, 50, 255.9)), Vector2i(0, 0), "just inside 0_0")
	assert_eq(WorldGrid.cell_of(Vector3(256, 0, 0)), Vector2i(1, 0), "edge belongs to the next cell")
	assert_eq(WorldGrid.cell_of(Vector3(-0.1, 0, -0.1)), Vector2i(-1, -1), "negatives floor, not truncate")
	assert_eq(WorldGrid.cell_of(Vector3(-256, 0, -257)), Vector2i(-1, -2), "negative edges")
	assert_eq(WorldGrid.cell_of(Vector3(-3072, 0, 3071.9)), Vector2i(-12, 11), "world corners")
	return true

func test_bounds_and_rings() -> bool:
	assert_true(WorldGrid.in_world(Vector2i(-12, 11)), "corner cell in world")
	assert_true(not WorldGrid.in_world(Vector2i(12, 0)), "cell 12 outside")
	assert_true(not WorldGrid.in_world(Vector2i(0, -13)), "cell -13 outside")
	assert_eq(WorldGrid.cell_centre(Vector2i(-1, 2)), Vector3(-128, 0, 640), "cell centre")
	assert_eq(WorldGrid.ring_distance(Vector2i(0, 0), Vector2i(-2, 1)), 2, "Chebyshev distance")
	assert_eq(WorldGrid.cells_within(Vector2i(0, 0), 1).size(), 9, "3 × 3 ring")
	assert_eq(WorldGrid.cells_within(Vector2i(0, 0), 2).size(), 25, "5 × 5 ring")
	assert_eq(WorldGrid.cells_within(Vector2i(-12, -12), 2).size(), 9, "ring clipped at the world corner")
	return true

func test_paths() -> bool:
	assert_eq(WorldGrid.cell_name(Vector2i(-3, 2)), "-3_2", "cell name")
	assert_eq(WorldGrid.cell_scene_path(Vector2i(-3, 2)), "res://world/cells/-3_2/cell.scn", "cell scene path")
	assert_eq(WorldGrid.cell_hlod_path(Vector2i(0, 0)), "res://world/cells/0_0/cell_hlod.scn", "hlod path")
	return true
