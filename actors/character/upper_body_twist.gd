class_name UpperBodyTwist
extends SkeletonModifier3D
## Turns the upper body (the Hips bone and everything above it) around the vertical axis after the
## animation is applied. CharacterAnimator turns the whole model toward the walking direction while
## aiming and sets `twist` to the opposite, so the legs run where the character moves while the
## chest and gun stay on the aim (this pack has no strafe clips).

@export var bone_name := "mixamorig_Spine"
var twist := 0.0   ## radians about world up
var _bone := -1

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or absf(twist) < 0.0005:
		return
	if _bone < 0:
		_bone = sk.find_bone(bone_name)
		if _bone < 0:
			return
	var parent := sk.get_bone_parent(_bone)
	var pg := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	# The skeleton's own up (its parents only rotate about Y), expressed in the parent bone's frame.
	var axis := (pg.inverse() * Vector3.UP).normalized()
	sk.set_bone_pose_rotation(_bone, Quaternion(axis, twist) * sk.get_bone_pose_rotation(_bone))
