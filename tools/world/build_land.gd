extends CellBuilder
## Builds the country round the city from Land: the terrain of the whole 6 x 6 km (heights and
## ground), then every cell outside the city core. Seeded, so a rebuild is byte-identical.
## Run:  godot --headless --path . -s tools/world/build_land.gd [-- --terrain | --cells | --cells=0/3]
## Writes: world/land/terrain/*.res, world/land/land_data.res, world/land/shore.res,
##         world/land/meshes/*.res and world/cells/x_z/* of the cells that aren't the city's.

const TERRAIN_DIR := "res://world/land/terrain"
const N := Land.SIZE
const CACHE := "user://land_heights.bin"   ## for --cells, so the parts needn't work the land out again
const HALF := 1536          ## the land's own shape is worked out every 4 m and refined

enum { PAVING, MEADOW, WOODS, ROCK, SAND, EARTH, WHEAT, RAPE }

var h := PackedFloat32Array()     ## heights, row by row (z), N x N
var ctl := PackedInt32Array()     ## what the ground is made of (Terrain3D's control map)
var road := PackedByteArray()     ## N x N: 255 = in the middle of a road ... 0 = 25 m away
var cover := PackedByteArray()     ## 1 where something lies on the ground (road, floor, house): no grass there
var data := LandData.new()
var _rows: Array = []

func _init() -> void:
	_build.call_deferred()

func _build() -> void:
	var t0 := Time.get_ticks_msec()
	Venues.baking = true
	var args := OS.get_cmdline_user_args()
	var only_cells := false
	for a in args:
		if a.begins_with("--cells"):
			only_cells = true
			if a.contains("/"):
				_part = Vector2i(int(a.get_slice("=", 1).get_slice("/", 0)), int(a.get_slice("/", 1)))
	Land.warm()
	Land.river()
	for id: StringName in Land.ROADS:
		Land.line(id)
	var ok := true
	if only_cells:   # the land as the last --terrain run left it
		var f := FileAccess.open(CACHE, FileAccess.READ)
		h = f.get_buffer(N * N * 4).to_float32_array()
		road = f.get_buffer(N * N)
		data = load(Land.DATA)
	else:
		PlantKit.build_all()
		_materials()
		_shape()
		_note("shape", t0)
		_level_places()
		_lay_roads()
		_note("roads", t0)
		_colour()
		_note("ground", t0)
		ok = await _save_terrain()
		_note("terrain saved", t0)
		var f := FileAccess.open(CACHE, FileAccess.WRITE)
		f.store_buffer(h.to_byte_array())
		f.store_buffer(road)
		f.close()
	if not args.has("--terrain"):
		Land._data = data
		ok = _build_cells() and ok
		_note("cells", t0)
	print("land: time=%.1fs result=%s" % [(Time.get_ticks_msec() - t0) / 1000.0, "ok" if ok else "FAIL"])
	quit(0 if ok else 1)

func _note(what: String, t0: int) -> void:
	print("land: %s (%.1f s)" % [what, (Time.get_ticks_msec() - t0) / 1000.0])

## Runs `row` (y -> a packed array) for every row on all threads and joins what they return.
func _each_row(count: int, row: Callable, out: Variant) -> Variant:
	_rows.clear()
	_rows.resize(count)
	var g := WorkerThreadPool.add_group_task(func(y: int) -> void: _rows[y] = row.call(y), count, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	for r: Variant in _rows:
		out.append_array(r)
	_rows.clear()
	return out

# --- heights -------------------------------------------------------------------------------------

func _shape() -> void:
	var n := HALF + 1
	var rough: PackedFloat32Array = _each_row(n, func(y: int) -> PackedFloat32Array:
		var r := PackedFloat32Array()
		r.resize(n)
		for x in n:
			r[x] = Land.natural(Land.ORIGIN.x + x * 4.0, Land.ORIGIN.y + y * 4.0)
		return r, PackedFloat32Array())
	h = _each_row(N, func(y: int) -> PackedFloat32Array:
		var r := PackedFloat32Array()
		r.resize(N)
		var a := (y >> 1) * n
		var b := a + (n if y & 1 else 0)
		for x in N:
			var i := x >> 1
			var j := i + (x & 1)
			r[x] = (rough[a + i] + rough[a + j] + rough[b + i] + rough[b + j]) * 0.25
		return r, PackedFloat32Array())

func grid(v: float) -> int:
	return clampi(roundi((v + 3072.0) / Land.STEP), 0, N - 1)

func height(x: float, z: float) -> float:
	var fx := clampf((x + 3072.0) / Land.STEP, 0.0, N - 1.001)
	var fz := clampf((z + 3072.0) / Land.STEP, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * N + ix
	return lerpf(lerpf(h[i], h[i + 1], fx - ix), lerpf(h[i + N], h[i + N + 1], fx - ix), fz - iz)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 2, z) - height(x + 2, z), 4.0, height(x, z - 2) - height(x, z + 2)).normalized()

