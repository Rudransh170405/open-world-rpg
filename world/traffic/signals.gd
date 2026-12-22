class_name Signals
extends MultiMeshInstance3D
## The traffic lights: when each street has green, and the glowing lenses at the junctions near the
## player (the posts and dark lenses are part of the city). Every junction runs the same cycle, a
## little shifted, so a green wave runs through the streets.

enum { GREEN, YELLOW, RED }
const GO := 11.0
const SLOW := 2.4
const CLEAR := 2.2                       ## s all red: the crossing empties
const HALF := GO + SLOW + CLEAR
const SHOWN := 8                         ## junctions with glowing lights
const POST := 7.3                        ## m from the road's centreline to the post
const LENS := [Color(1.0, 0.12, 0.07), Color(1.0, 0.62, 0.05), Color(0.1, 1.0, 0.35)]

static var clock := 0.0

var focus: Callable
var _tick := 0.0

## The light for cars driving along x (or z) at junction (i, j) of the road lines.
static func state(i: int, j: int, along_x: bool) -> int:
	var t := fposmod(clock + (i + j) * 3.0 + (0.0 if along_x else HALF), HALF * 2.0)
	return GREEN if t < GO else (YELLOW if t < GO + SLOW else RED)

static func line(i: int) -> float:
	return -CityLayout.ROAD_EXTENT + i * CityLayout.ROAD_PITCH

func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(0.22, 0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	box.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = box
	multimesh.instance_count = SHOWN * 8
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-900, 0, -900), Vector3(1800, 10, 1800))

func _process(delta: float) -> void:
	clock += delta
	_tick -= delta
	if _tick > 0.0 or not focus.is_valid():
		return
	_tick = 0.2
	var me := focus.call() as Node3D
	if me == null:
		return
	var near: Array = []
	for i in 12:
		for j in 12:
			var p := Vector3(line(i), 0, line(j))
			var d := p.distance_squared_to(me.global_position)
			if d < 200.0 * 200.0:
				near.append([d, i, j])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := 0
	for row: Array in near.slice(0, SHOWN):
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var post := Vector3(line(row[1]) + sx * POST, 3.4, line(row[2]) + sz * POST)
				if absf(post.x) > CityLayout.ROAD_EXTENT or absf(post.z) > CityLayout.ROAD_EXTENT:
					continue   # outside the ring road there is no pavement
				# each post looks at the two streets it stands on, away from the junction
				for face: Vector3 in [Vector3(sx, 0, 0), Vector3(0, 0, sz)]:
					var s := state(row[1], row[2], face.x != 0.0)
					var at := post + face * 0.41 + Vector3(0, [-0.3, 0.0, 0.3][s], 0)
					multimesh.set_instance_transform(n, Transform3D(Basis(), at))
					multimesh.set_instance_color(n, LENS[[2, 1, 0][s]])
					n += 1
	multimesh.visible_instance_count = n
