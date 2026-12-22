extends Node3D
## Root scene orchestrator wiring open-world streaming, FPS player, gunplay, fortifications,
## pooled zombie AI, contracts, abilities, match/exfil loop, HUD, menus, and contextual tips.

const WorldConfig = preload("res://scripts/world/world_config.gd")
const FlowFieldGridScript = preload("res://scripts/ai/flow_field_grid.gd")
const ChunkStreamerScript = preload("res://scripts/world/chunk_streamer.gd")
const InputTrackerScript = preload("res://scripts/player/input_device_tracker.gd")
const FPSControllerScript = preload("res://scripts/player/fps_controller.gd")
const WeaponControllerScript = preload("res://scripts/player/weapon_controller.gd")
const BuildGridManagerScript = preload("res://scripts/building/build_grid_manager.gd")
const ZombiePoolScript = preload("res://scripts/ai/zombie_pool.gd")
const ContractManagerScript = preload("res://scripts/systems/contract_manager.gd")
const AbilityManagerScript = preload("res://scripts/systems/ability_manager.gd")
const MatchManagerScript = preload("res://scripts/systems/match_manager.gd")
const TipsManagerScript = preload("res://scripts/ui/tips_manager.gd")
const HUDControllerScript = preload("res://scripts/ui/hud_controller.gd")
const MenuControllerScript = preload("res://scripts/ui/menu_controller.gd")
const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")

var flow_field
var chunk_streamer
var input_tracker
var player
var weapon_controller
var build_manager
var zombie_pool
var contract_manager
var ability_manager
var match_manager
var tips_manager
var hud
var menu

var _craft_open: bool = false
var _paused: bool = false
var _last_zone_seen: int = 1


func _ready() -> void:
	flow_field = FlowFieldGridScript.new()

	chunk_streamer = ChunkStreamerScript.new()
	chunk_streamer.name = "ChunkStreamer"
	add_child(chunk_streamer)

	input_tracker = InputTrackerScript.new()
	input_tracker.name = "InputDeviceTracker"
	add_child(input_tracker)

	player = FPSControllerScript.new()
	player.name = "FPSController"
	player.position = Vector3(-560.0, 1.5, 480.0) # Outskirts Suburbs Zone I spawn
	add_child(player)

	weapon_controller = WeaponControllerScript.new()
	weapon_controller.name = "WeaponController"
	player.get_camera().add_child(weapon_controller)

	build_manager = BuildGridManagerScript.new()
	build_manager.name = "BuildGridManager"
	build_manager.flow_field = flow_field
	add_child(build_manager)

	zombie_pool = ZombiePoolScript.new()
	zombie_pool.name = "ZombiePool"
	add_child(zombie_pool)
	zombie_pool.preallocate(48)

	contract_manager = ContractManagerScript.new()
	contract_manager.name = "ContractManager"
	add_child(contract_manager)

	ability_manager = AbilityManagerScript.new()
	ability_manager.name = "AbilityManager"
	ability_manager.player_ref = player
	ability_manager.weapon_ref = weapon_controller
	ability_manager.zombie_pool_ref = zombie_pool
	add_child(ability_manager)

	match_manager = MatchManagerScript.new()
	match_manager.name = "MatchManager"
	match_manager.build_manager_ref = build_manager
	add_child(match_manager)

	tips_manager = TipsManagerScript.new()
	tips_manager.name = "TipsManager"
	tips_manager.input_tracker = input_tracker
	add_child(tips_manager)

	hud = HUDControllerScript.new()
	hud.name = "HUDController"
	hud.visible = false
	add_child(hud)

	menu = MenuControllerScript.new()
	menu.name = "MenuController"
	add_child(menu)

	menu.deploy_requested.connect(_on_deploy_requested)
	menu.resume_requested.connect(_on_resume_requested)
	menu.quit_to_menu_requested.connect(_on_quit_to_menu)
	menu.check_packs_requested.connect(_on_check_packs)
	hud.craft_recipe_selected.connect(_on_craft_recipe)
	hud.touch_action_pressed.connect(_on_touch_action)

	if EventBus:
		EventBus.player_killed_zombie.connect(_on_zombie_killed)
		EventBus.zone_changed.connect(_on_zone_changed)

	GameState.is_in_match = false
	menu.open_main_menu()


