extends TestCase
## WorldStreamer over the baked city cells: the right cells load as the focus moves, a border
## doesn't flap, per-frame work stays in budget, and a top-speed drive never sees an empty cell.

const MAX_FRAMES := 2000

func _make() -> Array:
	var focus := Node3D.new()
	tree.root.add_child(focus)
	var s := WorldStreamer.new()
	s.focus = focus
	tree.root.add_child(s)
	return [s, focus]

func _settle(s: WorldStreamer) -> int:
	var n := 0
	while not s.is_settled() and n < MAX_FRAMES:
		await tree.process_frame
		n += 1
	return n

func _expected(centre: Vector2i, s: WorldStreamer) -> Array:
	var out := []
	for c in WorldGrid.cells_within(centre, 2):
		if ResourceLoader.exists(WorldGrid.cell_scene_path(c)):
			out.append(c)
	return out

func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for x in a:
		if not b.has(x):
			return false
	return true

func _visible_occluders(s: WorldStreamer) -> int:
	var n := 0
	for o in s.get_node("Occluders").get_children():
		if (o as Node3D).visible:
			n += 1
	return n

func _wanted_occluders(s: WorldStreamer) -> int:
	var n := 0
	for c in s.loaded_cells():
		n += s.cell_node(c).occluder_centres.size()
	return n

func test_loads_right_cells() -> bool:
	var pair := _make()
	var s: WorldStreamer = pair[0]
	var focus: Node3D = pair[1]
	assert_true(s.available_cells().size() > 390, "city and country available (%d)" % s.available_cells().size())
	focus.global_position = WorldGrid.cell_centre(Vector2i(0, 0))
	var frames := await _settle(s)
	assert_true(frames < MAX_FRAMES, "settles at the centre (%d frames)" % frames)
	assert_true(_same_set(s.loaded_cells(), _expected(Vector2i(0, 0), s)), "5 × 5 around (0,0) loaded (%d)" % s.loaded_cells().size())
	assert_true(not s.hlod_visible(Vector2i(0, 0)) and s.hlod_visible(Vector2i(-3, -3)), "HLOD hidden where full, shown beyond")
	assert_true(s.is_active(Vector2i(1, 1)) and not s.is_active(Vector2i(2, 2)), "active = 3 × 3")
	assert_eq(_visible_occluders(s), _wanted_occluders(s), "one visible pooled occluder per tall building loaded")
	# Move to the NE corner cell (2, 2): within 2 loads, beyond 3 unloads, ring 3 is kept.
	focus.global_position = WorldGrid.cell_centre(Vector2i(2, 2))
	frames = await _settle(s)
	assert_true(frames < MAX_FRAMES, "settles at (2,2)")
	for c in _expected(Vector2i(2, 2), s):
		assert_true(s.is_loaded(c), "loaded near (2,2): %s" % c)
	assert_true(s.is_loaded(Vector2i(-1, 0)), "ring 3 cell (-1,0) kept (hysteresis)")
	assert_true(not s.is_loaded(Vector2i(-2, 0)) and s.hlod_visible(Vector2i(-2, 0)), "ring 4 cell (-2,0) unloaded, HLOD back")
	assert_eq(_visible_occluders(s), _wanted_occluders(s), "unloaded cells hand their occluders back")
	assert_true(s.occluder_pool_size() >= _wanted_occluders(s), "pool reused, not shrunk")
	s.free()
	focus.free()
	return true

func test_border_does_not_flap() -> bool:
	var pair := _make()
	var s: WorldStreamer = pair[0]
	var focus: Node3D = pair[1]
	focus.global_position = Vector3(1.0, 0, 128.0)   # just east of the x = 0 border
	await _settle(s)
	var loads := s.loads_total
	var unloads := s.unloads_total
	for i in 120:
		focus.global_position.x = -1.0 if i % 2 == 0 else 1.0
		await tree.process_frame
	await _settle(s)
	var extra := s.loads_total - loads
	assert_true(extra <= 5, "crossing the border back and forth loads at most one new column (%d)" % extra)
	assert_eq(s.unloads_total - unloads, 0, "and unloads nothing")
	s.free()
	focus.free()
	return true

## Drive the focus straight across at top speed (45 m/s at 60 Hz = 0.75 m a frame): the city, and
## the wooded hills in the north-west, whose cells hold the most trees.
func test_top_speed_drive_has_no_holes() -> bool:
	await _drive(-700.0, 700.0, 64.0)
	return true

func test_top_speed_through_the_hills() -> bool:
	await _drive(-2300.0, -1100.0, -1500.0)
	return true

func _drive(from: float, to: float, z: float) -> void:
	var pair := _make()
	var s: WorldStreamer = pair[0]
	var focus: Node3D = pair[1]
	var start := Vector3(from, 0, z)
	focus.global_position = start
	s.prime()
	var holes := 0
	var frames := 0
	var work: Array[float] = []
	var x := start.x
	while x < to:
		x += 45.0 / 60.0
		focus.global_position = Vector3(x, 0, z)
		await tree.process_frame
		frames += 1
		work.append(s.last_work_ms)
		var fc := WorldGrid.cell_of(focus.global_position)
		for c in WorldGrid.cells_within(fc, 1):
			if not s.is_loaded(c):
				holes += 1
	print("    streamer drive: %d frames, loads %d, unloads %d; work p99 %.2f ms, max %.2f ms (budget %.1f); max add %.2f ms, max free %.2f ms" % [frames,
			s.loads_total, s.unloads_total, DebugOverlay.percentile(work, 0.99), s.max_work_ms, s.budget_ms, s.max_add_ms, s.max_free_ms])
	assert_eq(holes, 0, "the 3 × 3 around the focus is always loaded")
	assert_true(s.unloads_total > 0, "cells behind were unloaded")
	assert_true(DebugOverlay.percentile(work, 0.99) < s.budget_ms, "p99 per-frame streaming work < budget")
	# A single operation can't be split, so a frame may hold one op over budget. This cloud CPU is
	# shared and spikes now and then, so allow one stray frame; the laptop gives the real worst case.
	var limit := s.budget_ms + maxf(s.max_add_ms, s.max_free_ms)
	var over := work.filter(func(ms: float) -> bool: return ms > limit).size()
	assert_true(over <= 1, "at most 1 frame over budget + one op (%d frames; worst %.2f ms)" % [over, s.max_work_ms])
	s.free()
	focus.free()
