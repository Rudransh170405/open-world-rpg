class_name PawnIntent
extends RefCounted
## What a controller wants its pawn to do this physics tick (Architecture §3.2).
## Written by PlayerController (or an AIController later); read by the pawn. No input here.

## On foot: world-space horizontal direction, length 0..1 (1 = full stick / key).
var move := Vector3.ZERO
var sprint := false
var jump_pressed := false   # edge: true only on the tick the button went down
var jump_held := false
var interact_pressed := false
var enter_exit_pressed := false

## Vehicle: -1..1
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := false
var horn_pressed := false
var camera_reset_pressed := false

func clear_edges() -> void:
	jump_pressed = false
	interact_pressed = false
	enter_exit_pressed = false
	horn_pressed = false
	camera_reset_pressed = false
