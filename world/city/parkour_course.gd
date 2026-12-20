class_name ParkourCourse
extends Node3D
## A parkour and cover course for testing (owner, 2026-12-20), built from boxes when it enters the
## tree. Every piece is sized for one Parkour or Cover rule (actors/character/parkour.gd, cover.gd):
##   railings and fences 0.9-1.2 m high, thin     -> vault (Running Jump)
##   jersey barriers 1.0 m                        -> low cover (crouch), vault
##   crate stacks 1.2 m                           -> hop up onto
##   brick wall 2.0 m                             -> climb (Climbing To Top), drop off (Jumping Down 1)
##   container 2.6 m, two high 5.2 m              -> long climb (Climbing), big drop (Jumping Down)
##   concrete wall 2.4 m, thin                    -> standing cover
## Local frame: the course runs along +X, about 50 m long and 14 m deep, ground at y = 0.

const CONCRETE := Color(0.62, 0.62, 0.6)
const BRICK := Color(0.55, 0.27, 0.2)
const MORTAR := Color(0.72, 0.68, 0.6)
const WOOD := Color(0.62, 0.45, 0.25)
const WOOD_DARK := Color(0.4, 0.27, 0.14)
const STEEL := Color(0.22, 0.23, 0.25)
const HAZARD := Color(0.95, 0.75, 0.1)
const BLACK := Color(0.08, 0.08, 0.08)
const CONTAINERS := [Color(0.7, 0.16, 0.12), Color(0.12, 0.32, 0.6), Color(0.1, 0.5, 0.45), Color(0.85, 0.5, 0.1)]

var _mats := {}

func _ready() -> void:
	_build()

func _build() -> void:
	# start mat: a painted strip so the course reads from a distance
	_visual(Vector3(23, 0.01, 0), Vector3(52, 0.02, 15), Color(0.2, 0.21, 0.24), 0.9)
	for i in 9:
		_visual(Vector3(-1.5 + i * 6.0, 0.02, 7.2), Vector3(3.0, 0.02, 0.3), HAZARD, 0.6)
		_visual(Vector3(-1.5 + i * 6.0, 0.02, -7.2), Vector3(3.0, 0.02, 0.3), HAZARD, 0.6)
	# lane 1 (z = -4): vaults in a row: railing, fence, railing, barrier
	_railing(Vector3(3, 0, -4), 4.0, 1.0)
	_fence(Vector3(8, 0, -4), 4.0, 1.2)
	_railing(Vector3(13, 0, -4), 4.0, 0.9)
	_barrier(Vector3(18, 0, -4), 4.0)
	# lane 2 (z = 0): crates to hop, the brick wall to climb and drop from, a container to climb
	_crate(Vector3(3, 0, 0), 1.2)
	_crate(Vector3(4.3, 0, 0.4), 1.2)
	_crate(Vector3(4.3, 1.2, 0.4), 1.0)
	_brick_wall(Vector3(11, 0, 0), Vector3(3.0, 2.0, 4.0))
	_container(Vector3(20, 0, 0), 0)
	# the tower: two containers stacked (5.2 m), climbed from the first (a 2.6 m step), with a
	# 2.6 m block to climb onto the bottom one; jump off the top for the big drop
	_container(Vector3(29, 0, 1), 1)
	_container(Vector3(30.5, 2.6, 1), 2)
	_brick_wall(Vector3(26, 0, -1.6), Vector3(2.0, 2.0, 2.0))
	# lane 3 (z = 4.5): cover: barriers to crouch behind, a tall wall to stand behind, pillars
	_barrier(Vector3(3, 0, 4.5), 3.0)
	_barrier(Vector3(7, 0, 5.5), 3.0)
	_cover_wall(Vector3(13, 0, 4.5), 4.0)
	_pillar(Vector3(18, 0, 4.0))
	_pillar(Vector3(18, 0, 6.0))
	_barrier(Vector3(23, 0, 4.5), 3.0)
	# finish: a wide drop platform with steps of crates leading up to it
	_crate(Vector3(38, 0, -4), 1.2)
	_brick_wall(Vector3(41, 0, -4), Vector3(3.0, 2.0, 3.0))
	_railing(Vector3(45, 0, -4), 3.0, 1.0)

# --- pieces -------------------------------------------------------------------------------

## A metal railing (thin top rail on posts, yellow cap), across the lane (along Z), `h` high.
func _railing(at: Vector3, width: float, h: float) -> void:
	_solid(at + Vector3(0, h - 0.04, 0), Vector3(0.08, 0.08, width), HAZARD, 0.4, 0.6)
	_solid(at + Vector3(0, h * 0.5, 0), Vector3(0.05, 0.05, width), STEEL, 0.4, 0.8)
	_solid(at + Vector3(0, 0.3, 0), Vector3(0.04, 0.2, width), STEEL, 0.4, 0.8)   # kick plate
	var posts := int(width / 1.0) + 1
	for i in posts:
		var z := -width * 0.5 + width * i / float(posts - 1)
		_solid(at + Vector3(0, h * 0.5, z), Vector3(0.07, h, 0.07), STEEL, 0.5, 0.8)