const SKIRT := 34.0       ## m over which a place's level ground runs out into the land

func _level_places() -> void:
	for k: StringName in Land.PLACES:
		var c := Land.place(k)
		var half: Vector2 = Land.PLACES[k][1]
		var y: float = Land.LEVEL.get(k, INF)
		if y == INF:
			y = maxf(snappedf(height(c.x, c.y), 0.25), -0.75)
		data.levels[k] = y
		var reach := half + Vector2.ONE * (SKIRT + 4.0)
		for iz in range(grid(c.y - reach.y), grid(c.y + reach.y) + 1):
			for ix in range(grid(c.x - reach.x), grid(c.x + reach.x) + 1):
				var p := Vector2(ix, iz) * Land.STEP + Land.ORIGIN
				var d := Vector2(maxf(absf(p.x - c.x) - half.x - 3.0, 0.0), maxf(absf(p.y - c.y) - half.y - 3.0, 0.0)).length()
				var i := iz * N + ix
				if h[i] < Land.WATER and d > 0.0:
					continue
				if k == &"harbour" and p.x > c.x + 38.0:   # the quay's edge: deep water beside it
					h[i] = minf(h[i], Land.WATER - 5.0)
					continue
				h[i] = lerpf(y, h[i], smoothstep(0.0, SKIRT, d))

const GRADE := {Land.HIGHWAY: 0.065, Land.LANE: 0.13, Land.TRACK: 0.15}
const CALM := {Land.HIGHWAY: 260, Land.LANE: 90, Land.TRACK: 40}

func _lay_roads() -> void:
	road.resize(N * N)
	cover.resize(N * N)
	var made: Array[StringName] = []
	for id: StringName in Land.ROADS:
		var line := Land.line(id)
		var n := line.size()
		var closed: bool = Land.ROADS[id][1]
		var kind: int = Land.ROADS[id][0]
		var y := PackedFloat32Array()
		var wet := PackedByteArray()
		var pin := PackedByteArray()
		y.resize(n); wet.resize(n); pin.resize(n)
		for i in n:
			y[i] = height(line[i].x, line[i].y)
			wet[i] = 1 if y[i] < Land.WATER + 0.25 else 0
			y[i] = maxf(y[i], Land.WATER + 2.0)
		for i in n:   # over water it runs high and level
			for k in range(maxi(i - 9, 0), mini(i + 10, n)):
				if wet[k]:
					y[i] = maxf(y[i], Land.WATER + 4.4)
		for i in n:   # the ground of a place, and other roads, are where they are
			for k: StringName in Land.PLACES:
				var half: Vector2 = Land.PLACES[k][1]
				var to := (line[i] - Land.place(k)).abs()
				if to.x < half.x + 3.0 and to.y < half.y + 3.0:
					y[i] = data.levels[k]
					pin[i] = 1
			if maxf(absf(line[i].x), absf(line[i].y)) < Land.OUT - 10.0 and (minf(absf(line[i].x - 64.0), absf(line[i].y - 64.0)) < 2.0 or absf(absf(line[i].y) - Land.ROW) < 2.0 and absf(line[i].x) < 320.0):
				y[i] = 0.0
				pin[i] = 1
		if not closed:
			for e: int in [0, n - 1]:
				var near := _nearest(made, line[e])
				if near[0] < 6.0:
					for k in 3:
						var i := e + k if e == 0 else e - k
						y[i] = near[1]
						pin[i] = 1
		for round_ in CALM[kind]:
			for i in n:
				if pin[i] or not closed and (i == 0 or i == n - 1):
					continue
				var a := y[(i - 1 + n - 1) % (n - 1)] if closed else y[i - 1]
				var b := y[(i + 1) % (n - 1)] if closed else y[i + 1]
				y[i] = lerpf(y[i], (a + b) * 0.5, 0.8)
		if closed:
			y[n - 1] = y[0]
		var most: float = GRADE[kind] * Land.PITCH
		for round_ in 40:
			for i in range(1, n):
				if not pin[i]:
					y[i] = clampf(y[i], y[i - 1] - most, y[i - 1] + most)
			for i in range(n - 2, -1, -1):
				if not pin[i]:
					y[i] = clampf(y[i], y[i + 1] - most, y[i + 1] + most)
			if closed:
				y[n - 1] = y[0]
		var steep := 0.0
		var spans: Array[Vector2i] = []
		for i in n - 1:
			steep = maxf(steep, absf(y[i + 1] - y[i]) / Land.PITCH)
			if wet[i] or wet[i + 1]:
				if not spans.is_empty() and spans[-1].y >= i - 3:
					spans[-1].y = i + 1
				else:
					spans.append(Vector2i(i, i + 1))
		for i in spans.size():
			spans[i] = Vector2i(maxi(spans[i].x - 2, 0), mini(spans[i].y + 2, n - 1))
		data.roads[id] = y
		data.bridges[id] = spans
		made.append(id)
		print("land: road %s %d m, steepest %.1f %%, bridges %s" % [id, int((n - 1) * Land.PITCH), steep * 100.0, spans])
		_press(id, line, y, spans)

