class_name PawnIntent
extends RefCounted
## What a controller wants its pawn to do this physics tick (Architecture §3.2).
## Written by PlayerController (or an AIController later); read by the pawn. No input here.

## On foot: world-space horizontal direction, length 0..1 (1 = full stick / key).
var move := Vector3.ZERO
var sprint := false
var strafe := false         # locked on: faces `face_direction` and steps round it
var pace := 0.0             # m/s at most when not sprinting (walking, hand in hand); 0 = no limit
var jump_pressed := false   # edge: true only on the tick the button went down
var jump_held := false
var interact_pressed := false
var enter_exit_pressed := false

## Combat (any controller). `aim_origin`/`aim_direction` are the world-space aim ray: the camera
## ray for the player, the eyes for an NPC. WeaponHolder corrects it from the muzzle.
var aim := false
var fire_pressed := false   # edge
var fire_held := false
var reload_pressed := false # edge
var switch_weapon := 0      # edge: +1 next, -1 previous
var select_weapon := -1     # edge: weapon slot to equip, -1 = none
var kick_pressed := false   # edge
var block := false          # held: guard up (frontal hits do much less), slow guard walk
var dodge_pressed := false  # edge: roll / back-step / aerial evade
var crouch_pressed := false # edge: crouch on / off
var power_next := false     # edge: select the next power
var power_prev := false     # edge: select the previous power
var cast_pressed := false   # edge: cast the selected power now (Q, The Witcher 3's sign key)
var rift_blink := false     # edge: Rift Eye blink (V)
var rift_swap := false      # edge: Rift Eye swap places with the enemy or prop ahead (B)
var rift_select := false    # edge: select what to swap with (right click in Rift mode)
var rift_confirm := false   # edge: swap with the selection (left click in Rift mode)
var rift_slow := false      # held: Rift mode, time slows (Caps Lock)
var ultimate_pressed := false  # edge: the one-punch ultimate when rage is full (U)
var focus_pressed := false  # edge: start Ultra Instinct when the focus meter is full (Y)
var fly_pressed := false    # edge: take off / stop flying (H)
var fly_down := false       # held: sink while flying (Z)
var taunt_pressed := false  # edge: a taunt that fits the moment
var browse_clip_pressed := false  # edge (debug F7): next clip of the mocap library
var aim_origin := Vector3.ZERO
var aim_direction := Vector3.ZERO
## When non-zero, the body turns to face this (horizontal) direction instead of the move direction.
var face_direction := Vector3.ZERO

## Vehicle: -1..1
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var handbrake := false
var horn_pressed := false
var camera_reset_pressed := false

## A man without powers and weapons: nothing of that gets through.
func only_human() -> void:
	power_next = false
	power_prev = false
	cast_pressed = false
	rift_blink = false
	rift_swap = false
	rift_select = false
	rift_confirm = false
	rift_slow = false
	ultimate_pressed = false
	focus_pressed = false
	fly_pressed = false
	switch_weapon = 0
	select_weapon = -1
	aim = false

func clear_edges() -> void:
	jump_pressed = false
	interact_pressed = false
	enter_exit_pressed = false
	fire_pressed = false
	reload_pressed = false
	switch_weapon = 0
	select_weapon = -1
	kick_pressed = false
	dodge_pressed = false
	crouch_pressed = false
	taunt_pressed = false
	fly_pressed = false
	focus_pressed = false
	ultimate_pressed = false
	rift_blink = false
	rift_swap = false
	rift_select = false
	rift_confirm = false
	power_next = false
	power_prev = false
	cast_pressed = false
	browse_clip_pressed = false
	horn_pressed = false
	camera_reset_pressed = false
