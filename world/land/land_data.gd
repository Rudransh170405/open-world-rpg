class_name LandData
extends Resource
## What the land builder (tools/world/build_land.gd) worked out and the game needs again.

@export var roads := {}      ## road -> PackedFloat32Array: its height at every point of Land.line()
@export var bridges := {}    ## road -> Array[Vector2i]: from, to (points of the line) on a bridge
@export var levels := {}     ## place -> the height of its ground
