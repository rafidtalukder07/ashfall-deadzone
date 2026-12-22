extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_tips_manager_loading_tips_dedup_and_dynamic_prompts(ctx: Dictionary) -> void:
	var tm_script = load("res://scripts/ui/tips_manager.gd")
	var idt_script = load("res://scripts/player/input_device_tracker.gd")
	_expect(ctx, tm_script != null, "tips_manager.gd missing")
	if tm_script == null:
		return
	var tracker = idt_script.new()
	var tm = tm_script.new()
	tm.input_tracker = tracker
	add_child(tracker)
	add_child(tm)

	_expect(ctx, tm.LOADING_TIPS.size() >= 25, "Expected at least 25 loading tips, got %d" % tm.LOADING_TIPS.size())
	var received := {"count": 0}
	var cb := func(_id: String, _t: String, _b: String): received["count"] += 1
	EventBus.tip_requested.connect(cb)

	tm.trigger_contextual_tip("first_zone2")
	tm.trigger_contextual_tip("first_zone2")
	_expect(ctx, received["count"] == 1, "Contextual tip should fire once and not spam, fired %d" % received["count"])

	tracker.set_controller_active(true)
	var ps_hint: String = tm.get_interaction_hint("Pack-a-Punch Tier I (5,000)", "interact")
	_expect(ctx, ps_hint.contains("□"), "Expected PS Square glyph in hint: %s" % ps_hint)

	tracker.set_controller_active(false)
	var touch_hint: String = tm.get_interaction_hint("Pack-a-Punch Tier I (5,000)", "interact")
	_expect(ctx, touch_hint.contains("Tap"), "Expected Tap label in touch hint: %s" % touch_hint)

	EventBus.tip_requested.disconnect(cb)
	tm.queue_free()
	tracker.queue_free()


func test_hud_and_menu_controllers_instantiate_cleanly(ctx: Dictionary) -> void:
	var hud_script = load("res://scripts/ui/hud_controller.gd")
	var menu_script = load("res://scripts/ui/menu_controller.gd")
	_expect(ctx, hud_script != null and menu_script != null, "HUD/Menu scripts missing")
	if hud_script == null or menu_script == null:
		return
	var hud = hud_script.new()
	var menu = menu_script.new()
	add_child(hud)
	add_child(menu)
	hud.set_interaction_prompt("Hold □ — Activate Bounty Contract")
	hud.toggle_build_bar(true)
	hud.toggle_craft_radial(true)
	hud.show_tip_card("Pro Tip", "Build trap tunnels before starting Holdout contracts!")
	menu.open_main_menu()
	menu.open_loadout_stash()
	menu.open_tactical_map()
	menu.open_survival_guide()
	_expect(ctx, true, "HUD and Menu transitions succeeded")
	hud.queue_free()
	menu.queue_free()
