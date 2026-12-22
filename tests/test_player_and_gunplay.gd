extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_input_device_tracker_switches_ps_and_touch_prompts(ctx: Dictionary) -> void:
	var idt_script = load("res://scripts/player/input_device_tracker.gd")
	_expect(ctx, idt_script != null, "input_device_tracker.gd missing")
	if idt_script == null:
		return
	var tracker = idt_script.new()
	add_child(tracker)
	var emitted := {"count": 0, "last": false}
	var cb := func(is_ctrl: bool):
		emitted["count"] += 1
		emitted["last"] = is_ctrl
	EventBus.input_mode_changed.connect(cb)
	tracker.set_controller_active(true)
	_expect(ctx, tracker.get_prompt("interact") == "□", "Expected PS Square glyph, got %s" % tracker.get_prompt("interact"))
	_expect(ctx, tracker.get_prompt("build_mode") == "D-Pad Up", "Expected D-Pad Up")
	tracker.set_controller_active(false)
	_expect(ctx, tracker.get_prompt("interact").contains("Tap"), "Expected Touch label, got %s" % tracker.get_prompt("interact"))
	_expect(ctx, emitted["count"] >= 1 and emitted["last"] == false, "Expected input_mode_changed signal")
	EventBus.input_mode_changed.disconnect(cb)
	tracker.queue_free()


func test_fps_controller_deadzone_and_armor_absorption(ctx: Dictionary) -> void:
	var fps_script = load("res://scripts/player/fps_controller.gd")
	_expect(ctx, fps_script != null, "fps_controller.gd missing")
	if fps_script == null:
		return
	var fps = fps_script.new()
	add_child(fps)
	var filtered: Vector2 = fps.apply_stick_curve(Vector2(0.05, 0.0), 0.12, 2.0)
	_expect(ctx, filtered == Vector2.ZERO, "Deadzone must zero out 0.05 stick drift")
	var full: Vector2 = fps.apply_stick_curve(Vector2(1.0, 0.0), 0.12, 2.0)
	_expect(ctx, is_equal_approx(full.length(), 1.0), "Full deflection must return unit length")
	fps.hp = 100.0
	fps.armor = 100.0
	fps.take_damage(50.0)
	_expect(ctx, is_equal_approx(fps.armor, 50.0) and is_equal_approx(fps.hp, 100.0), "Armor should absorb damage first")
	fps.take_damage(80.0)
	_expect(ctx, is_equal_approx(fps.armor, 0.0) and is_equal_approx(fps.hp, 70.0), "Overflow damage should reduce HP")
	fps.queue_free()


func test_weapon_controller_fire_reload_pap_and_mod(ctx: Dictionary) -> void:
	var wc_script = load("res://scripts/player/weapon_controller.gd")
	_expect(ctx, wc_script != null, "weapon_controller.gd missing")
	if wc_script == null:
		return
	var wc = wc_script.new()
	add_child(wc)
	wc.equip_loadout("m4_carbine", "pistol_9mm")
	var mag_before: int = wc.get_current_weapon()["mag"]
	var shot: Dictionary = wc.fire_shot()
	_expect(ctx, shot.get("fired", false) == true, "Weapon should fire")
	_expect(ctx, wc.get_current_weapon()["mag"] == mag_before - 1, "Mag should decrement by 1")
	_expect(ctx, wc.reload() == true, "Reload should succeed")
	_expect(ctx, wc.get_current_weapon()["mag"] == mag_before, "Mag should refill on reload")
	_expect(ctx, wc.upgrade_pap(1) == true, "PaP I upgrade should succeed")
	_expect(ctx, wc.get_current_weapon()["mag_size"] == mag_before * 2, "PaP I must double magazine size")
	wc.set_ammo_mod("cryo")
	_expect(ctx, wc.get_current_weapon()["ammo_mod"] == "cryo", "Ammo mod must be set to cryo")
	wc.queue_free()