## [distance, height] of the nearest road so far.
func _nearest(ids: Array[StringName], p: Vector2) -> Array:
	var best := [INF, 0.0]
	for id in ids:
		var line := Land.line(id)
		for i in line.size():
			var d := line[i].distance_to(p)
			if d < best[0]:
				best = [d, data.roads[id][i]]
	return best

## Cuts the road into the land: level across its width and shoulders, banks beside it.
func _press(id: StringName, line: PackedVector2Array, y: PackedFloat32Array, spans: Array[Vector2i]) -> void:
	var half := Land.width(id) * 0.5
	var flat := half + (2.6 if Land.ROADS[id][0] == Land.HIGHWAY else 1.8)
	var reach := 27.0
	var near := {}   # grid index -> Vector2(distance, height)
	for i in line.size() - 1:
		if spans.any(func(s: Vector2i) -> bool: return i >= s.x and i < s.y):
			continue
		var a := line[i]
		var b := line[i + 1]
		var ab := b - a
		var l2 := ab.length_squared()
		for iz in range(grid(minf(a.y, b.y) - reach), grid(maxf(a.y, b.y) + reach) + 1):
			for ix in range(grid(minf(a.x, b.x) - reach), grid(maxf(a.x, b.x) + reach) + 1):
				var p := Vector2(ix, iz) * Land.STEP + Land.ORIGIN
				var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
				var d := p.distance_to(a + ab * t)
				if d > reach:
					continue
				var k := iz * N + ix
				if not near.has(k) or (near[k] as Vector2).x > d:
					near[k] = Vector2(d, lerpf(y[i], y[i + 1], t))
	for k: int in near:
		var v: Vector2 = near[k]
		var old := road[k]
		road[k] = maxi(old, 255 - int(minf(v.x, 25.0) * 10.0))
		if v.x < half + 0.9:
			cover[k] = 1
		if old > 255 - int(flat * 10.0) and v.x > half:
			continue   # another road is already there
		var ease := lerpf(9.0, reach - flat, clampf(absf(h[k] - v.y) / 8.0, 0.0, 1.0))
		h[k] = lerpf(v.y, h[k], smoothstep(flat, flat + ease, v.x))

# --- what the ground is made of --------------------------------------------------------------------

func _colour() -> void:
	_cover_places()
	ctl = _each_row(N, _paint_row, PackedInt32Array())

## Floors, yards, pavements and houses of the places: what lies or stands on the ground there.
func _cover_places() -> void:
	for v in LandPlaces.all():
		for sh: Dictionary in v.shapes:
			if sh.type != &"box" and sh.type != &"block" or sh.size.x < 1.0 or sh.size.z < 1.0:
				continue
			var a: Vector3 = sh.centre - sh.size * 0.5
			var b: Vector3 = sh.centre + sh.size * 0.5
			if a.y - v.origin.y > 0.5:
				continue
			for iz in range(ceili((a.z - 0.7 - Land.ORIGIN.y) / Land.STEP), floori((b.z + 0.7 - Land.ORIGIN.y) / Land.STEP) + 1):
				for ix in range(ceili((a.x - 0.7 - Land.ORIGIN.x) / Land.STEP), floori((b.x + 0.7 - Land.ORIGIN.x) / Land.STEP) + 1):
					cover[iz * N + ix] = 1

