extends Node
## Persistent local save manager: profile.json (rank, insured slots, stash, schematics, material bank)
## and endless_world.json (chunk & fortification deltas) with atomic writes and strict type recovery.

const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const DEFAULT_PROFILE_PATH: String = "user://saves/profile.json"
const DEFAULT_ENDLESS_PATH: String = "user://saves/endless_world.json"

var profile: Dictionary = {}


func _ready() -> void:
	load_profile(DEFAULT_PROFILE_PATH)


func _make_default_profile() -> Dictionary:
	return {
		"version": 1,
		"rank": 1,
		"xp": 0,
		"insured_slots": ["m4_carbine", "pistol_9mm"],
		"contraband": [],
		"stash": [],
		"unlocked_weapons": ["m4_carbine", "pdw_9mm", "pump_12ga", "pistol_9mm", "ak_heavy", "dmr_marksman"],
		"unlocked_schematics": ["pap_crystal_1"],
		"material_bank": {
			"timber": 0,
			"scrap": 0,
			"masonry": 0,
			"electronics": 0,
			"aether": 0,
		},
		"seen_tips": [],
		"settings": {
			"look_sensitivity": 1.0,
			"ads_sensitivity": 0.65,
			"deadzone": 0.12,
			"aim_assist": true,
			"rumble": true,
			"target_120fps": true,
			"invert_y": false,
		},
	}


func reset_profile_to_defaults() -> void:
	profile = _make_default_profile()


func _parse_json_safe(raw: String):
	var j := JSON.new()
	if j.parse(raw) != OK:
		return null
	return j.data


func _atomic_write_json(path: String, data: Dictionary) -> bool:
	var dir_path := path.get_base_dir()
	var abs_dir := ProjectSettings.globalize_path(dir_path)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var tmp_path := path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(path)
	if DirAccess.rename_absolute(abs_tmp, abs_dst) != OK:
		# Fallback if rename fails across filesystem boundaries
		var f2 := FileAccess.open(path, FileAccess.WRITE)
		if f2 == null:
			return false
		f2.store_string(JSON.stringify(data, "\t"))
		f2.close()
		DirAccess.remove_absolute(abs_tmp)
	return true


func load_profile(path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	var defaults := _make_default_profile()
	if not FileAccess.file_exists(path):
		profile = defaults
		return profile
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		profile = defaults
		return profile
	var parsed = _parse_json_safe(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		profile = defaults
		return profile

	# Strict per-type merge so corrupt JSON types can never crash callers
	for k in defaults.keys():
		if not parsed.has(k):
			continue
		var def_val = defaults[k]
		var in_val = parsed[k]
		if typeof(def_val) == TYPE_DICTIONARY and typeof(in_val) == TYPE_DICTIONARY:
			var merged: Dictionary = def_val.duplicate(true)
			for sub_k in def_val.keys():
				if in_val.has(sub_k) and typeof(in_val[sub_k]) in [typeof(def_val[sub_k]), TYPE_FLOAT, TYPE_INT]:
					if typeof(def_val[sub_k]) == TYPE_INT:
						merged[sub_k] = int(in_val[sub_k])
					elif typeof(def_val[sub_k]) == TYPE_FLOAT:
						merged[sub_k] = float(in_val[sub_k])
					elif typeof(def_val[sub_k]) == TYPE_BOOL and typeof(in_val[sub_k]) == TYPE_BOOL:
						merged[sub_k] = bool(in_val[sub_k])
			defaults[k] = merged
		elif typeof(def_val) == TYPE_ARRAY and typeof(in_val) == TYPE_ARRAY:
			defaults[k] = in_val.duplicate(true)
		elif typeof(def_val) == TYPE_INT and typeof(in_val) in [TYPE_INT, TYPE_FLOAT]:
			defaults[k] = int(in_val)

	# Guarantee 2 valid insured weapon string IDs
	var valid_insured: Array = []
	for slot in defaults["insured_slots"]:
		if typeof(slot) == TYPE_STRING and WeaponCatalog.WEAPONS.has(slot):
			valid_insured.append(slot)
	while valid_insured.size() < 2:
		valid_insured.append("m4_carbine" if valid_insured.is_empty() else "pistol_9mm")
	defaults["insured_slots"] = valid_insured.slice(0, 2)

	profile = defaults
	return profile


func save_profile(path: String = DEFAULT_PROFILE_PATH) -> bool:
	return _atomic_write_json(path, profile)


func commit_exfil(run_summary: Dictionary, path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	var excess_essence: int = GameState.essence
	var kills: int = int(run_summary.get("kills", GameState.kills_this_run))
	var contracts: int = int(run_summary.get("contracts", GameState.contracts_completed))
	var xp_gained: int = int(excess_essence / 10) + kills * 15 + contracts * 350

	profile["xp"] = int(profile.get("xp", 0)) + xp_gained
	profile["rank"] = 1 + int(int(profile["xp"]) / 1500)

	var bank: Dictionary = profile["material_bank"]
	var banked: Dictionary = GameState.materials.duplicate()
	for mat_id in GameState.MATERIAL_IDS:
		bank[mat_id] = int(bank.get(mat_id, 0)) + int(GameState.materials.get(mat_id, 0))

	var unlocked: Array = profile["unlocked_schematics"]
	var newly_unlocked: Array[String] = []
	for schem_id in GameState.backpack_schematics:
		if not unlocked.has(schem_id):
			unlocked.append(schem_id)
			newly_unlocked.append(schem_id)

	for item in GameState.backpack_items:
		profile["stash"].append(item)

	GameState.backpack_schematics.clear()
	GameState.backpack_items.clear()
	save_profile(path)
	return {
		"outcome": "exfil",
		"xp_gained": xp_gained,
		"rank": profile["rank"],
		"newly_unlocked_schematics": newly_unlocked,
		"banked_materials": banked,
	}


func commit_death(path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	GameState.backpack_schematics.clear()
	GameState.backpack_items.clear()
	profile["contraband"] = []
	if not (profile.get("insured_slots", []) is Array) or profile["insured_slots"].size() < 2:
		profile["insured_slots"] = ["m4_carbine", "pistol_9mm"]
	save_profile(path)
	return {
		"outcome": "kia",
		"insured_slots_preserved": profile["insured_slots"].duplicate(),
	}


func craft_schematic(schematic_id: String, path: String = DEFAULT_PROFILE_PATH) -> bool:
	if not CraftCatalog.SCHEMATICS.has(schematic_id):
		return false
	if not profile["unlocked_schematics"].has(schematic_id):
		return false
	var schem: Dictionary = CraftCatalog.SCHEMATICS[schematic_id]
	var cost: Dictionary = schem["cost"]
	var bank: Dictionary = profile["material_bank"]
	for mat_id in cost.keys():
		if int(bank.get(mat_id, 0)) < int(cost[mat_id]):
			return false
	for mat_id in cost.keys():
		bank[mat_id] = int(bank[mat_id]) - int(cost[mat_id])
	profile["stash"].append({
		"schematic_id": schematic_id,
		"name": schem["name"],
		"item_type": schem["item_type"],
		"tier": schem.get("tier", 1),
		"weapon_id": schem.get("weapon_id", ""),
	})
	save_profile(path)
	return true


func save_endless_deltas(deltas: Dictionary, path: String = DEFAULT_ENDLESS_PATH) -> bool:
	return _atomic_write_json(path, deltas)


func load_endless_deltas(path: String = DEFAULT_ENDLESS_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = _parse_json_safe(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
