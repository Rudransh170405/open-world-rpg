class_name SkyFlight
extends CameraBehaviour
## High over the roofs, looking across the city and drifting: where the camera waits while time
## passes or he gets from one end of the city to the other (Stage.lift and Stage.fly). It is what
## the game has instead of a black screen; CameraRig.glide does the way up and down.

var spot := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var _t := 0.0

func look_from(at: Vector3, yaw_: float, pitch_: float) -> void:
	spot = at
	yaw = yaw_
	pitch = pitch_
	_t = 0.0

func update_rig(rig: CameraRig, delta: float, _look: Vector2) -> void:
	_t += delta
	rig.yaw = yaw + 0.05 * _t
	rig.pitch = pitch
	rig.cut()
	var at := spot + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 1.6 * _t
	rig.move_pivot(at, 1.0, delta, at)
	rig.set_arm(0.05, 55.0, delta)
