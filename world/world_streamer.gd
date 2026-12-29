class_name WorldStreamer
extends Node3D
## Streams the world's cells around a focus node (the possessed pawn), DECISIONS §4:
##  - full cell content (cell.scn) for cells within `load_radius` (2) of the focus cell,
##  - unloaded again only beyond `unload_radius` (3), so driving along a border never flaps,
##  - every other cell shows its HLOD (cell_hlod.scn, always resident, cheap),
##  - the 3 × 3 around the focus is "active" (is_active), for M3 AI and dynamic props.
## Loading runs on ResourceLoader threads and instantiate() on a WorkerThreadPool task (the
## cell is built off-tree). Only add_child and free run on the main thread, in time slices of at
## most `budget_ms` per frame (at least one operation per frame).
## Terrain does not stream (D-05); it stays resident in its own node.

signal cell_loaded(cell: Vector2i, node: Cell)       ## full cell is now in the tree
signal cell_unloading(cell: Vector2i, node: Cell)    ## full cell is about to be freed

@export var focus: Node3D
@export var load_radius := 2
@export var unload_radius := 3
@export var budget_ms := 2.0

enum State { REQUESTED, INSTANTIATING, READY, IN_TREE }

var _available: Dictionary = {}     # Vector2i -> true: cells that have a cell.scn
var _state: Dictionary = {}         # Vector2i -> State
var _tasks: Dictionary = {}         # Vector2i -> WorkerThreadPool task id (instantiating)
var _built: Dictionary = {}         # Vector2i -> Cell built off-tree, waiting to be added (guarded)
var _mutex := Mutex.new()
var _nodes: Dictionary = {}         # Vector2i -> Cell in the tree
var _hlods: Dictionary = {}         # Vector2i -> Node3D
var _orphans: Dictionary = {}       # path -> true: threaded loads that fell out of range
var _focus_cell := Vector2i(1 << 20, 0)
var _full: Node3D
var _hlod_root: Node3D
var _occ_root: Node3D
var _occ_free: Array[OccluderInstance3D] = []   # pooled, hidden
var _occ_used: Dictionary = {}                  # Vector2i -> Array[OccluderInstance3D]

## Stats (for the F3 overlay and the perf runs).
var last_work_ms := 0.0
var max_work_ms := 0.0
var max_add_ms := 0.0
var max_free_ms := 0.0
var loads_total := 0
var unloads_total := 0

func _ready() -> void:
	Cell.warm()
	_full = Node3D.new()
	_full.name = "Full"
	add_child(_full)
	_hlod_root = Node3D.new()
	_hlod_root.name = "HLOD"
	add_child(_hlod_root)
	_occ_root = Node3D.new()
	_occ_root.name = "Occluders"
	add_child(_occ_root)
	for z in range(WorldGrid.MIN_CELL, WorldGrid.MAX_CELL + 1):
		for x in range(WorldGrid.MIN_CELL, WorldGrid.MAX_CELL + 1):
			var c := Vector2i(x, z)
			if ResourceLoader.exists(WorldGrid.cell_scene_path(c)):
				_available[c] = true
				var hp := WorldGrid.cell_hlod_path(c)
				if ResourceLoader.exists(hp):
					var h := (load(hp) as PackedScene).instantiate() as Node3D
					_hlod_root.add_child(h)
					_hlods[c] = h

func available_cells() -> Array:
	return _available.keys()

func set_focus(n: Node3D) -> void:
	focus = n

func focus_cell() -> Vector2i:
	return _focus_cell

func is_loaded(c: Vector2i) -> bool:
	return _state.get(c, -1) == State.IN_TREE

func is_active(c: Vector2i) -> bool:
	return is_loaded(c) and WorldGrid.ring_distance(c, _focus_cell) <= 1

func cell_node(c: Vector2i) -> Cell:
	return _nodes.get(c)

func loaded_cells() -> Array:
	return _nodes.keys()

func pending_count() -> int:
	return _state.size() - _nodes.size()

func hlod_visible(c: Vector2i) -> bool:
	var h: Node3D = _hlods.get(c)
	return h != null and h.visible

func stats() -> Dictionary:
	return {loaded = _nodes.size(), pending = pending_count(), orphans = _orphans.size(), occluders = occluder_pool_size(),
			work_ms = last_work_ms, max_work_ms = max_work_ms, max_add_ms = max_add_ms, max_free_ms = max_free_ms, loads = loads_total, unloads = unloads_total}

