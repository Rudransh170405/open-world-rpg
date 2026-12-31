class_name HitFlex
extends SkeletonModifier3D
## A blow is seen where it lands: chest and head give way from it and swing back, on top of
## whatever clip plays (also in the middle of his own strike).

const STIFF := 190.0
const LOSS := 11.0

var _x := [Vector3.ZERO, Vector3.ZERO]     ## how far they are bent: chest, head (rotation, sk space)
var _v := [Vector3.ZERO, Vector3.ZERO]
var _bones: PackedInt32Array = []

func _ready() -> void:
	active = false
	var sk := get_skeleton()
	for n: String in ["Spine1", "Neck"]:
		_bones.append(sk.find_bone(n) if sk != null else -1)

## Hit from where `push` comes from (world), 0..1 hard.
func hit(push: Vector3, hard: float, head: bool) -> void:
	var sk := get_skeleton()
	if sk == null or _bones[0] < 0:
		return
	var axis := sk.global_basis.orthonormalized().inverse() * Vector3.UP.cross(push.normalized())
	_v[0] = ((_v[0] as Vector3) + axis * hard * (2.5 if head else 6.0)).limit_length(9.0)
	_v[1] = ((_v[1] as Vector3) + axis * hard * (9.0 if head else -3.0)).limit_length(11.0)
	active = true

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	var rest := true
	var d := minf(delta, 0.033)
	for i in 2:
		var v: Vector3 = _v[i]
		var x: Vector3 = _x[i]
		v += (-x * STIFF - v * LOSS) * d
		x = (x + v * d).limit_length(0.75)
		_v[i] = v
		_x[i] = x
		if x.length() < 0.004 and v.length() < 0.05:
			continue
		rest = false
		var b := _bones[i]
		if b < 0 or x.length() < 0.0005:
			continue
		var g := sk.get_bone_global_pose(b).basis.orthonormalized()
		var own := (g.inverse() * x.normalized()).normalized()
		sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b) * Quaternion(own, x.length()))
	if rest:
		_x = [Vector3.ZERO, Vector3.ZERO]
		_v = [Vector3.ZERO, Vector3.ZERO]
		set_deferred(&"active", false)
