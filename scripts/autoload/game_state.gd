extends Node
## Active match/run state: mode, Essence, 5 crafting materials, zone, backpack loot, and stats.

const MATERIAL_IDS: Array[String] = ["timber", "scrap", "masonry", "electronics", "aether"]
const STARTING_ESSENCE: int = 500

var mode: String = "extraction" # "extraction" | "endless"
var essence: int = STARTING_ESSENCE
var materials: Dictionary = {}
var current_zone: int = 1
var current_poi: String = "Outskirts Suburbs"
var backpack_schematics: Array[String] = []
var backpack_items: Array[Dictionary] = []
var kills_this_run: int = 0
var contracts_completed: int = 0
var match_time_left: float = 2700.0
var storm_active: bool = false
var storm_radius: float = 100.0
var is_in_match: bool = false


func _ready() -> void:
	reset_run("extraction")


func reset_run(run_mode: String = "extraction") -> void:
	mode = run_mode if run_mode in ["extraction", "endless"] else "extraction"
	essence = STARTING_ESSENCE
	materials = {}
	for mat_id in MATERIAL_IDS:
		materials[mat_id] = 0
	current_zone = 1
	current_poi = "Outskirts Suburbs"
	backpack_schematics = []
	backpack_items = []
	kills_this_run = 0
	contracts_completed = 0
	match_time_left = 2700.0
	storm_active = false
	storm_radius = 100.0
	is_in_match = true
	if EventBus:
		EventBus.essence_changed.emit(essence)
		EventBus.materials_changed.emit(materials.duplicate())
		EventBus.zone_changed.emit(current_zone, current_poi)


func add_essence(amount: int) -> void:
	if amount <= 0:
		return
	essence += amount
	if EventBus:
		EventBus.essence_changed.emit(essence)


func spend_essence(amount: int) -> bool:
	if amount < 0 or essence < amount:
		return false
	essence -= amount
	if EventBus:
		EventBus.essence_changed.emit(essence)
	return true


func add_material(mat_id: String, amount: int) -> void:
	if not materials.has(mat_id) or amount <= 0:
		return
	materials[mat_id] += amount
	if EventBus:
		EventBus.materials_changed.emit(materials.duplicate())


func has_materials(cost: Dictionary) -> bool:
	for mat_id in cost.keys():
		var needed: int = int(cost[mat_id])
		if needed < 0:
			return false
		if int(materials.get(mat_id, 0)) < needed:
			return false
	return true


func consume_materials(cost: Dictionary) -> bool:
	if not has_materials(cost):
		return false
	for mat_id in cost.keys():
		materials[mat_id] = int(materials[mat_id]) - int(cost[mat_id])
	if EventBus:
		EventBus.materials_changed.emit(materials.duplicate())
	return true


func set_zone(zone_tier: int, poi_name: String) -> void:
	if zone_tier == current_zone and poi_name == current_poi:
		return
	current_zone = clampi(zone_tier, 1, 3)
	current_poi = poi_name
	if EventBus:
		EventBus.zone_changed.emit(current_zone, current_poi)
