class_name Layers
extends RefCounted
## Physics layer bit values. Names match project.godot [layer_names] (Architecture §3.6).

const WORLD_STATIC := 1 << 0
const TERRAIN := 1 << 1
const WORLD_DYNAMIC := 1 << 2
const PLAYER := 1 << 3
const NPC := 1 << 4
const VEHICLE := 1 << 5
const HITBOX := 1 << 6
const HURTBOX := 1 << 7
const INTERACTABLE := 1 << 8
const TRIGGER := 1 << 9
const PROJECTILE := 1 << 10
const CAMERA_BLOCK := 1 << 11

## What solid characters and vehicles collide with.
const SOLID := WORLD_STATIC | TERRAIN | WORLD_DYNAMIC | NPC | VEHICLE
