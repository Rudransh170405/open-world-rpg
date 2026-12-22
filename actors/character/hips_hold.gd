class_name HipsHold
extends SkeletonModifier3D
## Holds the hips at a place in the pawn's own frame, after all clips are mixed: the move
## (Parkour) decides where the body goes, the clip only how the limbs work. So nothing in a clip
## can carry him into the wall he climbs, and nothing jumps when the clip fades into standing.

var pawn: Node3D
var at := Vector3(0, 0.9, 0)
var weight := 0.0
var _hips := -1

func _process_modification() -> void:
	var sk := get_skeleton()
	if weight <= 0.0 or sk == null or pawn == null:
		return
	if _hips < 0:
		_hips = sk.find_bone("Hips")
		if _hips < 0:
			return
	var pose := sk.get_bone_global_pose(_hips)
	pose.origin = pose.origin.lerp(sk.global_transform.affine_inverse() * (pawn.global_transform * at), weight)
	sk.set_bone_global_pose(_hips, pose)
