extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_catalog_counts_and_weapon_math(ctx: Dictionary) -> void:
	var wc = load("res://scripts/data/weapon_catalog.gd")
	var zc = load("res://scripts/data/zombie_catalog.gd")
	var cc = load("res://scripts/data/craft_catalog.gd")
	_expect(ctx, wc != null and zc != null and cc != null, "Catalog scripts missing")
	if wc == null or zc == null or cc == null:
		return
	_expect(ctx, wc.WEAPONS.size() == 13, "Expected 13 weapons, got %d" % wc.WEAPONS.size())
	_expect(ctx, zc.VARIANTS.size() == 11, "Expected 11 zombie variants, got %d" % zc.VARIANTS.size())
	_expect(ctx, cc.TRAPS.size() == 6, "Expected 6 traps, got %d" % cc.TRAPS.size())
	_expect(ctx, cc.PERKS.size() == 6, "Expected 6 perks, got %d" % cc.PERKS.size())
	_expect(ctx, cc.ABILITIES.size() == 4, "Expected 4 abilities, got %d" % cc.ABILITIES.size())
	var base_dmg: float = float(wc.WEAPONS["m4_carbine"]["damage"])
	var pap3_leg: float = wc.compute_damage("m4_carbine", 4, 3, false)
	_expect(ctx, is_equal_approx(pap3_leg, base_dmg * 4.0 * 8.0), "Expected Legendary PaP III = 32x base, got %f" % pap3_leg)


func test_save_manager_recovers_from_corrupt_json(ctx: Dictionary) -> void:
	var sm = get_node_or_null("/root/SaveManager")
	_expect(ctx, sm != null, "SaveManager autoload missing")
	if sm == null:
		return
	var test_path := "user://saves/test_corrupt_profile.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var f := FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{truncated_corrupt_json")
	f.close()
	var profile: Dictionary = sm.load_profile(test_path)
	_expect(ctx, profile.has("insured_slots") and profile["insured_slots"].size() == 2, "Should fall back to 2 insured slots on corrupt JSON")
	_expect(ctx, profile.has("material_bank"), "Should restore default material_bank")


func test_death_clears_contraband_but_preserves_insured_slots(ctx: Dictionary) -> void:
	var sm = get_node_or_null("/root/SaveManager")
	var gs = get_node_or_null("/root/GameState")
	if sm == null or gs == null:
		_expect(ctx, false, "Autoloads missing")
		return
	sm.reset_profile_to_defaults()
	sm.profile["contraband"] = [{"weapon_id": "ak_heavy"}]
	gs.reset_run("extraction")
	gs.backpack_schematics.append("aether_tool_rare")
	gs.add_material("scrap", 50)
	sm.commit_death()
	_expect(ctx, sm.profile["insured_slots"].size() == 2, "Must preserve 2 insured slots to prevent soft-lock")
	_expect(ctx, gs.backpack_schematics.is_empty(), "Death must clear unextracted schematics")
	_expect(ctx, sm.profile["contraband"].is_empty(), "Death must clear deployed contraband")


func test_exfil_banks_materials_converts_essence_and_crafts_without_cooldown(ctx: Dictionary) -> void:
	var sm = get_node_or_null("/root/SaveManager")
	var gs = get_node_or_null("/root/GameState")
	if sm == null or gs == null:
		_expect(ctx, false, "Autoloads missing")
		return
	sm.reset_profile_to_defaults()
	gs.reset_run("extraction")
	gs.add_essence(2500)
	gs.add_material("scrap", 80)
	gs.add_material("aether", 25)
	gs.backpack_schematics.append("aether_tool_rare")
	var summary: Dictionary = sm.commit_exfil({"kills": 40, "contracts": 2})
	_expect(ctx, int(summary["xp_gained"]) > 0, "Exfil should convert excess essence to XP")
	_expect(ctx, int(sm.profile["material_bank"]["scrap"]) == 80, "Exfil should bank scrap")
	_expect(ctx, sm.profile["unlocked_schematics"].has("aether_tool_rare"), "Exfil should unlock extracted schematic")
	_expect(ctx, sm.craft_schematic("aether_tool_rare") == true, "Should craft unlocked schematic from material bank with no timer")
	_expect(ctx, sm.profile["stash"].size() >= 1, "Crafted item should appear in stash")
