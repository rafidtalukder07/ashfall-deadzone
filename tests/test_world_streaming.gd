extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_world_config_zones_and_boundary_clamping(ctx: Dictionary) -> void:
	var wc = load("res://scripts/world/world_config.gd")
	_expect(ctx, wc != null, "world_config.gd missing")
	if wc == null:
		return
	_expect(ctx, wc.get_zone_tier(Vector3(0, 0, 0)) == 3, "Origin must be Zone 3")
	_expect(ctx, wc.get_zone_tier(Vector3(380, 0, 0)) == 2, "380m must be Zone 2")
	_expect(ctx, wc.get_zone_tier(Vector3(680, 0, 0)) == 1, "680m must be Zone 1")
	var clamped: Vector2i = wc.world_to_chunk(Vector3(-9999.0, 0.0, 9999.0))
	_expect(ctx, clamped.x == 0 and clamped.y == 15, "Expected clamped (0, 15), got %s" % str(clamped))


func test_chunk_streamer_limits_active_window_and_persists_deltas(ctx: Dictionary) -> void:
	var cs_script = load("res://scripts/world/chunk_streamer.gd")
	_expect(ctx, cs_script != null, "chunk_streamer.gd missing")
	if cs_script == null:
		return
	var streamer = cs_script.new()
	add_child(streamer)
	streamer.update_focus(Vector3.ZERO)
	_expect(ctx, streamer.get_active_chunk_count() <= 25 and streamer.get_active_chunk_count() > 0, "Active chunks should be 1..25, got %d" % streamer.get_active_chunk_count())
	streamer.record_prop_destroyed("8_8", "prop_car_0")
	# Move far away to unload chunk 8_8, then move back
	streamer.update_focus(Vector3(700, 0, 700))
	streamer.update_focus(Vector3.ZERO)
	var deltas: Dictionary = streamer.get_chunk_deltas()
	_expect(ctx, deltas.has("8_8") and deltas["8_8"].get("destroyed_props", []).has("prop_car_0"), "Destroyed prop must persist in chunk deltas")
	streamer.queue_free()


func test_destructible_prop_grants_materials_on_break(ctx: Dictionary) -> void:
	var prop_script = load("res://scripts/world/destructible_prop.gd")
	_expect(ctx, prop_script != null, "destructible_prop.gd missing")
	if prop_script == null:
		return
	GameState.reset_run("extraction")
	var prop = prop_script.new()
	prop.prop_id = "test_crate_1"
	prop.chunk_key = "8_8"
	prop.material_id = "timber"
	prop.yield_amount = 25
	prop.max_hp = 50.0
	add_child(prop)
	_expect(ctx, prop.apply_damage(20.0, Vector3.ZERO) == false, "Prop should survive 20/50 dmg")
	_expect(ctx, prop.apply_damage(35.0, Vector3.ZERO) == true, "Prop should break on 55/50 dmg")
	_expect(ctx, int(GameState.materials["timber"]) == 25, "Expected 25 timber awarded, got %d" % int(GameState.materials["timber"]))
	prop.queue_free()
