class_name HandRelax
extends SkeletonModifier3D
## Hands that look alive. Many clips have no fingers in them: then the skeleton's own pose shows,
## flat fingers and a thumb far out (from behind a "U"), and some turn the palms backwards. Fingers
## near that pose are bent a little, the thumb laid beside the hand; when he runs they close, when he
## fights with bare hands or holds a weapon they are fists (`fist`). Hanging arms turn the palms
## to the thighs (`roll`). Fingers a clip moves itself (a grip, a gesture) are left alone. After all
## clips are mixed, so nothing has to be baked again.

const CURL := {"Index": [14.0, 20.0, 12.0], "Middle": [19.0, 24.0, 15.0], "Ring": [23.0, 27.0, 17.0], "Pinky": [26.0, 28.0, 18.0]}
const THUMB := [30.0, 12.0, 16.0]
const FIST := [78.0, 96.0, 62.0]
const FIST_THUMB := [38.0, 34.0, 42.0]
const NEAR := 16.0              ## degrees from the skeleton's pose: surely not moved by a clip
const FAR := 34.0               ## moved by one
const TURN := 85.0              ## degrees a palm is turned at most, half of it in the forearm

var fist := 0.0                 ## 0 loose .. 1 a fist
var roll := 0.0                 ## 0 the palms as the clip has them .. 1 towards the body
var _hands: Array[Dictionary] = []

func setup(sk: Skeleton3D) -> bool:
	_hands.clear()
	for side: String in ["Left", "Right"]:
		var hand := sk.find_bone(side + "Hand")
		var mid := sk.find_bone(side + "HandMiddle1")
		if hand < 0 or mid < 0:
			continue
		# the skeleton stands with its arms out and the palms down
		var out := (sk.get_bone_global_rest(mid).origin - sk.get_bone_global_rest(hand).origin).normalized()
		var fingers := []
		for f: String in ["Index", "Middle", "Ring", "Pinky", "Thumb"]:
			var row := []
			for j in 3:
				var b := sk.find_bone("%sHand%s%d" % [side, f, j + 1])
				var tip := sk.find_bone("%sHand%s%d" % [side, f, j + 2])
				if b < 0 or tip < 0:
					break
				var g := sk.get_bone_global_rest(b)
				var dir := (sk.get_bone_global_rest(tip).origin - g.origin).normalized()
				var thumb := f == "Thumb"
				var turn := g.basis.orthonormalized().inverse()
				var axis := turn * dir.cross((out + Vector3.DOWN * 0.55).normalized() if thumb else Vector3.DOWN).normalized()
				var shut := turn * dir.cross((out * 0.5 + Vector3.DOWN).normalized() if thumb else Vector3.DOWN).normalized()
				var rest := sk.get_bone_rest(b).basis.get_rotation_quaternion()
				row.append([b, rest, rest * Quaternion(axis.normalized(), deg_to_rad(THUMB[j] if thumb else CURL[f][j])),
						rest * Quaternion(shut.normalized(), deg_to_rad(FIST_THUMB[j] if thumb else FIST[j]))])
			if row.size() == 3:
				fingers.append(row)
		_hands.append({hand = hand, fore = sk.find_bone(side + "ForeArm"), arm = sk.find_bone(side + "Arm"), other = sk.find_bone(("Right" if side == "Left" else "Left") + "Arm"),
			palm = sk.get_bone_global_rest(hand).basis.orthonormalized().inverse() * Vector3.DOWN, fingers = fingers})
	return not _hands.is_empty()

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for h in _hands:
		var free := 0.0          # does the clip leave the four fingers alone?
		for row: Array in h.fingers:
			var knuckle := rad_to_deg(sk.get_bone_pose_rotation(row[0][0]).angle_to(row[0][1]))
			var tips := maxf(rad_to_deg(sk.get_bone_pose_rotation(row[1][0]).angle_to(row[1][1])),
					rad_to_deg(sk.get_bone_pose_rotation(row[2][0]).angle_to(row[2][1])))
			# a knuckle bent far with both other joints straight is a fault of the clip (Run, Sprint)
			var off := maxf(tips, knuckle * smoothstep(2.0, 8.0, tips))
			var w := 1.0 - smoothstep(NEAR, FAR, off)
			free = maxf(free, w) if row != h.fingers[-1] else free
			if w > 0.0:
				for j: Array in row:
					sk.set_bone_pose_rotation(j[0], sk.get_bone_pose_rotation(j[0]).slerp((j[2] as Quaternion).slerp(j[3], fist), w))
		if roll > 0.0 and free > 0.0:
			_turn(sk, h, roll * free)

## Turns forearm and hand about the arm until the palm looks at the body.
func _turn(sk: Skeleton3D, h: Dictionary, w: float) -> void:
	var fore := sk.get_bone_global_pose(h.fore)
	var hand := sk.get_bone_global_pose(h.hand)
	var along := (hand.origin - fore.origin).normalized()
	# only an arm that hangs: not one on a bar, in a lap or round somebody
	w *= smoothstep(0.2, 0.6, -(sk.global_basis.orthonormalized() * along).y)
	if w <= 0.0:
		return
	var to := (sk.get_bone_global_pose(h.other).origin - sk.get_bone_global_pose(h.arm).origin).normalized()
	var palm := hand.basis.orthonormalized() * (h.palm as Vector3)
	var a := palm - along * palm.dot(along)
	var b := to - along * to.dot(along)
	if a.length() < 0.2 or b.length() < 0.4:   # the arm itself points to the side
		return
	var turn := clampf(a.signed_angle_to(b, along), -deg_to_rad(TURN), deg_to_rad(TURN)) * w * 0.85
	for bone: int in [h.fore, h.hand]:
		var own := (sk.get_bone_global_pose(bone).basis.orthonormalized().inverse() * along).normalized()
		sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone) * Quaternion(own, turn * 0.5))