func _paint_row(iz: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(N)
	var z := Land.ORIGIN.y + iz * Land.STEP
	var patch := Land.noise("small", 0.018, 3)
	var tame := false
	var wood := 0.0
	var farm := 0.0
	var field := []
	for ix in N:
		var x := Land.ORIGIN.x + ix * Land.STEP
		var i := iz * N + ix
		if maxf(absf(x), absf(z)) < Land.EDGE:
			out[i % N] = _code(PAVING, PAVING, 0)
			continue
		var y := h[i]
		if y < Land.WATER - 1.0:
			out[ix] = _code(SAND, EARTH, 40)
			continue
		if ix % 4 == 0 or field.is_empty():
			tame = _built(Vector2(x, z), 24.0)
			wood = 0.0 if tame else Land.wood(x, z)
			farm = Land.farmed(x, z)
			field = Land.field(x, z)
		var fx := h[mini(i + 1, h.size() - 1)] - h[maxi(i - 1, 0)]
		var fz := h[mini(i + N, h.size() - 1)] - h[maxi(i - N, 0)]
		var steep := sqrt(fx * fx + fz * fz) / (2.0 * Land.STEP)
		var v := patch.get_noise_2d(x * 1.7, z * 1.7)
		var base := MEADOW
		var over := WOODS
		var blend := clampf(wood * 0.9 + v * 0.45, 0.0, 1.0)
		var r := (255 - road[i]) * 0.1
		if farm > 0.5 and field[1] > 5.0 and field[0] in [Land.WHEAT, Land.PLOUGHED, Land.RAPE] and r > 9.0:
			base = WHEAT if field[0] == Land.WHEAT else (EARTH if field[0] == Land.PLOUGHED else RAPE)
			over = EARTH
			blend = clampf(0.1 + v * 0.3, 0.0, 0.4)
		var shore := y - Land.WATER + v * 0.9
		if shore < 1.7:
			over = SAND
			blend = clampf((1.7 - shore) * 1.5, 0.0, 1.0)
		var bay := Vector2(x, z).distance_to(Land.place(&"beach"))
		if bay < 95.0:
			over = SAND
			blend = maxf(blend if shore < 1.7 else 0.0, clampf((95.0 - bay) / 34.0 + v * 0.6, 0.0, 1.0))
		var rocky := clampf((steep - 0.62 + v * 0.16) * 3.4, 0.0, 1.0)
		if y > 150.0:
			rocky = maxf(rocky, clampf((y - 170.0 + v * 60.0) / 90.0, 0.0, 0.85))
		if rocky > 0.0 and (shore >= 1.7 or steep > 0.8):
			over = ROCK
			blend = rocky
		if r < 7.4 and not tame:   # worn, sandy ground beside the road
			var worn := clampf((7.4 - r) / 2.6 + v * 0.6, 0.0, 0.7)
			if worn > blend:
				over = SAND
				blend = worn
		out[ix] = _code(base, over, int(blend * 255.0)) | cover[i] << 1   # Terrain3D's navigation bit: Greenery reads it
	return out

static func _code(base: int, over: int, blend: int) -> int:
	return (base & 31) << 27 | (over & 31) << 22 | (blend & 255) << 14

# --- terrain ---------------------------------------------------------------------------------------

func _save_terrain() -> bool:
	var heights := Image.create_from_data(N, N, false, Image.FORMAT_RF, h.to_byte_array())
	var control := Image.create_from_data(N, N, false, Image.FORMAT_RF, ctl.to_byte_array())
	var t := await BuildKit.bake_terrain(self, TERRAIN_DIR, Land.STEP, Vector3(Land.ORIGIN.x, 0, Land.ORIGIN.y), heights, control)
	t.save_16_bit = true
	t.data.save_directory(TERRAIN_DIR)
	print("land: regions=%d" % t.data.get_region_count())
	t.free()
	# how deep the water is, every 6 m, for its colour and the surf
	var n := 1024
	var shore: PackedByteArray = _each_row(n, func(y: int) -> PackedByteArray:
		var r := PackedByteArray()
		r.resize(n)
		for x in n:
			var i := mini(y * 3 + 1, N - 1) * N + mini(x * 3 + 1, N - 1)
			r[x] = clampi(int((Land.WATER + 2.0 - h[i]) * 25.0), 0, 255)   # 50 = the water's edge, 255 = 8 m deep
		return r, PackedByteArray())
	var img := Image.create_from_data(n, n, false, Image.FORMAT_R8, shore)
	return BuildKit.save(ImageTexture.create_from_image(img), "res://world/land/shore.res") == OK and BuildKit.save(data, Land.DATA) == OK

# --- cells ---------------------------------------------------------------------------------------------

const LAMP := preload("res://world/city/meshes/lamp.res")
const LAMP_SIZE := Vector3(0.25, 5.0, 0.25)
const TRUNK_SQUARE := 16.0
const WOODY := 0.12

var _trunks := {}       # of the cell being built
var _instances := 0
var _part := Vector2i(0, 1)   # --cells=1/3: every third column, from the second on (to build in parallel)

func _build_cells() -> bool:
	_materials()
	var dir := ProjectSettings.globalize_path(WorldGrid.CELLS_DIR)
	var core := {}
	for c in CityLayout.core_cells():
		core[c] = true
	var ok := true
	var made := 0
	for z in range(WorldGrid.MIN_CELL, WorldGrid.MAX_CELL + 1):
		for x in range(WorldGrid.MIN_CELL, WorldGrid.MAX_CELL + 1):
			var c := Vector2i(x, z)
			if core.has(c) or posmod(x, _part.y) != _part.x:
				continue
			var at := dir.path_join(WorldGrid.cell_name(c))
			if DirAccess.dir_exists_absolute(at):
				_remove_tree(at)
			var r := _build_land_cell(c)
			ok = ok and r >= 0
			made += maxi(r, 0)
	print("land: cells=%d plants=%d" % [made, _instances])
	return ok

## 1 = built, 0 = nothing there (open sea), -1 = failed.
func _build_land_cell(c: Vector2i) -> int:
	var o := WorldGrid.cell_origin(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([Land.SEED, c.x, c.y])
	_trunks = {}
	var cell := Node3D.new()
	cell.name = "Cell_" + WorldGrid.cell_name(c)
	cell.set_script(Cell)
	cell.set("cell", c)
	cell.position = o
	var buildings := _plan_buildings(c)
	var roofs := _far_shapes(c, true)
	var wide := _far_shapes(c, false)
	var body := BuildKit.child(cell, StaticBody3D.new(), "Buildings") as StaticBody3D
	body.collision_layer = Layers.WORLD_STATIC
	body.collision_mask = 0
	var mesh := _building_mesh(c, buildings, roofs, true)
	if mesh != null:
		(BuildKit.child(body, MeshInstance3D.new(), "Mesh") as MeshInstance3D).mesh = mesh
	for b in buildings:
		var cs := BuildKit.child(body, CollisionShape3D.new(), "Shape%02d" % body.get_child_count()) as CollisionShape3D
		cs.shape = BoxShape3D.new()
		cs.shape.size = b.size
		cs.position = b.centre
	if not wide.is_empty():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add_flat(st, c, [], wide)
		_ribbon(cell, st, _mat_shadow, "Ground")
	_add_land_roads(cell, c, false)
	_add_details(cell, c)
	_add_lamps(cell, c)
	_add_lines(cell, c)
	var trees: Array[PackedFloat32Array] = cell.get("trees")
	_grow(trees, c, rng)
	_hedges(cell, trees, c)
	cell.set("trees", trees)
	cell.set("trunks", _trunks)
	for t in trees:
		_instances += t.size() / 12
	var empty := buildings.is_empty() and trees.all(func(t: PackedFloat32Array) -> bool: return t.is_empty()) and cell.get_child_count() <= 5 \
			and cell.get_node("Venues").get_child_count() == 0 and not cell.has_node("LandRoads")
	if empty:
		cell.free()
		return 0
	for n: String in ["Buildings", "Venues", "Small"]:
		if cell.get_node(n).get_child_count() == 0:
			cell.get_node(n).free()
	var data_ := CellData.new()
	data_.cell = c
	data_.building_count = buildings.size()
	data_.content_hash = hash([buildings, trees, _trunks])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WorldGrid.cell_dir(c)))
	var ok := BuildKit.save_scene(cell, WorldGrid.cell_scene_path(c)) == OK
	ok = ok and BuildKit.save(data_, WorldGrid.cell_data_path(c)) == OK
	cell.free()
	ok = ok and _save_hlod(c, buildings, [], roofs, wide, _far_trees(trees))
	return 1 if ok else -1

