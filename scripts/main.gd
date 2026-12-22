extends Node3D
## Root scene orchestrator wiring open-world streaming, FPS player, gunplay, fortifications,
## pooled zombie AI (in _physics_process), all station interactions, tap/hold DualSense disambiguation,
## pause/crafting locks, PackManager UI, and contextual tips.

const WorldConfig = preload("res://scripts/world/world_config.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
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

const HOLD_THRESHOLD: float = 0.28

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
var _square_hold: float = 0.0
var _square_triggered_hold: bool = false
var _triangle_hold: float = 0.0
var _triangle_triggered_hold: bool = false
var _nearby_station: Node3D = null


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
	player.position = Vector3(-560.0, 1.5, 480.0)
	add_child(player)

	zombie_pool = ZombiePoolScript.new()
	zombie_pool.name = "ZombiePool"
	add_child(zombie_pool)
	zombie_pool.preallocate(48)

	weapon_controller = WeaponControllerScript.new()
	weapon_controller.name = "WeaponController"
	weapon_controller.fps_controller_ref = player
	weapon_controller.zombie_pool_ref = zombie_pool
	player.get_camera().add_child(weapon_controller)

	build_manager = BuildGridManagerScript.new()
	build_manager.name = "BuildGridManager"
	build_manager.flow_field = flow_field
	add_child(build_manager)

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
	match_manager.chunk_streamer_ref = chunk_streamer
	match_manager.player_ref = player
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
	menu.download_pack_requested.connect(_on_download_pack)
	hud.craft_recipe_selected.connect(_on_craft_recipe)
	hud.touch_action_pressed.connect(_on_touch_action)
	hud.touch_move_changed.connect(func(v: Vector2): player.set_touch_move(v))

	if PackManager:
		PackManager.manifest_loaded.connect(func(packs: Array): menu.open_content_packs(packs, "Manifest synced from GitHub Releases."))
		PackManager.pack_downloaded.connect(func(pid: String, ok: bool): menu.open_content_packs(PackManager.available_packs, "Pack %s: %s" % [pid, "Installed & Mounted!" if ok else "Download failed"]))

	if EventBus:
		EventBus.player_killed_zombie.connect(_on_zombie_killed)
		EventBus.zone_changed.connect(_on_zone_changed)

	GameState.is_in_match = false
	player.controls_locked = true
	menu.open_main_menu()


func _on_deploy_requested(mode: String) -> void:
	menu.close_menus()
	hud.visible = true
	_paused = false
	_craft_open = false
	_last_zone_seen = 1

	# Full clean reset preventing perk/stat/entity leaks across redeploys
	player.reset_for_deploy(Vector3(-560.0, 1.5, 480.0))
	weapon_controller.reset_multipliers()
	zombie_pool.deactivate_all()
	contract_manager.cancel_contract()
	ability_manager.reset_for_run()

	var insured: Array = SaveManager.profile.get("insured_slots", ["m4_carbine", "pistol_9mm"])
	var p_id: String = str(insured[0]) if insured.size() > 0 else "m4_carbine"
	var s_id: String = str(insured[1]) if insured.size() > 1 else "pistol_9mm"
	weapon_controller.equip_loadout(p_id, s_id)

	match_manager.start_match(mode)
	chunk_streamer.update_focus(player.position)
	tips_manager.trigger_contextual_tip("first_deploy")


func _on_resume_requested() -> void:
	_paused = false
	player.controls_locked = _craft_open
	hud.visible = true


func _on_quit_to_menu() -> void:
	match_manager.save_endless_state()
	GameState.is_in_match = false
	_paused = false
	_craft_open = false
	player.controls_locked = true
	hud.toggle_craft_radial(false)
	hud.visible = false
	menu.open_main_menu()


func _on_check_packs() -> void:
	if PackManager:
		PackManager.fetch_manifest_async()


func _on_download_pack(pack_meta: Dictionary) -> void:
	if PackManager:
		PackManager.download_pack_async(pack_meta)


func _on_craft_recipe(recipe_id: String) -> void:
	if not CraftCatalog.FIELD_RECIPES.has(recipe_id):
		return
	var rec: Dictionary = CraftCatalog.FIELD_RECIPES[recipe_id]
	var grant: String = str(rec.get("grants", ""))
	if not (grant in ["ammo_refill", "armor_plates", "lethals", "tacticals"]):
		return
	if not GameState.consume_materials(rec["cost"]):
		return
	match grant:
		"ammo_refill": weapon_controller.refill_ammo()
		"armor_plates": player.armor_plates_reserve += 3
		"lethals": player.lethals_count += 2
		"tacticals": player.tacticals_count += 2


func interact_with_station(station_type: String, meta: Dictionary) -> bool:
	match station_type:
		"pap":
			var z_tier: int = clampi(int(meta.get("zone_tier", 1)), 1, 3)
			var cur_pap: int = int(weapon_controller.get_current_weapon().get("pap_tier", 0))
			if cur_pap >= z_tier:
				return false
			var cost: int = WeaponCatalog.PAP_COSTS[z_tier - 1]
			if not GameState.spend_essence(cost):
				return false
			return weapon_controller.upgrade_pap(z_tier)
		"perk":
			return ability_manager.buy_perk(str(meta.get("perk_id", "")))
		"contract":
			return contract_manager.start_contract(str(meta.get("contract_type", "bounty")), int(meta.get("zone_tier", 1)), player.global_position)
		"buy_station":
			if GameState.spend_essence(1000):
				weapon_controller.refill_ammo()
				player.armor_plates_reserve += 3
				return true
			return false
		"exfil":
			if match_manager.exfil_state == "boarding":
				match_manager.complete_exfil()
				hud.visible = false
				player.controls_locked = true
				menu.open_main_menu()
				return true
			return match_manager.call_exfil(meta.get("world_pos", player.global_position))
	return false


func _on_touch_action(action_name: String) -> void:
	match action_name:
		"fire": weapon_controller.fire_shot(player.get_camera())
		"ads": player.is_ads = not player.is_ads
		"reload": weapon_controller.reload()
		"interact": _trigger_nearby_interaction()
		"plate_up": player.insert_armor_plate()
		"swap_weapon": weapon_controller.swap_weapon()
		"build_mode": build_manager.toggle_build_mode()
		"craft_wheel":
			_craft_open = not _craft_open
			player.controls_locked = _craft_open
			hud.toggle_craft_radial(_craft_open)
		"melee": weapon_controller.melee_harvest_swing(player.get_camera())
		"pause":
			_paused = true
			player.controls_locked = true
			hud.visible = false
			menu.open_pause_menu()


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


func _update_nearby_station() -> void:
	_nearby_station = null
	var best_d: float = 4.2
	for node in get_tree().get_nodes_in_group("interactables"):
		if is_instance_valid(node) and node is Node3D:
			var d: float = player.global_position.distance_to(node.global_position)
			if d < best_d:
				best_d = d
				_nearby_station = node
	if _nearby_station != null:
		var lbl: String = str(_nearby_station.get_meta("label", "Interact"))
		hud.set_interaction_prompt(tips_manager.get_interaction_hint("Hold — " + lbl, "interact"))
	else:
		hud.set_interaction_prompt("")


func _trigger_nearby_interaction() -> void:
	if _nearby_station != null:
		interact_with_station(str(_nearby_station.get_meta("station_type", "")), _nearby_station.get_meta("station_meta", {}))
	elif build_manager.build_mode_active:
		var pid: String = build_manager.find_piece_near(player.global_position - player.global_transform.basis.z * 3.0)
		if pid != "":
			build_manager.upgrade_piece(pid)


func _physics_process(delta: float) -> void:
	if not GameState.is_in_match or _paused or _craft_open:
		return
	zombie_pool.tick_director(delta, player, flow_field, build_manager, GameState.current_zone)


func _process(delta: float) -> void:
	if not GameState.is_in_match or _paused:
		return

	if Input.is_action_just_pressed("pause"):
		_paused = true
		_craft_open = false
		hud.toggle_craft_radial(false)
		player.controls_locked = true
		hud.visible = false
		menu.open_pause_menu()
		return
	if Input.is_action_just_pressed("tactical_map"):
		_paused = true
		player.controls_locked = true
		hud.visible = false
		menu.open_tactical_map()
		return
	if Input.is_action_just_pressed("craft_wheel"):
		_craft_open = not _craft_open
		player.controls_locked = _craft_open
		hud.toggle_craft_radial(_craft_open)
		return

	if _craft_open:
		return

	chunk_streamer.update_focus(player.position)
	match_manager.tick_match(delta)
	_update_nearby_station()

	if player.is_dead:
		match_manager.handle_player_death()
		player.controls_locked = true
		hud.visible = false
		menu.open_main_menu()
		return

	if Input.is_action_just_pressed("build_mode"):
		build_manager.toggle_build_mode()
		tips_manager.trigger_contextual_tip("first_build")
	if Input.is_action_just_pressed("flashlight"):
		player.toggle_flashlight()
	if Input.is_action_just_pressed("melee"):
		if weapon_controller.melee_harvest_swing(player.get_camera()):
			tips_manager.trigger_contextual_tip("first_harvest")
	if Input.is_action_pressed("tactical") and Input.is_action_just_pressed("lethal"):
		ability_manager.activate_ability()

	# DualSense Tap vs Hold disambiguation: Square = Tap Reload / Hold Interact
	if Input.is_action_pressed("interact"):
		_square_hold += delta
		if _square_hold >= HOLD_THRESHOLD and not _square_triggered_hold:
			_square_triggered_hold = true
			_trigger_nearby_interaction()
	elif Input.is_action_just_released("interact"):
		if not _square_triggered_hold:
			weapon_controller.reload()
		_square_hold = 0.0
		_square_triggered_hold = false

	# DualSense Tap vs Hold disambiguation: Triangle = Tap Swap / Hold Armor Plate
	if Input.is_action_pressed("swap_weapon"):
		_triangle_hold += delta
		if _triangle_hold >= HOLD_THRESHOLD and not _triangle_triggered_hold:
			_triangle_triggered_hold = true
			player.insert_armor_plate()
	elif Input.is_action_just_released("swap_weapon"):
		if not _triangle_triggered_hold:
			weapon_controller.swap_weapon()
		_triangle_hold = 0.0
		_triangle_triggered_hold = false

	if input_tracker.is_controller_active:
		player.is_ads = Input.is_action_pressed("ads")

	if build_manager.build_mode_active:
		if Input.is_action_just_pressed("fire"):
			var place_pos: Vector3 = player.global_position - player.global_transform.basis.z * 3.5
			build_manager.place_piece(build_manager.selected_piece, place_pos, 0, build_manager.selected_tier)
		elif Input.is_action_just_pressed("lethal"):
			build_manager.cycle_piece()
		elif Input.is_action_just_pressed("tactical"):
			var pid: String = build_manager.find_piece_near(player.global_position - player.global_transform.basis.z * 3.5)
			if pid != "":
				build_manager.place_trap(build_manager.selected_trap, pid)
	else:
		var fire_triggered: bool = Input.is_action_pressed("fire") if weapon_controller.is_current_weapon_auto() else Input.is_action_just_pressed("fire")
		if fire_triggered:
			weapon_controller.fire_shot(player.get_camera())
