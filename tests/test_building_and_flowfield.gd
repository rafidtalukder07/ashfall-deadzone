extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_build_grid_snaps_places_and_upgrades_tiers(ctx: Dictionary) -> void:
	var bg_script = load("res://scripts/building/build_grid_manager.gd")
	var ff_script = load("res://scripts/ai/flow_field_grid.gd")
	_expect(ctx, bg_script != null and ff_script != null, "Building/FlowField scripts missing")
	if bg_script == null or ff_script == null:
		return
	GameState.reset_run("extraction")
	GameState.add_material("timber", 50)
	GameState.add_material("masonry", 50)
	GameState.add_material("scrap", 50)

	var ff = ff_script.new()
	var bg = bg_script.new()
	bg.flow_field = ff
	add_child(bg)

	var snapped: Vector3 = bg.snap_to_grid(Vector3(4.2, 0.0, 5.1))
	_expect(ctx, is_equal_approx(snapped.x, 3.0) and is_equal_approx(snapped.z, 6.0), "Expected 3m snap (3,0,6), got %s" % str(snapped))

	var pid: String = bg.place_piece("full_wall", Vector3(4.2, 0.0, 5.1), 0, 0)
	_expect(ctx, pid != "", "Should place wood full_wall")
	_expect(ctx, bg.upgrade_piece(pid) == true, "Should upgrade Wood -> Stone")
	_expect(ctx, bg.upgrade_piece(pid) == true, "Should upgrade Stone -> Metal")
	_expect(ctx, bg.upgrade_piece(pid) == false, "Should not upgrade beyond Metal")
	bg.queue_free()


func test_flow_field_funnels_around_partial_wall_and_breaches_closed_ring(ctx: Dictionary) -> void:
	var ff_script = load("res://scripts/ai/flow_field_grid.gd")
	if ff_script == null:
		_expect(ctx, false, "flow_field_grid.gd missing")
		return
	var ff = ff_script.new()
	# Closed 3x3 ring around (0, 0) with one weak wall at (1, 0)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			var hp: float = 100.0 if (dx == 1 and dz == 0) else 500.0
			var id := "wall_%d_%d" % [dx, dz]
			ff.set_cell_wall(Vector2i(dx, dz), hp, id)
	ff.rebuild_around(Vector3.ZERO, 8)
	var sample: Dictionary = ff.sample_direction(Vector3(9.0, 0.0, 0.0))
	_expect(ctx, sample.get("dir", Vector3.ZERO).length() > 0.1, "Flow field must return non-zero direction even when walled off")
	_expect(ctx, str(sample.get("breach_piece_id", "")) == "wall_1_0", "Expected breach target wall_1_0, got %s" % str(sample.get("breach_piece_id", "")))
	# Boundary safety at world edge
	var edge_sample: Dictionary = ff.sample_direction(Vector3(800.0, 0.0, -800.0))
	_expect(ctx, edge_sample.has("dir"), "Edge sampling must not crash")