## Street lamps in the suburbs and the village: Props, so they fall over like the city's.
func _add_lamps(cell: Node3D, c: Vector2i) -> void:
	var o := WorldGrid.cell_origin(c)
	var out := []
	for id: StringName in Land.ROADS:
		var line := Land.line(id)
		for i in range(5, line.size() - 4, 8):
			var p := line[i]
			var town: bool = maxf(absf(p.x), absf(p.y)) < Land.OUT and Land.ROADS[id][0] != Land.TRACK and id != &"loop"
			var v := (p - Land.place(&"village")).abs()
			if not town and not (id == &"coast" and v.x < 138.0 and v.y < 20.0):
				continue
			var d := (line[i + 1] - line[i - 1]).normalized()
			var side := 1.0 if (i / 8) % 2 else -1.0
			var at := p + Vector2(-d.y, d.x) * side * (Land.width(id) * 0.5 + 1.4)
			if WorldGrid.cell_of(Vector3(at.x, 0, at.y)) == c and _off_roads(at) > 1.0:
				out.append([Vector3(at.x, Land.heights(id)[i], at.y) - o, atan2(-d.y * -side, d.x * -side)])
	if out.is_empty():
		return
	var props := BuildKit.child(cell, Node3D.new(), "Props")
	var unit := BoxMesh.new()
	unit.material = _mat_shadow
	for which: Array in [["Visual", unit], ["Lamps", LAMP]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = which[1]
		(BuildKit.child(props, MultiMeshInstance3D.new(), which[0]) as MultiMeshInstance3D).multimesh = mm
	var shape := BoxShape3D.new()
	shape.size = LAMP_SIZE
	for i in out.size():
		var pb := BuildKit.child(props, StaticBody3D.new(), "P%03d" % i) as StaticBody3D
		pb.set_script(Prop)
		pb.set("prop_id", i)
		pb.set("mm_index", i)
		pb.set("lamp", true)
		pb.set("tint", Color.WHITE)
		pb.position = out[i][0] + Vector3(0, LAMP_SIZE.y * 0.5, 0)
		pb.rotation.y = out[i][1]
		pb.collision_layer = Layers.WORLD_DYNAMIC
		pb.collision_mask = 0
		(BuildKit.child(pb, CollisionShape3D.new(), "Shape") as CollisionShape3D).shape = shape

## Poles with wires along the lanes, and signposts where roads part.
const WIRED := [&"coast", &"harbour", &"farm_a", &"farm_b", &"farm_c", &"light"]
const POSTS := {   # where, and what it says
	&"east": "OLD HARBOUR", &"west": "SALTMERE  &  LAKE", &"south": "FARMS  &  BEACH", &"north": "KESTREL POINT"}

func _add_lines(cell: Node3D, c: Vector2i) -> void:
	var o := WorldGrid.cell_origin(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var used := false
	var wood := Color(0.27, 0.2, 0.14)
	for id: StringName in WIRED:
		var line := Land.line(id)
		var pole := func(i: int) -> Vector3:
			var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var p := line[i] + Vector2(-d.y, d.x) * (Land.width(id) * 0.5 + 3.6)
			return Vector3(p.x, height(p.x, p.y), p.y)
		for i in range(6, line.size() - 6, 11):
			var p: Vector3 = pole.call(i)
			if WorldGrid.cell_of(p) != c or p.y < Land.WATER + 0.3 or _off_roads(Vector2(p.x, p.z)) < 2.0 or _built(Vector2(p.x, p.z), 2.0):
				continue
			used = true
			var at := p - o
			_bar(st, at - Vector3(0, 0.5, 0), at + Vector3(0, 7.6, 0), Vector2(0.24, 0.24), wood)
			_trunk(at, 0.14)
			if i + 11 >= line.size() - 6:
				continue
			var q: Vector3 = pole.call(i + 11)
			if q.y < Land.WATER + 0.3 or _built(Vector2(q.x, q.z), 2.0):
				continue
			var d := (q - p).normalized()
			var side := Vector3(-d.z, 0, d.x).normalized()
			_bar(st, at + Vector3(0, 7.1, 0) - side * 0.8, at + Vector3(0, 7.1, 0) + side * 0.8, Vector2(0.1, 0.12), wood)
			for s: float in [-0.7, 0.7]:
				var last := p + Vector3(0, 7.2, 0) + side * s
				for k in range(1, 6):
					var next := p.lerp(q, k / 5.0) + Vector3(0, 7.2 - 4.0 * 0.7 * (k / 5.0) * (1.0 - k / 5.0), 0) + side * s
					_bar(st, last - o, next - o, Vector2(0.025, 0.025), Color(0.08, 0.08, 0.09))
					last = next
	for id: StringName in POSTS:
		var line := Land.line(id)
		var i := line.size() - 9
		var d := (line[i + 1] - line[i - 1]).normalized()
		var p := line[i] + Vector2(-d.y, d.x) * (Land.width(id) * 0.5 + 3.0)
		var at := Vector3(p.x, height(p.x, p.y), p.y)
		if WorldGrid.cell_of(at) != c:
			continue
		used = true
		at -= o
		var side := Vector3(-d.y, 0, d.x)
		for s: float in [-1.7, 1.7]:
			_bar(st, at + side * s - Vector3(0, 0.4, 0), at + side * s + Vector3(0, 3.4, 0), Vector2(0.12, 0.12), Color(0.5, 0.51, 0.52))
			_trunk(at + side * s, 0.08)
		_bar(st, at - side * 2.1 + Vector3(0, 2.9, 0), at + side * 2.1 + Vector3(0, 2.9, 0), Vector2(0.08, 1.1), Color(0.1, 0.32, 0.2))
		_add_text(st, {text = POSTS[id], size = 0.42, yaw = atan2(-d.x, -d.y), color = Color(0.96, 0.96, 0.94)}, at + Vector3(0, 2.9, 0) - Vector3(d.x, 0, d.y) * 0.05)
	if used:
		_ribbon(cell, st, _mat_shadow, "Lines", true)
		(cell.get_node("Lines") as MeshInstance3D).visibility_range_end = 420.0

func _trunk(at: Vector3, r: float) -> void:
	var k := Vector2i(floori(at.x / TRUNK_SQUARE), floori(at.z / TRUNK_SQUARE))
	if not _trunks.has(k):
		_trunks[k] = PackedFloat32Array()
	_trunks[k].append_array([at.x, at.y, at.z, r])

## How far (up to 25 m) it is to the middle of the nearest road.
func _off_roads(p: Vector2) -> float:
	return (255 - road[grid(p.y) * N + grid(p.x)]) * 0.1

## In a place, or in a suburb's lots?
func _built(p: Vector2, more := 4.0) -> bool:
	for k: StringName in Land.PLACES:
		var d := (p - Land.place(k)).abs() - (Land.PLACES[k][1] as Vector2)
		if d.x < more and d.y < more:
			return true
	if maxf(absf(p.x), absf(p.y)) < Land.OUT + 6.0:
		if absf(p.y - 64.0) < 58.0 or absf(absf(p.y) - Land.ROW) < 58.0 and absf(p.x - 64.0) < 260.0:
			return true
	return maxf(absf(p.x), absf(p.y)) < 770.0

const PLANT_STEP := 8.0

## Trees, bushes and stones as they grow there.
func _grow(trees: Array[PackedFloat32Array], c: Vector2i, rng: RandomNumberGenerator) -> void:
	var o := WorldGrid.cell_origin(c)
	var n := int(WorldGrid.CELL_SIZE / PLANT_STEP)
	for iz in n:
		for ix in n:
			var x := o.x + (ix + rng.randf()) * PLANT_STEP
			var z := o.z + (iz + rng.randf()) * PLANT_STEP
			var a := rng.randf()
			var b := rng.randf()
			var size := rng.randf()
			var turn := rng.randf() * TAU
			var y := height(x, z)
			var p := Vector2(x, z)
			if y < Land.WATER + 0.7 or _built(p) or _off_roads(p) < 10.0:
				continue
			var up := normal(x, z).y
			var w := Land.wood(x, z)
			var crop: Array = Land.field(x, z)
			if Land.farmed(x, z) > 0.4 and crop[0] != Land.MEADOW and crop[1] > 4.0:
				if crop[0] == Land.PASTURE and a < 0.012:
					_put(trees, Vector3(x, y, z) - o, 9.0 + size * 5.0, 0, turn)
				continue
			if up < 0.72 or y > 225.0:   # bare rock
				if a < 0.16 and up > 0.5:
					_put(trees, Vector3(x, y - 0.15, z) - o, 0.8 + size * size * 3.2, 5 + int(b * 2.0), turn)
				continue
			var fir := clampf((y - 55.0) / 60.0 + (0.45 if z < -900.0 else 0.0) + Land.noise("small", 0.018, 3).get_noise_2d(x * 0.3, z * 0.3) * 0.8, 0.0, 1.0)
			if w > WOODY and a < 0.12 + 0.86 * w:
				if b < 0.14:
					_put(trees, Vector3(x, y - 0.1, z) - o, 1.1 + size * 1.3, 4, turn)
				elif rng.randf() < fir:
					_put(trees, Vector3(x, y - 0.1, z) - o, 9.0 + size * 10.0, 3, turn)
				else:
					_put(trees, Vector3(x, y - 0.1, z) - o, 7.5 + size * 6.5, 0 if b < 0.72 else 1, turn)
			elif a < 0.018 and y > Land.WATER + 1.6:   # a tree by itself in the grass
				_put(trees, Vector3(x, y - 0.1, z) - o, 7.0 + size * 6.0, 0 if b < 0.6 else 1, turn)
			elif a < 0.05 and y > Land.WATER + 1.4:
				_put(trees, Vector3(x, y - 0.06, z) - o, 0.9 + size * 1.2, 4, turn)
			elif a < 0.06:
				_put(trees, Vector3(x, y - 0.12, z) - o, 0.5 + size * 1.0, 5 + int(b * 2.0), turn)

func _put(trees: Array[PackedFloat32Array], at: Vector3, h_: float, kind: int, turn: float) -> void:
	_plant(trees, at, h_, kind, turn)
	_trunk(at, [0.03, 0.02, 0.022, 0.022, -0.2, -0.42, -0.42][kind] * h_)   # below 0: round and low, not a trunk

## Along the edges of the fields: hedges, or posts with rails, with gaps to get through.
func _hedges(cell: Node3D, trees: Array[PackedFloat32Array], c: Vector2i) -> void:
	var o := WorldGrid.cell_origin(c)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: StaticBody3D = null
	var step := 1.7
	var mid := Vector2(o.x + 128.0, o.z + 128.0).rotated(0.13)
	for row in range(floori((mid.y - 190.0) / 150.0), floori((mid.y + 190.0) / 150.0) + 2):
		var wide := 210.0 + 40.0 * float(posmod(row * 7, 3))
		var runs := [[Vector2(mid.x - 190.0, row * 150.0), Vector2(1, 0), 380.0, 0]]
		for col in range(floori((mid.x - 190.0 + row * 83.0) / wide), floori((mid.x + 190.0 + row * 83.0) / wide) + 2):
			runs.append([Vector2(col * wide - row * 83.0, row * 150.0), Vector2(0, 1), 150.0, col + 1])
		for r: Array in runs:
			var t0 := ceilf(((r[0] as Vector2).dot(r[1])) / 5.1) * 5.1 - (r[0] as Vector2).dot(r[1])
			var k := 0
			while t0 + k * 5.1 < r[2]:
				var q: Vector2 = r[0] + r[1] * (t0 + k * 5.1)
				k += 1
				var key := posmod(hash([Land.SEED, row, r[3], roundi(q.dot(r[1]) / 5.1) / 22]), 10)
				var gap := posmod(roundi(q.dot(r[1]) / 5.1), 22) < 2
				var p := q.rotated(-0.13)
				if gap or key >= 7 or WorldGrid.cell_of(Vector3(p.x, 0, p.y)) != c or Land.farmed(p.x, p.y) < 0.5 or _off_roads(p) < 11.0 or _built(p, 8.0) or height(p.x, p.y) < Land.WATER + 1.0:
					continue
				var e: Vector2 = (r[1] as Vector2).rotated(-0.13)
				if key < 4:
					for i in 3:
						var s := p + e * i * step
						_put(trees, Vector3(s.x, height(s.x, s.y) - 0.1, s.y) - o, 1.7 + 0.5 * float(posmod(hash(s), 100)) / 100.0, 4, s.x)
					if posmod(hash([p, 1]), 14) == 0:
						_put(trees, Vector3(p.x, height(p.x, p.y) - 0.1, p.y) - o, 9.0, 0, p.x)
				else:
					var a := Vector3(p.x, height(p.x, p.y), p.y) - o
					var s := p + e * 5.1
					var b := Vector3(s.x, height(s.x, s.y), s.y) - o
					for f: Vector3 in [a, a.lerp(b, 0.5)]:
						_bar(st, f - Vector3(0, 0.3, 0), f + Vector3(0, 1.25, 0), Vector2(0.13, 0.13), Color(0.33, 0.27, 0.2))
					for y: float in [0.5, 1.05]:
						_bar(st, a + Vector3(0, y, 0), b + Vector3(0, y, 0), Vector2(0.05, 0.14), Color(0.42, 0.35, 0.27))
					if body == null:
						body = BuildKit.child(cell, StaticBody3D.new(), "Fences") as StaticBody3D
						body.collision_layer = Layers.WORLD_DYNAMIC
						body.collision_mask = 0
					var cs := BuildKit.child(body, CollisionShape3D.new(), "Shape%03d" % body.get_child_count()) as CollisionShape3D
					cs.shape = BoxShape3D.new()
					cs.shape.size = Vector3(0.14, 1.5, a.distance_to(b))
					cs.transform = Transform3D(Basis.looking_at(b - a), (a + b) * 0.5 + Vector3(0, 0.5, 0))
	if body != null:
		_ribbon(body, st, _mat_shadow, "Rails", true)
		(body.get_node("Rails") as MeshInstance3D).visibility_range_end = 300.0

## What is left of the woods from afar: every second tree, a little bigger; leaves and needles.
func _far_trees(trees: Array[PackedFloat32Array]) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for i in trees.size():
		var kind := i % Cell.TREES.size()
		if kind > 3:
			continue
		for k in range(0, trees[i].size(), 24):
			var t := trees[i].slice(k, k + 12)
			for j: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]:
				t[j] *= 1.2
			out[1 if kind == 3 else 0].append_array(t)
	return out