## True when every wanted cell is in the tree and nothing is queued.
func is_settled() -> bool:
	if focus == null:
		return true
	var fc := WorldGrid.cell_of(focus.global_position)
	for c in _wanted(fc):
		if not is_loaded(c):
			return false
	for c in _state:
		if WorldGrid.ring_distance(c, fc) > unload_radius:
			return false
	return pending_count() == 0

## Load the wanted cells right now, ignoring the budget. For spawns and teleports, so the pawn
## never stands in an empty cell. Returns the number of cells added.
func prime() -> int:
	if focus == null:
		return 0
	_focus_cell = WorldGrid.cell_of(focus.global_position)
	var n := 0
	for c in _wanted(_focus_cell):
		if is_loaded(c):
			continue
		var st: int = _state.get(c, -1)
		var node: Cell = null
		if st == State.INSTANTIATING or st == State.READY:
			_finish_task(c)
			_mutex.lock()
			node = _built.get(c)
			_built.erase(c)
			_mutex.unlock()
		if node == null:
			var path := WorldGrid.cell_scene_path(c)
			var ps: PackedScene = ResourceLoader.load_threaded_get(path) if st == State.REQUESTED else load(path)
			node = ps.instantiate() as Cell
		_add_cell(c, node)
		n += 1
	return n

func _wanted(centre: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in WorldGrid.cells_within(centre, load_radius):
		if _available.has(c):
			out.append(c)
	# Nearest first, so the cells around the focus come in before the outer ring.
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return WorldGrid.ring_distance(a, centre) < WorldGrid.ring_distance(b, centre))
	return out

func _process(_delta: float) -> void:
	if focus == null or not is_instance_valid(focus):
		return
	var t0 := Time.get_ticks_usec()
	_focus_cell = WorldGrid.cell_of(focus.global_position)
	_update_requests()
	_poll_loads()
	_poll_orphans()
	_do_work(t0)
	last_work_ms = (Time.get_ticks_usec() - t0) / 1000.0
	max_work_ms = maxf(max_work_ms, last_work_ms)

func _update_requests() -> void:
	for c in _wanted(_focus_cell):
		if _state.has(c):
			continue
		var path := WorldGrid.cell_scene_path(c)
		if _orphans.has(path):          # still loading from an earlier visit: adopt it again
			_orphans.erase(path)
		elif ResourceLoader.load_threaded_request(path, "PackedScene") != OK:
			push_error("WorldStreamer: request failed for %s" % path)
			continue
		_state[c] = State.REQUESTED
	# Out of range: drop pending loads now (in-tree cells are freed in _do_work, time-sliced).
	for c in _state.keys():
		if WorldGrid.ring_distance(c, _focus_cell) <= unload_radius:
			continue
		match _state[c]:
			State.REQUESTED:
				_orphans[WorldGrid.cell_scene_path(c)] = true
				_state.erase(c)
			State.INSTANTIATING, State.READY:
				_drop_built(c)
				_state.erase(c)

func _poll_loads() -> void:
	for c in _state.keys():
		if _state[c] != State.REQUESTED:
			continue
		var path := WorldGrid.cell_scene_path(c)
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var ps := ResourceLoader.load_threaded_get(path) as PackedScene
			_state[c] = State.INSTANTIATING
			_tasks[c] = WorkerThreadPool.add_task(_instantiate.bind(c, ps), false, "cell " + WorldGrid.cell_name(c))
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("WorldStreamer: load failed for %s" % path)
			_state.erase(c)
			_available.erase(c)
	for c in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[c]):
			_finish_task(c)
			_state[c] = State.READY

## A load that fell out of range must still be collected, or its result stays in the loader.
func _poll_orphans() -> void:
	for path in _orphans.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(path)
			_orphans.erase(path)

func _do_work(t0: int) -> void:
	var budget_us := int(budget_ms * 1000.0)
	var did_one := false
	# Frees first (they release memory), farthest first.
	var to_free: Array = []
	for c in _nodes:
		if WorldGrid.ring_distance(c, _focus_cell) > unload_radius:
			to_free.append(c)
	to_free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return WorldGrid.ring_distance(a, _focus_cell) > WorldGrid.ring_distance(b, _focus_cell))
	for c in to_free:
		if did_one and Time.get_ticks_usec() - t0 + _cost_us(max_free_ms) > budget_us:
			return
		_free_cell(c)
		did_one = true
	# Adds, nearest first.
	_mutex.lock()
	var to_add: Array = _built.keys()
	_mutex.unlock()
	to_add = to_add.filter(func(c: Vector2i) -> bool: return _state.get(c, -1) == State.READY)
	to_add.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return WorldGrid.ring_distance(a, _focus_cell) < WorldGrid.ring_distance(b, _focus_cell))
	for c in to_add:
		if did_one and Time.get_ticks_usec() - t0 + _cost_us(max_add_ms) > budget_us:
			return
		_mutex.lock()
		var node: Cell = _built[c]
		_built.erase(c)
		_mutex.unlock()
		_add_cell(c, node)
		did_one = true

