extends Node
## Persistent local save manager: profile.json (rank, insured slots, stash, schematics, material bank)
## and endless_world.json (chunk deltas for Endless Free-Roam mega-forts).

const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")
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


func load_profile(path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	var defaults := _make_default_profile()
	if not FileAccess.file_exists(path):
		profile = defaults
		return profile
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		profile = defaults
		return profile
	var raw := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		profile = defaults
		return profile
	# Merge parsed keys safely onto defaults so missing fields never break callers
	for k in defaults.keys():
		if parsed.has(k):
			if typeof(defaults[k]) == TYPE_DICTIONARY and typeof(parsed[k]) == TYPE_DICTIONARY:
				var merged: Dictionary = defaults[k].duplicate(true)
				for sub_k in parsed[k].keys():
					merged[sub_k] = parsed[k][sub_k]
				defaults[k] = merged
			else:
				defaults[k] = parsed[k]
	# Guarantee 2 insured slots to prevent zero-weapon soft-lock
	if not (defaults["insured_slots"] is Array) or defaults["insured_slots"].size() < 2:
		defaults["insured_slots"] = ["m4_carbine", "pistol_9mm"]
	profile = defaults
	return profile


func save_profile(path: String = DEFAULT_PROFILE_PATH) -> bool:
	var dir_path := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(profile, "\t"))
	f.close()
	return true


func commit_exfil(run_summary: Dictionary, path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	var excess_essence: int = GameState.essence
	var kills: int = int(run_summary.get("kills", GameState.kills_this_run))
	var contracts: int = int(run_summary.get("contracts", GameState.contracts_completed))
	var xp_gained: int = int(excess_essence / 10) + kills * 15 + contracts * 350

	profile["xp"] = int(profile.get("xp", 0)) + xp_gained
	profile["rank"] = 1 + int(int(profile["xp"]) / 1500)

	# Bank extracted materials
	var bank: Dictionary = profile["material_bank"]
	for mat_id in GameState.MATERIAL_IDS:
		bank[mat_id] = int(bank.get(mat_id, 0)) + int(GameState.materials.get(mat_id, 0))

	# Unlock extracted schematics
	var unlocked: Array = profile["unlocked_schematics"]
	var newly_unlocked: Array[String] = []
	for schem_id in GameState.backpack_schematics:
		if not unlocked.has(schem_id):
			unlocked.append(schem_id)
			newly_unlocked.append(schem_id)

	# Move backpack items to permanent stash
	for item in GameState.backpack_items:
		profile["stash"].append(item)

	save_profile(path)
	return {
		"outcome": "exfil",
		"xp_gained": xp_gained,
		"rank": profile["rank"],
		"newly_unlocked_schematics": newly_unlocked,
		"banked_materials": GameState.materials.duplicate(),
	}


func commit_death(path: String = DEFAULT_PROFILE_PATH) -> Dictionary:
	# MWZ-style high stakes: lose unextracted backpack, schematics, and contraband; keep 2 insured slots.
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
	var dir_path := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(deltas))
	f.close()
	return true


func load_endless_deltas(path: String = DEFAULT_ENDLESS_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