## A wooden fence: planks on two rails, `h` high.
func _fence(at: Vector3, width: float, h: float) -> void:
	var n := int(width / 0.22)
	for i in n:
		var z := -width * 0.5 + (i + 0.5) * width / n
		_solid(at + Vector3(0, h * 0.5, z), Vector3(0.05, h - 0.02 * (i % 3), 0.17), WOOD if i % 2 == 0 else WOOD_DARK, 0.9, 0.0)
	for y in [0.3, h - 0.25]:
		_solid(at + Vector3(0.05, y, 0), Vector3(0.06, 0.12, width), WOOD_DARK, 0.9, 0.0)
	_solid(at + Vector3(0, h + 0.03, 0), Vector3(0.14, 0.06, width + 0.04), WOOD_DARK, 0.9, 0.0)   # top cap

## A concrete jersey barrier 1.0 m high with hazard stripes on its top.
func _barrier(at: Vector3, width: float) -> void:
	_solid(at + Vector3(0, 0.25, 0), Vector3(0.6, 0.5, width), CONCRETE, 0.85, 0.0)
	_solid(at + Vector3(0, 0.75, 0), Vector3(0.3, 0.5, width), CONCRETE, 0.85, 0.0)
	var n := int(width / 0.6)
	for i in n:
		_visual(at + Vector3(0, 1.005, -width * 0.5 + (i + 0.5) * width / n), Vector3(0.31, 0.01, 0.3),
				HAZARD if i % 2 == 0 else BLACK, 0.6)

## A wooden crate, `size` m cube, with darker edge boards.
func _crate(at: Vector3, size: float) -> void:
	var c := at + Vector3(0, size * 0.5, 0)
	_solid(c, Vector3.ONE * size, WOOD, 0.9, 0.0)
	var e := size * 0.08
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_visual(c + Vector3(sx * (size * 0.5 - e * 0.4), 0, sz * (size * 0.5 - e * 0.4)), Vector3(e, size + 0.01, e), WOOD_DARK, 0.9)
	for sy in [-1, 1]:
		_visual(c + Vector3(0, sy * (size * 0.5 - e * 0.4), 0), Vector3(size + 0.01, e, size + 0.01), WOOD_DARK, 0.9)
	_visual(c, Vector3(size * 1.004, e * 0.7, size * 1.004), WOOD_DARK, 0.9)

## A brick block with mortar lines and a concrete cap.
func _brick_wall(at: Vector3, size: Vector3) -> void:
	_solid(at + Vector3(0, size.y * 0.5, 0), size, BRICK, 0.95, 0.0)
	var rows := int(size.y / 0.25)
	for i in range(1, rows):
		_visual(at + Vector3(0, i * 0.25, 0), Vector3(size.x + 0.01, 0.025, size.z + 0.01), MORTAR, 0.95)
	_visual(at + Vector3(0, size.y + 0.04, 0), Vector3(size.x + 0.12, 0.08, size.z + 0.12), CONCRETE, 0.85)

## A shipping container (6 x 2.6 x 2.4 m) along X, ribbed sides, colour `k`.
func _container(at: Vector3, k: int) -> void:
	var col: Color = CONTAINERS[k % CONTAINERS.size()]
	var size := Vector3(6.0, 2.6, 2.4)
	_solid(at + Vector3(0, size.y * 0.5, 0), size, col, 0.6, 0.4)
	for i in 15:
		var x := -size.x * 0.5 + 0.2 + i * (size.x - 0.4) / 14.0
		for sz in [-1, 1]:
			_visual(at + Vector3(x, size.y * 0.5, sz * (size.z * 0.5 + 0.02)), Vector3(0.08, size.y - 0.2, 0.04), col.darkened(0.25), 0.6)
	for sx in [-1, 1]:
		_visual(at + Vector3(sx * (size.x * 0.5 + 0.02), size.y * 0.5, 0), Vector3(0.04, size.y, size.z), col.darkened(0.35), 0.6)
	_visual(at + Vector3(0, size.y + 0.01, 0), Vector3(size.x - 0.1, 0.02, size.z - 0.1), col.darkened(0.15), 0.7)

## A thin concrete wall 2.4 m high (standing cover), with a hazard band.
func _cover_wall(at: Vector3, width: float) -> void:
	_solid(at + Vector3(0, 1.2, 0), Vector3(0.35, 2.4, width), CONCRETE, 0.85, 0.0)
	_visual(at + Vector3(0, 2.25, 0), Vector3(0.36, 0.15, width + 0.01), HAZARD, 0.6)

## A concrete pillar 3 m high.
func _pillar(at: Vector3) -> void:
	_solid(at + Vector3(0, 1.5, 0), Vector3(0.6, 3.0, 0.6), CONCRETE.darkened(0.1), 0.85, 0.0)

# --- helpers ------------------------------------------------------------------------------

func _solid(centre: Vector3, size: Vector3, col: Color, rough: float, metal: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD_STATIC
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.position = centre
	add_child(body)
	body.add_child(_mesh(size, col, rough, metal))

func _visual(centre: Vector3, size: Vector3, col: Color, rough: float) -> void:
	var mi := _mesh(size, col, rough, 0.0)
	mi.position = centre
	add_child(mi)

func _mesh(size: Vector3, col: Color, rough: float, metal: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var key := "%s/%.2f/%.2f" % [col.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	mi.material_override = _mats[key]
	return mi
