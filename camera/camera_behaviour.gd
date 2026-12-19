class_name CameraBehaviour
extends Node
## One way of placing the camera (Architecture §3.3). CameraRig owns the Pivot -> SpringArm3D ->
## Camera3D chain; the active behaviour sets the pivot, arm length and FOV every frame.

## Called by CameraRig every rendered frame while active. `look` = (yaw, pitch) radians this frame.
func update_rig(_rig: CameraRig, _delta: float, _look: Vector2) -> void:
	pass

## Called when this behaviour becomes active (rig may want to keep yaw/pitch continuous).
func enter(_rig: CameraRig) -> void:
	pass