## Expected cost of the next operation: the worst seen so far (0.5 ms before the first one).
## A second operation starts only if it should still fit in the budget.
func _cost_us(worst_ms: float) -> int:
	return int((worst_ms if worst_ms > 0.0 else 0.5) * 1000.0)

## Runs on a WorkerThreadPool thread: builds the cell's nodes and what they draw off-tree.
func _instantiate(c: Vector2i, ps: PackedScene) -> void:
	var node := ps.instantiate() as Cell
	node.prepare()
	_mutex.lock()
	_built[c] = node
	_mutex.unlock()

func _finish_task(c: Vector2i) -> void:
	if _tasks.has(c):
		WorkerThreadPool.wait_for_task_completion(_tasks[c])
		_tasks.erase(c)

## Throw away a cell that was built (or is being built) but is no longer wanted.
func _drop_built(c: Vector2i) -> void:
	_finish_task(c)
	_mutex.lock()
	var node: Cell = _built.get(c)
	_built.erase(c)
	_mutex.unlock()
	if node != null:
		node.free()

## Occluders come from a pool that only grows: Godot 4.8 leaks a little memory for every
## OccluderInstance3D freed, but not for one that is moved, resized and hidden.
func _place_occluders(c: Vector2i, node: Cell) -> void:
	var used: Array[OccluderInstance3D] = []
	for i in node.occluder_centres.size():
		var occ: OccluderInstance3D
		if _occ_free.is_empty():
			occ = OccluderInstance3D.new()
			occ.occluder = BoxOccluder3D.new()
			_occ_root.add_child(occ)
		else:
			occ = _occ_free.pop_back()
		(occ.occluder as BoxOccluder3D).size = node.occluder_sizes[i]
		occ.position = node.position + node.occluder_centres[i]
		occ.visible = true
		used.append(occ)
	_occ_used[c] = used

func _release_occluders(c: Vector2i) -> void:
	for occ: OccluderInstance3D in _occ_used.get(c, []):
		occ.visible = false
		_occ_free.append(occ)
	_occ_used.erase(c)

func occluder_pool_size() -> int:
	return _occ_root.get_child_count() if _occ_root != null else 0

func _add_cell(c: Vector2i, node: Cell) -> void:
	var t0 := Time.get_ticks_usec()
	_full.add_child(node)
	_place_occluders(c, node)
	max_add_ms = maxf(max_add_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	_nodes[c] = node
	_state[c] = State.IN_TREE
	loads_total += 1
	var h: Node3D = _hlods.get(c)
	if h != null:
		h.visible = false
	cell_loaded.emit(c, node)

func _free_cell(c: Vector2i) -> void:
	var node: Cell = _nodes[c]
	cell_unloading.emit(c, node)
	var h: Node3D = _hlods.get(c)
	if h != null:
		h.visible = true
	_release_occluders(c)
	_nodes.erase(c)
	_state.erase(c)
	var t0 := Time.get_ticks_usec()
	node.free()
	max_free_ms = maxf(max_free_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	unloads_total += 1

## Free everything (scene change, tests). Pending threaded loads are collected first.
func clear() -> void:
	for c in _nodes.keys():
		_free_cell(c)
	_collect_pending()

## Leaving the tree (scene change): only collect pending threaded loads; the cell nodes are
## children and go with this node.
func _exit_tree() -> void:
	_collect_pending()

func _collect_pending() -> void:
	for c in _state.keys():
		if _state[c] == State.REQUESTED:
			ResourceLoader.load_threaded_get(WorldGrid.cell_scene_path(c))
		elif _state[c] == State.INSTANTIATING or _state[c] == State.READY:
			_drop_built(c)
	for path in _orphans.keys():
		ResourceLoader.load_threaded_get(path)
	for c in _nodes:
		_state[c] = State.IN_TREE
	for c in _state.keys():
		if _state[c] != State.IN_TREE:
			_state.erase(c)
	_orphans.clear()
