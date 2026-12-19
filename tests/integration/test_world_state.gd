extends TestCase
## WorldState cell deltas: destroy and move props, drive away so their cell unloads, come back,
## and the changes are still there. Also the save format survives a JSON round trip.

const CELL := Vector2i(0, 0)

func _settle(s: WorldStreamer) -> void:
	var n := 0
	while not s.is_settled() and n < 2000:
		await tree.process_frame
		n += 1

func test_changes_survive_unload() -> bool:
	WorldState.clear()
	var focus := Node3D.new()
	tree.root.add_child(focus)
	var s := WorldStreamer.new()
	s.focus = focus
	tree.root.add_child(s)
	focus.global_position = WorldGrid.cell_centre(CELL)
	await _settle(s)
	var c := s.cell_node(CELL)
	assert_true(c != null, "cell (0,0) loaded")
	if c == null:
		s.free(); focus.free()
		return true
	var gone := c.prop(5)
	var moved := c.prop(7)
	var moved_to := moved.position + Vector3(2.0, 0, 1.0)
	gone.destroy()
	moved.move_to(moved_to, 0.5)
	assert_eq(WorldState.cell_delta_count(CELL), 2, "two deltas recorded")
	var node_before := c.get_instance_id()

	# Leave: (-9,-9) is in the world, more than 3 cells from every core cell.
	focus.global_position = WorldGrid.cell_centre(Vector2i(-9, -9))
	await _settle(s)
	assert_true(not s.is_loaded(CELL) and s.loaded_cells().is_empty(), "every city cell unloaded")
	assert_true(not is_instance_id_valid(node_before), "old cell node freed")

	# Come back: a new node, the same changes.
	focus.global_position = WorldGrid.cell_centre(CELL)
	await _settle(s)
	var c2 := s.cell_node(CELL)
	assert_true(c2 != null and c2.get_instance_id() != node_before, "cell reloaded as a new node")
	if c2 != null:
		assert_eq(c2.applied_deltas, 2, "two deltas applied on load")
		assert_true(c2.prop(5).destroyed and c2.prop(5).collision_layer == 0, "destroyed prop still destroyed")
		assert_true(c2.prop(7).position.distance_to(moved_to) < 0.001, "moved prop still moved")
		assert_near(c2.prop(7).rotation.y, 0.5, 0.001, "moved prop keeps its yaw")
		assert_true(not c2.prop(6).destroyed and c2.prop(6).collision_layer != 0, "untouched prop untouched")
		# Physics agrees: a ray through the destroyed prop hits nothing on its layer.
		await tree.physics_frame
		await tree.physics_frame
		var at := c2.position + c2.prop(5).position
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 10, 0), at - Vector3(0, 1, 0), Layers.WORLD_DYNAMIC)
		assert_true(c2.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "nothing to hit where it was")
		var at6 := c2.position + c2.prop(6).position
		q = PhysicsRayQueryParameters3D.create(at6 + Vector3(0, 10, 0), at6 - Vector3(0, 1, 0), Layers.WORLD_DYNAMIC)
		assert_true(not c2.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "untouched prop still hit")
	# Other cells never see these deltas.
	var other := s.cell_node(Vector2i(1, 0))
	assert_true(other != null and other.applied_deltas == 0 and not other.prop(5).destroyed, "neighbour cell unaffected")
	s.free()
	focus.free()
	WorldState.clear()
	return true

func test_save_format_round_trip() -> bool:
	WorldState.clear()
	WorldState.record_destroyed(Vector2i(-3, 2), 12)
	WorldState.record_moved(Vector2i(1, -1), 4, Vector3(10, 0.5, 20), 1.25)
	WorldState.record_opened(Vector2i(1, -1), 9, true)
	WorldState.record_moved(Vector2i(-3, 2), 12, Vector3.ZERO, 0.0)   # destroyed wins
	var text := JSON.stringify(WorldState.to_dict())
	WorldState.clear()
	assert_eq(WorldState.total_delta_count(), 0, "cleared")
	assert_true(WorldState.from_dict(JSON.parse_string(text)), "loads its own save")
	assert_eq(WorldState.total_delta_count(), 3, "three deltas back")
	assert_eq(WorldState.delta(Vector2i(-3, 2), 12).get("s"), "destroyed", "destroyed kept")
	var m := WorldState.delta(Vector2i(1, -1), 4)
	assert_true(m.get("s") == "moved" and is_equal_approx(float(m["p"][2]), 20.0) and is_equal_approx(float(m["yaw"]), 1.25), "moved kept")
	assert_eq(WorldState.delta(Vector2i(1, -1), 9).get("open"), true, "opened kept")
	assert_true(not WorldState.from_dict({"version": 99, "cells": {}}), "refuses a newer save")
	assert_true(WorldState.last_error.contains("99"), "and says why")
	WorldState.clear()
	return true
