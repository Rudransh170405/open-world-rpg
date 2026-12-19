class_name M1Fixture
extends RefCounted
## Loads the M1 greybox for integration tests, with a camera, and points Terrain3D's
## dynamic collision at a node (the pawn under test). Call free_all() at the end.

const SCENE := "res://world/m1/m1_greybox.tscn"

var tree: SceneTree
var world: Node3D
var camera: Camera3D
var terrain: Node3D

static func create(t: SceneTree, at: Vector3) -> M1Fixture:
	var f := M1Fixture.new()
	f.tree = t
	f.camera = Camera3D.new()
	f.camera.position = at + Vector3(0, 10, 10)
	f.camera.current = true
	t.root.add_child(f.camera)
	f.world = (load(SCENE) as PackedScene).instantiate()
	t.root.add_child(f.world)
	await t.process_frame
	f.terrain = f.world.get_node("Terrain3D")
	f.terrain.set_camera(f.camera)
	f.terrain.collision_target = f.camera
	for i in 3:
		await t.process_frame
	return f

func spawn(scene_path: String, at: Vector3) -> Node3D:
	var n: Node3D = (load(scene_path) as PackedScene).instantiate()
	world.get_node("Actors").add_child(n)
	n.global_position = at
	terrain.collision_target = n
	return n

func frames(n: int) -> void:
	for i in n:
		await tree.physics_frame

func free_all() -> void:
	terrain.free()
	world.free()
	camera.free()
