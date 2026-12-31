class_name BodyPose
extends Reach
## Reach for the whole body: where his feet are (in stirrups, against a plank), how far he leans
## and turns. For riding, rowing, the axe and the fork.

var feet := {}                  ## "Left" / "Right" -> where the ankle goes, a point in the world
var knees := 0.6                ## how far out the knees point (0 straight ahead, 1 to the side)
var lean := 0.0                 ## rad forward from the hips
var turn := 0.0                 ## rad to the left
var stand := 0.0                ## 0..1 how much the feet count

static func on(p: CharacterPawn) -> BodyPose:
	var sk := p.get_node(^"Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var r := BodyPose.new()
	r.name = "BodyPose"
	sk.add_child(r)
	r.active = true
	return r

func plant(l: Vector3, r: Vector3) -> void:
	feet = {"Left": l, "Right": r}

func _process(delta: float) -> void:
	super(delta)
	stand = move_toward(stand, 0.0 if feet.is_empty() else 1.0, delta * 4.0)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if lean != 0.0 or turn != 0.0:
		for b: String in ["Spine", "Spine1", "Spine2"]:
			_turn(sk, _bone(b), Quaternion(Vector3.UP, turn / 3.0) * Quaternion(Vector3.RIGHT, lean / 3.0))
		_turn(sk, _bone("Neck"), Quaternion(Vector3.RIGHT, -lean * 0.5))   # he keeps looking ahead
	if stand > 0.0 and not feet.is_empty():
		var inv := sk.global_transform.affine_inverse()
		for s: String in feet:
			var foot := _bone(s + "Foot")
			var sg := 1.0 if s == "Left" else -1.0
			_limb(sk, _bone(s + "UpLeg"), _bone(s + "Leg"), foot, sk.get_bone_global_pose(foot).origin.lerp(inv * (feet[s] as Vector3), stand), Vector3(sg * knees, 0.25, 1.0), stand)
			_turn_to(sk, foot, Basis(Vector3.UP, sg * knees * 0.35) * sk.get_bone_global_rest(foot).basis)
	super()
