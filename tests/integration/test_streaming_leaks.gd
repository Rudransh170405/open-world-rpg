extends TestCase
## M2 exit criterion: load and unload 50+ cells through the real WorldStreamer; objects, nodes,
## resources and static memory return to the baseline. Also prints the memory figures that go
## in docs/M2_METRICS.md (headless static memory = CPU side; GPU memory needs the laptop).

const MIN_CYCLES := 50
const AWAY := Vector2i(-20, -20)        # out at sea, more than 3 cells from every cell
const OBJECT_TOLERANCE := 64            # caches (script, class db) may settle by a few objects
const MEMORY_TOLERANCE_MIB := 0.25

func _mib(bytes: float) -> float:
	return bytes / 1048576.0

func _snapshot() -> Dictionary:
	return {
		objects = Performance.get_monitor(Performance.OBJECT_COUNT),
		nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		resources = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		orphans = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		mem = Performance.get_monitor(Performance.MEMORY_STATIC),
	}

func _settle(s: WorldStreamer) -> int:
	var n := 0
	while not s.is_settled() and n < 3000:
		await tree.process_frame
		n += 1
	await tree.process_frame   # let queued frees run
	return n

func _go(s: WorldStreamer, focus: Node3D, c: Vector2i) -> void:
	focus.global_position = WorldGrid.cell_centre(c)
	await _settle(s)

## A serpentine tour of the core plus jumps between far corners: many loads and unloads.
func _tour() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in range(CityLayout.CORE_MIN, CityLayout.CORE_MAX + 1):
		var xs := range(CityLayout.CORE_MIN, CityLayout.CORE_MAX + 1)
		if (z - CityLayout.CORE_MIN) % 2 == 1:
			xs.reverse()
		for x in xs:
			out.append(Vector2i(x, z))
	for k in 3:
		out.append(Vector2i(-3, -3))
		out.append(AWAY)
		out.append(Vector2i(2, 2))
		out.append(AWAY)
	return out

func test_fifty_cell_cycles_do_not_leak() -> bool:
	WorldState.clear()
	var focus := Node3D.new()
	tree.root.add_child(focus)
	var s := WorldStreamer.new()
	s.focus = focus
	tree.root.add_child(s)
	# Warm-up: one full tour, so first-use caches (scripts, shapes, shaders) and the streamer's
	# occluder pool reach their working size. The baseline is taken after it.
	var tour := _tour()
	for c in tour:
		await _go(s, focus, c)
	await _go(s, focus, AWAY)
	var base := _snapshot()
	var loads0 := s.loads_total
	var unloads0 := s.unloads_total
	# Measured: two more tours (and more if needed to pass MIN_CYCLES). The engine's pools may still
	# grow once when more cells than ever are in flight (it depends on the timing); a leak grows in
	# every round. So memory gets a second and third round before it counts as leaking.
	for round in 3:
		if round > 0:
			base = _snapshot()
			loads0 = s.loads_total
			unloads0 = s.unloads_total
		var i := 0
		while s.loads_total - loads0 < MIN_CYCLES or i < 2 * tour.size():
			await _go(s, focus, tour[i % tour.size()])
			i += 1
		await _go(s, focus, AWAY)
		if absf(_mib(Performance.get_monitor(Performance.MEMORY_STATIC) - base.mem)) <= MEMORY_TOLERANCE_MIB:
			break
	var loads := s.loads_total - loads0
	var unloads := s.unloads_total - unloads0
	var after := _snapshot()
	print("    leak test: %d loads, %d unloads after warm-up; objects %+d, nodes %+d, resources %+d, orphans %+d, static mem %+.2f MiB; occluder pool %d" % [
			loads, unloads, after.objects - base.objects, after.nodes - base.nodes,
			after.resources - base.resources, after.orphans - base.orphans, _mib(after.mem - base.mem), s.occluder_pool_size()])
	assert_true(loads >= MIN_CYCLES and unloads >= MIN_CYCLES, "at least %d loads and unloads" % MIN_CYCLES)
	assert_true(s.loaded_cells().is_empty() and s.pending_count() == 0, "nothing loaded or pending at the end")
	assert_eq(after.nodes, base.nodes, "node count back to baseline")
	assert_eq(after.orphans, base.orphans, "no orphan nodes")
	assert_true(absf(after.objects - base.objects) <= OBJECT_TOLERANCE, "objects back to baseline (±%d)" % OBJECT_TOLERANCE)
	assert_true(absf(after.resources - base.resources) <= OBJECT_TOLERANCE, "resources back to baseline")
	assert_true(absf(_mib(after.mem - base.mem)) <= MEMORY_TOLERANCE_MIB, "static memory back to baseline (±%.2f MiB)" % MEMORY_TOLERANCE_MIB)
	for c in CityLayout.core_cells():
		if ResourceLoader.has_cached(WorldGrid.cell_scene_path(c)):
			assert_true(false, "cell scene %s still cached after unload" % c)
	s.free()
	focus.free()
	return true

## Memory figures for docs/M2_METRICS.md.
func test_memory_figures() -> bool:
	WorldState.clear()
	var m0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var focus := Node3D.new()
	tree.root.add_child(focus)
	focus.global_position = WorldGrid.cell_centre(AWAY)
	var s := WorldStreamer.new()
	s.focus = focus
	tree.root.add_child(s)           # loads all 36 HLODs
	await tree.process_frame
	var m_hlod := Performance.get_monitor(Performance.MEMORY_STATIC)
	await _go(s, focus, Vector2i(0, 0))   # 25 full cells: the most the ring ever holds
	var m_full := Performance.get_monitor(Performance.MEMORY_STATIC)
	var n_full := s.loaded_cells().size()
	var nodes_full := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	s.free()
	focus.free()
	await tree.process_frame

	# Terrain: the resident 2 × 2 km city terrain, loaded the way the game loads it.
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	var t0 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.free_editor_textures = false
	t.data_directory = "res://world/land/terrain"
	t.vertex_spacing = CityLayout.VERTEX_SPACING
	tree.root.add_child(t)
	await tree.process_frame
	t.set_camera(cam)
	await tree.process_frame
	var t1 := Performance.get_monitor(Performance.MEMORY_STATIC)
	var regions: int = t.data.get_region_count()
	t.free()
	cam.free()

	var hlod := _mib(m_hlod - m0)
	var full := _mib(m_full - m_hlod)
	var terrain := _mib(t1 - t0)
	print("METRIC memory: 36 HLODs %.2f MiB; %d full cells %.2f MiB (%.2f MiB/cell, %d nodes in tree); terrain %d regions %.2f MiB (CPU side)" % [
			hlod, n_full, full, full / maxf(n_full, 1), nodes_full, regions, terrain])
	assert_eq(n_full, 25, "ring at the centre holds 25 cells")
	assert_true(full < 950.0, "streamed world under its 950 MiB budget (DECISIONS §3)")
	assert_true(terrain < 130.0, "terrain under its 130 MiB budget (DECISIONS §3)")
	return true
