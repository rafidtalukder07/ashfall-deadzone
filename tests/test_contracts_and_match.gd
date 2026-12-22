extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_all_six_contracts_start_progress_and_pay_rewards(ctx: Dictionary) -> void:
	var cm_script = load("res://scripts/systems/contract_manager.gd")
	_expect(ctx, cm_script != null, "contract_manager.gd missing")
	if cm_script == null:
		return
	var cm = cm_script.new()
	add_child(cm)
	for ctype in ["bounty", "holdout", "spore_purge", "safe_crack", "stronghold", "escort"]:
		GameState.reset_run("extraction")
		var before_essence: int = GameState.essence
		_expect(ctx, cm.start_contract(ctype, 2, Vector3.ZERO) == true, "Failed to start %s" % ctype)
		cm.report_progress(100.0)
		_expect(ctx, cm.active_contract.is_empty(), "%s should finish at 100%%" % ctype)
		_expect(ctx, GameState.essence > before_essence, "%s should reward Essence" % ctype)
	cm.queue_free()


func test_ability_manager_perks_and_field_abilities(ctx: Dictionary) -> void:
	var am_script = load("res://scripts/systems/ability_manager.gd")
	_expect(ctx, am_script != null, "ability_manager.gd missing")
	if am_script == null:
		return
	GameState.reset_run("extraction")
	GameState.add_essence(5000)
	var am = am_script.new()
	add_child(am)
	_expect(ctx, am.buy_perk("juggernog") == true, "Should buy Juggernog")
	_expect(ctx, am.buy_perk("juggernog") == false, "Should reject duplicate Juggernog")
	_expect(ctx, am.has_perk("juggernog") == true, "Should own Juggernog")
	am.equip_ability("frenzied_guard")
	_expect(ctx, am.activate_ability() == false, "Should not activate at 0%% charge")
	am.add_charge(25)
	_expect(ctx, am.activate_ability() == true, "Should activate at 100%% charge")
	_expect(ctx, am.activate_ability() == false, "Charge should reset after activation")
	am.queue_free()


func test_match_manager_extraction_storm_exfil_and_endless(ctx: Dictionary) -> void:
	var mm_script = load("res://scripts/systems/match_manager.gd")
	_expect(ctx, mm_script != null, "match_manager.gd missing")
	if mm_script == null:
		return
	var mm = mm_script.new()
	add_child(mm)
	mm.start_match("extraction")
	mm.tick_match(2705.0)
	_expect(ctx, GameState.storm_active == true, "Storm must activate after 45 min in extraction mode")
	_expect(ctx, mm.call_exfil(Vector3(-640, 0, 560)) == true, "Exfil call should start")
	_expect(ctx, mm.exfil_state == "incoming", "Exfil state should be incoming")

	mm.start_match("endless")
	mm.tick_match(5000.0)
	_expect(ctx, GameState.storm_active == false, "Storm must never activate in endless mode")
	mm.queue_free()
