class_name ContractManager
extends Node
## Manages all 6 MWZ-inspired open-world contract types and Reward Rift loot drops.

const CONTRACTS: Dictionary = {
	"bounty": {"name": "Elimination Bounty", "desc": "Eliminate the High-Value Target elite", "base_essence": 2000},
	"holdout": {"name": "Outlast Holdout", "desc": "Fortify and survive until signal upload hits 100%", "base_essence": 2200},
	"spore_purge": {"name": "Spore Purge", "desc": "Destroy corrupted Aether spore nests", "base_essence": 2100},
	"safe_crack": {"name": "Safe Crack", "desc": "Defend the drill while cracking the vault", "base_essence": 2400},
	"stronghold": {"name": "Stronghold Raid", "desc": "Clear infested cysts and elites inside the compound", "base_essence": 2800},
	"escort": {"name": "Escort Extractor", "desc": "Protect the armored payload drone along the route", "base_essence": 3000},
}

const ZONE_SCHEMATIC_POOLS: Dictionary = {
	1: ["aether_tool_rare", "pap_crystal_1"],
	2: ["aether_tool_epic", "pap_crystal_2"],
	3: ["arc_rail_blueprint", "pap_crystal_2", "aether_tool_epic"],
}

var active_contract: Dictionary = {}


func start_contract(contract_type: String, zone_tier: int, origin: Vector3) -> bool:
	if not CONTRACTS.has(contract_type) or not active_contract.is_empty():
		return false
	var cfg: Dictionary = CONTRACTS[contract_type]
	var tier: int = clampi(zone_tier, 1, 3)
	active_contract = {
		"type": contract_type,
		"name": cfg["name"],
		"desc": cfg["desc"],
		"zone_tier": tier,
		"origin": origin,
		"progress": 0.0,
		"reward_essence": int(cfg["base_essence"]) * tier,
	}
	if EventBus:
		EventBus.contract_updated.emit(active_contract.duplicate())
	return true


func report_progress(delta_pct: float) -> void:
	if active_contract.is_empty() or delta_pct <= 0.0:
		return
	active_contract["progress"] = minf(100.0, float(active_contract["progress"]) + delta_pct)
	if float(active_contract["progress"]) >= 100.0:
		_complete_contract()
	elif EventBus:
		EventBus.contract_updated.emit(active_contract.duplicate())


func cancel_contract() -> void:
	active_contract.clear()
	if EventBus:
		EventBus.contract_updated.emit({})


func _complete_contract() -> void:
	var tier: int = int(active_contract["zone_tier"])
	var reward: int = int(active_contract["reward_essence"])
	if GameState:
		GameState.add_essence(reward)
		GameState.add_material("aether", 6 * tier)
		GameState.add_material("electronics", 10 * tier)
		GameState.contracts_completed += 1
		var pool: Array = ZONE_SCHEMATIC_POOLS.get(tier, ["pap_crystal_1"])
		var drop: String = pool[randi() % pool.size()]
		if not GameState.backpack_schematics.has(drop):
			GameState.backpack_schematics.append(drop)
	active_contract.clear()
	if EventBus:
		EventBus.contract_updated.emit({})
		EventBus.tip_requested.emit("contract_done", "Contract Complete!", "Reward Rift claimed! Exfil safely to unlock extracted schematics.")