func _on_deploy_requested(mode: String) -> void:
	menu.close_menus()
	hud.visible = true
	_paused = false
	_craft_open = false
	player.is_dead = false
	player.hp = player.max_hp
	player.armor = 100.0
	player.position = Vector3(-560.0, 1.5, 480.0)
	var insured: Array = SaveManager.profile.get("insured_slots", ["m4_carbine", "pistol_9mm"])
	weapon_controller.equip_loadout(str(insured[0]), str(insured[1]))
	ability_manager.reset_for_run()
	match_manager.start_match(mode)
	chunk_streamer.update_focus(player.position)
	tips_manager.trigger_contextual_tip("first_deploy")


func _on_resume_requested() -> void:
	_paused = false
	hud.visible = true


func _on_quit_to_menu() -> void:
	GameState.is_in_match = false
	hud.visible = false
	menu.open_main_menu()


func _on_check_packs() -> void:
	if PackManager:
		PackManager.fetch_manifest_async()
		var installed := PackManager.list_installed_packs()
		tips_manager.trigger_contextual_tip("first_deploy", false)
		hud.show_tip_card("Offline Content Packs", "Installed packs: %d. Checking GitHub Releases for updates..." % installed.size())


func _on_craft_recipe(recipe_id: String) -> void:
	if not CraftCatalog.FIELD_RECIPES.has(recipe_id):
		return
	var rec: Dictionary = CraftCatalog.FIELD_RECIPES[recipe_id]
	if not GameState.consume_materials(rec["cost"]):
		return
	match rec["grants"]:
		"ammo_refill":
			weapon_controller.refill_ammo()
		"armor_plates":
			player.armor_plates_reserve += 3


func _on_touch_action(action_name: String) -> void:
	match action_name:
		"fire": weapon_controller.fire_shot(player.get_camera())
		"reload": weapon_controller.reload()
		"build_mode": build_manager.toggle_build_mode()
		"craft_wheel":
			_craft_open = not _craft_open
			hud.toggle_craft_radial(_craft_open)
		"melee": weapon_controller.melee_harvest_swing(player.get_camera())


func _on_zombie_killed(_variant_id: String, _is_crit: bool, _zone_tier: int) -> void:
	ability_manager.add_charge(1)
	if player.frenzied_guard_timer > 0.0:
		player.armor = minf(player.max_armor, player.armor + 15.0)
	if not contract_manager.active_contract.is_empty():
		contract_manager.report_progress(10.0)


func _on_zone_changed(zone_tier: int, _poi_name: String) -> void:
	if zone_tier == 2 and _last_zone_seen < 2:
		tips_manager.trigger_contextual_tip("first_zone2")
	elif zone_tier == 3 and _last_zone_seen < 3:
		tips_manager.trigger_contextual_tip("first_zone3")
	_last_zone_seen = zone_tier


func _process(delta: float) -> void:
	if not GameState.is_in_match or _paused:
		return

	chunk_streamer.update_focus(player.position)
	match_manager.tick_match(delta)
	zombie_pool.tick_director(delta, player, flow_field, build_manager, GameState.current_zone)

	if player.is_dead:
		match_manager.handle_player_death()
		hud.visible = false
		menu.open_main_menu()
		return

	if Input.is_action_just_pressed("pause"):
		_paused = true
		hud.visible = false
		menu.open_pause_menu()
		return
	if Input.is_action_just_pressed("tactical_map"):
		_paused = true
		hud.visible = false
		menu.open_tactical_map()
		return
	if Input.is_action_just_pressed("build_mode"):
		build_manager.toggle_build_mode()
		tips_manager.trigger_contextual_tip("first_build")
	if Input.is_action_just_pressed("craft_wheel"):
		_craft_open = not _craft_open
		hud.toggle_craft_radial(_craft_open)
	if Input.is_action_just_pressed("flashlight"):
		player.toggle_flashlight()
	if Input.is_action_just_pressed("swap_weapon"):
		weapon_controller.swap_weapon()
	if Input.is_action_just_pressed("reload"):
		weapon_controller.reload()
	if Input.is_action_just_pressed("melee"):
		if weapon_controller.melee_harvest_swing(player.get_camera()):
			tips_manager.trigger_contextual_tip("first_harvest")
	if Input.is_action_pressed("tactical") and Input.is_action_just_pressed("lethal"):
		ability_manager.activate_ability()

	player.is_ads = Input.is_action_pressed("ads")
	if build_manager.build_mode_active:
		if Input.is_action_just_pressed("fire"):
			var place_pos: Vector3 = player.global_position - player.global_transform.basis.z * 3.5
			build_manager.place_piece(build_manager.selected_piece, place_pos, 0, build_manager.selected_tier)
		elif Input.is_action_just_pressed("lethal"):
			build_manager.cycle_piece()
	elif Input.is_action_pressed("fire"):
		weapon_controller.fire_shot(player.get_camera())
