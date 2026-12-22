class_name AbilityManager
extends Node
## Manages the 6 Perk Sodas and 4 kill-charged Field Abilities.

const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")

var active_perks: Array[String] = []
var equipped_ability: String = "frenzied_guard"
var charge_kills: int = 0

var player_ref = null
var weapon_ref = null
var zombie_pool_ref = null


func reset_for_run() -> void:
	active_perks.clear()
	charge_kills = 0
	if EventBus:
		EventBus.perks_changed.emit(active_perks.duplicate())
		EventBus.ability_charge_changed.emit(0.0, equipped_ability)


func buy_perk(perk_id: String) -> bool:
	if not CraftCatalog.PERKS.has(perk_id) or active_perks.has(perk_id):
		return false
	var cost: int = int(CraftCatalog.PERKS[perk_id]["cost"])
	if not GameState.spend_essence(cost):
		return false
	active_perks.append(perk_id)
	_apply_perk_effect(perk_id)
	if EventBus:
		EventBus.perks_changed.emit(active_perks.duplicate())
	return true


func has_perk(perk_id: String) -> bool:
	return active_perks.has(perk_id)


func _apply_perk_effect(perk_id: String) -> void:
	if player_ref != null:
		match perk_id:
			"juggernog":
				player_ref.max_hp += 100.0
				player_ref.hp = player_ref.max_hp
			"stamin_up":
				player_ref.speed_mult = 1.22
			"quick_revive":
				player_ref.has_self_revive = true
			"phd_flopper":
				player_ref.explosive_immune = true
	if weapon_ref != null:
		match perk_id:
			"speed_cola":
				weapon_ref.reload_speed_mult = 1.45
			"deadshot":
				weapon_ref.crit_bonus_mult = 1.35


func equip_ability(ability_id: String) -> void:
	if CraftCatalog.ABILITIES.has(ability_id):
		equipped_ability = ability_id
		charge_kills = 0
		if EventBus:
			EventBus.ability_charge_changed.emit(0.0, equipped_ability)


func add_charge(kills: int = 1) -> void:
	if kills <= 0 or not CraftCatalog.ABILITIES.has(equipped_ability):
		return
	var req: int = int(CraftCatalog.ABILITIES[equipped_ability]["kills_to_charge"])
	charge_kills = mini(req, charge_kills + kills)
	if EventBus:
		EventBus.ability_charge_changed.emit(float(charge_kills) / float(max(req, 1)), equipped_ability)


func activate_ability() -> bool:
	if not CraftCatalog.ABILITIES.has(equipped_ability):
		return false
	var req: int = int(CraftCatalog.ABILITIES[equipped_ability]["kills_to_charge"])
	if charge_kills < req:
		return false
	charge_kills = 0
	if player_ref != null:
		match equipped_ability:
			"frenzied_guard":
				player_ref.armor = player_ref.max_armor
				player_ref.frenzied_guard_timer = 10.0
			"aether_shroud":
				player_ref.stealth_cloak_timer = 7.0
			"healing_aura":
				player_ref.hp = player_ref.max_hp
			"energy_mine":
				if zombie_pool_ref != null:
					for z in zombie_pool_ref.get_active_zombies():
						if z.global_position.distance_to(player_ref.global_position) <= 12.0:
							z.apply_hit(450.0, false, "dead_wire")
	if EventBus:
		EventBus.ability_charge_changed.emit(0.0, equipped_ability)
	return true
