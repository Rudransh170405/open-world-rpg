class_name Reach
extends Closeness
## Hands that go where the work is: each hand has a point in the world, laid over whatever clip the
## body plays. Used by Handwork (catching, lifting, pulling, healing).

const PALMS := {&"in": Vector3.ZERO, &"up": Vector3.UP, &"down": Vector3.DOWN, &"front": Vector3.BACK}

var at := {}                    ## "Left" / "Right" -> a point in the world
var want := {"Left": 0.0, "Right": 0.0}
var palm := &"in"
var grip := 0.3                 ## how far the fingers close
var _w := {"Left": 0.0, "Right": 0.0}

static func of(p: CharacterPawn) -> Reach:
	var sk := p.get_node(^"Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var r := Reach.new()
	r.name = "Reach"
	sk.add_child(r)
	r.active = true
	return r

## Where a hand is now (before the reach is laid over it).
static func hand(p: CharacterPawn, side := "Right") -> Vector3:
	var sk := p.get_node(^"Model").find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin

func both(l: Vector3, r: Vector3, k := 1.0) -> void:
	at = {"Left": l, "Right": r}
	want = {"Left": k, "Right": k}

func one(side: String, p: Vector3, k := 1.0) -> void:
	at[side] = p
	want[side] = k

func rest() -> void:
	want = {"Left": 0.0, "Right": 0.0}

func _process(delta: float) -> void:
	for s: String in _w:
		_w[s] = move_toward(_w[s], want[s], delta * 6.0)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var inv := sk.global_transform.affine_inverse()
	for s: String in _w:
		var k: float = _w[s]
		if k <= 0.0 or not at.has(s):
			continue
		var sg := 1.0 if s == "Left" else -1.0
		var h := _bone(s + "Hand")
		var fingers := Vector3(-sg * 0.2, 0.25 if palm == &"in" else 0.0, 1.0).normalized()
		if palm == &"front":
			fingers = Vector3(0, 1, 0.2).normalized()
		var wrist := inv * (at[s] as Vector3) - fingers * 0.07
		_limb(sk, _bone(s + "Arm"), _bone(s + "ForeArm"), h, sk.get_bone_global_pose(h).origin.lerp(wrist, k), Vector3(sg * 0.7, -0.7, -0.3), k)
		_palm(sk, s, fingers, Vector3(-sg, 0, 0) if palm == &"in" else PALMS[palm], k)
		_curl(sk, s, grip * k)
