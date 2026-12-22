extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_menu_focus_targets_new_live_button_not_freed_old_button(ctx: Dictionary) -> void:
	var menu_script = load("res://scripts/ui/menu_controller.gd")
	var menu = menu_script.new()
	add_child(menu)
	menu.open_main_menu()
	var old_first: Button = null
	for c in menu._content_box.get_children():
		if c is Button:
			old_first = c
			break
	menu.open_loadout_stash()
	var new_first: Button = null
	for c in menu._content_box.get_children():
		if c is Button:
			new_first = c
			break
	_expect(ctx, old_first != null and new_first != null and old_first != new_first, "New menu must remove old buttons before focusing new ones")
	_expect(ctx, not new_first.is_queued_for_deletion(), "Focused button must not be queued for deletion")
	menu.queue_free()


func test_flow_field_only_breaches_when_adjacent_and_never_from_unvisited_inf(ctx: Dictionary) -> void:
	var ff_script = load("res://scripts/ai/flow_field_grid.gd")
	var ff = ff_script.new()
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			ff.set_cell_wall(Vector2i(dx, dz), 100.0 if (dx == 1 and dz == 0) else 500.0, "wall_%d_%d" % [dx, dz])
	ff.rebuild_around(Vector3.ZERO, 8)
	# Far outside (45m away, outside 8-cell=24m radius): must NOT remotely breach wall
	var far_sample: Dictionary = ff.sample_direction(Vector3(45.0, 0.0, 0.0))
	_expect(ctx, str(far_sample.get("breach_piece_id", "")) == "", "Far zombie must not remotely breach wall, got %s" % str(far_sample.get("breach_piece_id", "")))
	# Immediately adjacent to wall_1_0 (cell (2,0) -> x=6.0): MUST return wall_1_0
	var adj_sample: Dictionary = ff.sample_direction(Vector3(6.0, 0.0, 0.0))
	_expect(ctx, str(adj_sample.get("breach_piece_id", "")) == "wall_1_0", "Adjacent zombie must breach wall_1_0, got %s" % str(adj_sample.get("breach_piece_id", "")))


func test_pack_manager_rejects_path_traversal_and_sanitizes_pack_id(ctx: Dictionary) -> void:
	var pm = get_node_or_null("/root/PackManager")
	_expect(ctx, pm != null, "PackManager missing")
	if pm == null:
		return
	_expect(ctx, pm.is_valid_pack_id("hd_textures_v1") == true, "Valid pack_id should pass")
	_expect(ctx, pm.is_valid_pack_id("../evil") == false, "Path traversal pack_id must be rejected")
	_expect(ctx, pm.is_valid_pack_id("sub/dir") == false, "Slash in pack_id must be rejected")


func test_save_manager_validates_corrupt_array_types_and_endless_deltas(ctx: Dictionary) -> void:
	var sm = get_node_or_null("/root/SaveManager")
	if sm == null:
		_expect(ctx, false, "SaveManager missing")
		return
	var bad_path := "user://saves/test_bad_types.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var f := FileAccess.open(bad_path, FileAccess.WRITE)
	f.store_string('{"unlocked_schematics": "not_an_array", "stash": 123, "insured_slots": [999, null], "material_bank": {"scrap": "bad"}}')
	f.close()
	var p: Dictionary = sm.load_profile(bad_path)
	_expect(ctx, p["unlocked_schematics"] is Array, "unlocked_schematics must recover to Array")
	_expect(ctx, p["stash"] is Array, "stash must recover to Array")
	_expect(ctx, p["insured_slots"].size() == 2 and p["insured_slots"][0] is String, "insured_slots must recover to valid weapon strings")


func test_build_grid_prevents_same_cell_stacking_and_persists_traps(ctx: Dictionary) -> void:
	var bg_script = load("res://scripts/building/build_grid_manager.gd")
	var ff_script = load("res://scripts/ai/flow_field_grid.gd")
	GameState.reset_run("extraction")
	GameState.add_material("timber", 100)
	GameState.add_material("scrap", 100)
	var bg = bg_script.new()
	bg.flow_field = ff_script.new()
	add_child(bg)
	var p1: String = bg.place_piece("floor", Vector3(3.0, 0.0, 3.0), 0, 0)
	var p2: String = bg.place_piece("floor", Vector3(3.0, 0.0, 3.0), 0, 0)
	_expect(ctx, p1 != "" and p2 == "", "Must not stack two pieces in identical cell")
	_expect(ctx, bg.place_trap("floor_spikes", p1) == true, "Trap placement should succeed")
	var exported: Dictionary = bg.export_chunk_deltas()
	var serialized: String = JSON.stringify(exported)
	_expect(ctx, serialized.contains("floor_spikes"), "Exported deltas must preserve mounted traps")
	bg.queue_free()


func test_main_station_interaction_and_redeploy_resets_perks_and_stats(ctx: Dictionary) -> void:
	var packed = load("res://scenes/main.tscn")
	var main = packed.instantiate()
	add_child(main)
	main._on_deploy_requested("extraction")
	GameState.add_essence(20000)
	# Buy Juggernog + interact with PaP station + call Exfil
	_expect(ctx, main.ability_manager.buy_perk("juggernog") == true, "Should buy Juggernog")
	_expect(ctx, is_equal_approx(main.player.max_hp, 250.0), "Juggernog should set max_hp to 250")
	_expect(ctx, main.interact_with_station("pap", {"zone_tier": 1}) == true, "PaP I station interaction must work")
	_expect(ctx, main.weapon_controller.get_current_weapon()["pap_tier"] == 1, "Weapon must be PaP Tier 1")
	_expect(ctx, main.interact_with_station("contract", {"contract_type": "bounty", "zone_tier": 1}) == true, "Contract station interaction must work")
	_expect(ctx, not main.contract_manager.active_contract.is_empty(), "Contract must be active")
	_expect(ctx, main.interact_with_station("exfil", {"world_pos": Vector3(-640, 0, 560)}) == true, "Exfil call must work")
	_expect(ctx, main.match_manager.exfil_state == "incoming", "Exfil must be incoming")

	# Redeploy must reset Juggernog max_hp, active contracts, and armor plates cleanly
	main._on_deploy_requested("extraction")
	_expect(ctx, is_equal_approx(main.player.max_hp, 150.0), "Redeploy must reset max_hp to 150, got %f" % main.player.max_hp)
	_expect(ctx, main.contract_manager.active_contract.is_empty(), "Redeploy must clear old contracts")
	main.queue_free()


func test_world_escort_route_stays_within_bounds(ctx: Dictionary) -> void:
	var wc = load("res://scripts/world/world_config.gd")
	var pts: PackedVector3Array = wc.get_escort_route(Vector2i(15, 15))
	for p in pts:
		_expect(ctx, absf(p.x) <= 795.0 and absf(p.z) <= 795.0, "Escort waypoint out of bounds: %s" % str(p))
