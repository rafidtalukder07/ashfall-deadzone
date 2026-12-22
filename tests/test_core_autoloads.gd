extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_reset_run_initializes_essence_and_materials(ctx: Dictionary) -> void:
	var gs = get_node_or_null("/root/GameState")
	_expect(ctx, gs != null, "GameState autoload missing")
	if gs == null:
		return
	gs.reset_run("extraction")
	_expect(ctx, gs.mode == "extraction", "Expected mode extraction")
	_expect(ctx, gs.essence == 500, "Expected starting essence 500, got %s" % str(gs.essence))
	for mat in ["timber", "scrap", "masonry", "electronics", "aether"]:
		_expect(ctx, gs.materials.get(mat, -1) == 0, "Expected %s == 0" % mat)


func test_spend_essence_checks_balance(ctx: Dictionary) -> void:
	var gs = get_node_or_null("/root/GameState")
	if gs == null:
		_expect(ctx, false, "GameState autoload missing")
		return
	gs.reset_run("extraction")
	_expect(ctx, gs.spend_essence(600) == false, "Should reject overspend")
	_expect(ctx, gs.essence == 500, "Balance should remain 500 after failed spend")
	_expect(ctx, gs.spend_essence(250) == true, "Should allow valid spend")
	_expect(ctx, gs.essence == 250, "Balance should be 250 after spend")


func test_consume_materials_is_atomic(ctx: Dictionary) -> void:
	var gs = get_node_or_null("/root/GameState")
	if gs == null:
		_expect(ctx, false, "GameState autoload missing")
		return
	gs.reset_run("extraction")
	gs.add_material("timber", 30)
	gs.add_material("scrap", 5)
	_expect(ctx, gs.consume_materials({"timber": 20, "scrap": 10}) == false, "Should reject insufficient scrap")
	_expect(ctx, gs.materials["timber"] == 30, "Timber must not be partially deducted")
	gs.add_material("scrap", 10)
	_expect(ctx, gs.consume_materials({"timber": 20, "scrap": 10}) == true, "Should succeed when funded")
	_expect(ctx, gs.materials["timber"] == 10, "Expected 10 timber left")
	_expect(ctx, gs.materials["scrap"] == 5, "Expected 5 scrap left")
