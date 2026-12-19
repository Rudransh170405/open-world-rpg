class_name WorldGrid
extends RefCounted
## The streaming grid (Architecture §3.13, DECISIONS §4): 256 m square cells over the
## 6 × 6 km world centred on the origin, so cells -12..11 on both axes. Pure helpers.

const CELL_SIZE := 256.0
const MIN_CELL := -12
const MAX_CELL := 11                  # inclusive: 24 cells × 256 m = 6144 m
const CELLS_DIR := "res://world/cells"

static func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.z / CELL_SIZE))

static func in_world(cell: Vector2i) -> bool:
	return cell.x >= MIN_CELL and cell.x <= MAX_CELL and cell.y >= MIN_CELL and cell.y <= MAX_CELL

## Axis-aligned bounds on the ground plane (y = 0, height 0).
static func cell_origin(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)

static func cell_centre(cell: Vector2i) -> Vector3:
	return cell_origin(cell) + Vector3(CELL_SIZE * 0.5, 0.0, CELL_SIZE * 0.5)

## Chebyshev distance in cells: 0 = same cell, 1 = the 3 × 3 ring, 2 = the 5 × 5 ring.
static func ring_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

## All in-world cells within `radius` (Chebyshev) of `centre`.
static func cells_within(centre: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in range(centre.y - radius, centre.y + radius + 1):
		for x in range(centre.x - radius, centre.x + radius + 1):
			var c := Vector2i(x, z)
			if in_world(c):
				out.append(c)
	return out

## Folder name such as "-3_2" and its resource paths.
static func cell_name(cell: Vector2i) -> String:
	return "%d_%d" % [cell.x, cell.y]

static func cell_dir(cell: Vector2i) -> String:
	return CELLS_DIR.path_join(cell_name(cell))

static func cell_scene_path(cell: Vector2i) -> String:
	return cell_dir(cell).path_join("cell.scn")

static func cell_hlod_path(cell: Vector2i) -> String:
	return cell_dir(cell).path_join("cell_hlod.scn")

static func cell_nav_path(cell: Vector2i) -> String:
	return cell_dir(cell).path_join("cell_nav.res")

static func cell_data_path(cell: Vector2i) -> String:
	return cell_dir(cell).path_join("cell_data.tres")
