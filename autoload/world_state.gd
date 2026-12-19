extends Node
## WorldState (autoload): what the player changed in the streamed world, per cell, as plain data
## (Architecture §3.13 cell deltas). A cell's deltas are applied whenever that cell enters the
## tree (Cell._ready), so changes survive the cell unloading and loading again.
## In memory only for now; to_dict()/from_dict() are the save format for M5 (JSON-ready:
## string keys, numbers and arrays only, integer version).
##
## Layout: _cells["x_z"][prop_id] = {"s": "destroyed"} | {"s": "moved", "p": [x, y, z], "yaw": r}
##                                  | {"s": "opened", "open": bool}

const VERSION := 1
const DESTROYED := "destroyed"
const MOVED := "moved"
const OPENED := "opened"

signal changed(cell: Vector2i, prop_id: int)

var _cells: Dictionary = {}
var last_error := ""   ## why the last from_dict() failed (the caller tells the player)

func record_destroyed(cell: Vector2i, prop_id: int) -> void:
	_put(cell, prop_id, {"s": DESTROYED})

## `local_pos` is in cell space (props are children of their cell's Props node at the cell origin).
func record_moved(cell: Vector2i, prop_id: int, local_pos: Vector3, yaw: float) -> void:
	var d := delta(cell, prop_id)
	if d.get("s") == DESTROYED:
		return   # destroyed wins over later moves
	_put(cell, prop_id, {"s": MOVED, "p": [local_pos.x, local_pos.y, local_pos.z], "yaw": yaw})

func record_opened(cell: Vector2i, prop_id: int, open: bool) -> void:
	_put(cell, prop_id, {"s": OPENED, "open": open})

func delta(cell: Vector2i, prop_id: int) -> Dictionary:
	return _cells.get(WorldGrid.cell_name(cell), {}).get(prop_id, {})

func cell_delta_count(cell: Vector2i) -> int:
	return _cells.get(WorldGrid.cell_name(cell), {}).size()

func total_delta_count() -> int:
	var n := 0
	for k in _cells:
		n += _cells[k].size()
	return n

func clear() -> void:
	_cells.clear()

## Re-apply every stored change to a freshly loaded cell. Returns how many props it touched.
func apply_to(c: Cell) -> int:
	var deltas: Dictionary = _cells.get(WorldGrid.cell_name(c.cell), {})
	var n := 0
	for prop_id in deltas:
		var p := c.prop(prop_id)
		if p == null:
			continue   # content changed since the save: drop silently, the id no longer exists
		var d: Dictionary = deltas[prop_id]
		match d.get("s"):
			DESTROYED:
				p.apply_destroyed()
			MOVED:
				var a: Array = d["p"]
				p.apply_moved(Vector3(a[0], a[1], a[2]), float(d.get("yaw", 0.0)))
			OPENED:
				p.apply_opened(bool(d.get("open", true)))
		n += 1
	return n

## Save format (M5). Keys become strings so the dictionary survives JSON.
func to_dict() -> Dictionary:
	var cells := {}
	for k in _cells:
		var props := {}
		for prop_id in _cells[k]:
			props[str(prop_id)] = (_cells[k][prop_id] as Dictionary).duplicate(true)
		cells[k] = props
	return {"version": VERSION, "cells": cells}

func from_dict(data: Dictionary) -> bool:
	var v := int(data.get("version", 0))
	if v < 1 or v > VERSION:
		last_error = "world state version %d is not supported (this build reads 1..%d)" % [v, VERSION]
		return false
	last_error = ""
	_cells.clear()
	var cells: Dictionary = data.get("cells", {})
	for k in cells:
		var props := {}
		for id_text in cells[k]:
			props[int(id_text)] = (cells[k][id_text] as Dictionary).duplicate(true)
		_cells[String(k)] = props
	return true

func _put(cell: Vector2i, prop_id: int, d: Dictionary) -> void:
	var key := WorldGrid.cell_name(cell)
	if not _cells.has(key):
		_cells[key] = {}
	_cells[key][prop_id] = d
	changed.emit(cell, prop_id)
