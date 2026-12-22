class_name WeaponController
extends Node3D
## Manages 2-slot FPS weapon loadout, procedural 3D viewmodel, ADS FOV & alignment, camera-local spread,
## PaP I-III, rarities, ammo mods (including Dead Wire/Arc-Rail chain & Shatter AoE), and harvest melee.

const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")

var slots: Array[Dictionary] = []
var active_slot: int = 0
var reload_speed_mult: float = 1.0
var crit_bonus_mult: float = 1.0
var fps_controller_ref = null
var zombie_pool_ref = null

var _fire_cooldown: float = 0.0
var _recoil_offset: Vector3 = Vector3.ZERO
var _viewmodel_root: Node3D = null
var _gun_mesh: MeshInstance3D = null
var _muzzle_light: OmniLight3D = null
var _muzzle_timer: float = 0.0


func _ready() -> void:
	_viewmodel_root = Node3D.new()
	_viewmodel_root.position = Vector3(0.24, -0.22, -0.45)
	add_child(_viewmodel_root)

	_gun_mesh = MeshInstance3D.new()
	_viewmodel_root.add_child(_gun_mesh)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(1.0, 0.78, 0.38)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 7.0
	_muzzle_light.position = Vector3(0.0, 0.04, -0.42)
	_viewmodel_root.add_child(_muzzle_light)

	if slots.is_empty():
		equip_loadout("m4_carbine", "pistol_9mm")


func reset_multipliers() -> void:
	reload_speed_mult = 1.0
	crit_bonus_mult = 1.0


func _make_weapon_instance(weapon_id: String, rarity: int = 0, pap_tier: int = 0) -> Dictionary:
	var id := weapon_id if WeaponCatalog.WEAPONS.has(weapon_id) else "m4_carbine"
	var cfg: Dictionary = WeaponCatalog.WEAPONS[id]
	var mag_size: int = WeaponCatalog.get_pap_mag_size(id, pap_tier)
	return {
		"weapon_id": id,
		"name": cfg["name"],
		"rarity": clampi(rarity, 0, 4),
		"pap_tier": clampi(pap_tier, 0, 3),
		"ammo_mod": "",
		"mag": mag_size,
		"mag_size": mag_size,
		"reserve": int(cfg["reserve_max"]) * (1 + pap_tier),
		"reserve_max": int(cfg["reserve_max"]) * (1 + pap_tier),
	}


func equip_loadout(primary_id: String, secondary_id: String) -> void:
	slots = [
		_make_weapon_instance(primary_id, 0, 0),
		_make_weapon_instance(secondary_id, 0, 0),
	]
	active_slot = 0
	_rebuild_viewmodel()
	_emit_weapon_state()


func get_current_weapon() -> Dictionary:
	if slots.is_empty():
		return {}
	return slots[active_slot]


func is_current_weapon_auto() -> bool:
	var w := get_current_weapon()
	if w.is_empty():
		return true
	return bool(WeaponCatalog.WEAPONS[w["weapon_id"]].get("auto", true))


func swap_weapon() -> void:
	if slots.size() < 2:
		return
	active_slot = 1 - active_slot
	_rebuild_viewmodel()
	_emit_weapon_state()


func fire_shot(camera: Camera3D = null) -> Dictionary:
	var w: Dictionary = get_current_weapon()
	if w.is_empty() or _fire_cooldown > 0.0:
		return {"fired": false}
	if int(w["mag"]) <= 0:
		return {"fired": false, "empty": true}

	var cfg: Dictionary = WeaponCatalog.WEAPONS[w["weapon_id"]]
	w["mag"] = int(w["mag"]) - 1
	_fire_cooldown = 60.0 / maxf(float(cfg["rpm"]), 1.0)
	_recoil_offset += Vector3(0.0, 0.015, 0.06)
	_muzzle_timer = 0.04
	if _muzzle_light:
		_muzzle_light.light_energy = 3.5

	var dmg: float = WeaponCatalog.compute_damage(w["weapon_id"], int(w["rarity"]), int(w["pap_tier"]), false)
	var hits: Array[Dictionary] = []

	if camera != null and is_inside_tree():
		var space := get_world_3d().direct_space_state
		var pellets: int = int(cfg["pellets"])
		var max_range: float = float(cfg["range"])
		var is_ads_now: bool = fps_controller_ref != null and bool(fps_controller_ref.is_ads)
		var spread: float = float(cfg["spread"]) * (0.35 if is_ads_now else 1.0)
		var basis: Basis = camera.global_transform.basis
		for _i in range(pellets):
			var origin: Vector3 = camera.global_position
			var dir: Vector3 = (-basis.z + basis.x * randf_range(-spread, spread) + basis.y * randf_range(-spread, spread)).normalized()
			var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range)
			var res: Dictionary = space.intersect_ray(query)
			if not res.is_empty():
				var collider = res["collider"]
				var hit_pos: Vector3 = res["position"]
				if collider and collider.has_method("apply_hit"):
					var head_y: float = float(collider.get("head_height")) if collider.get("head_height") != null else 1.35
					var is_crit: bool = (hit_pos.y - collider.global_position.y) >= head_y
					var shot_dmg: float = dmg * (float(cfg["crit_mult"]) * crit_bonus_mult if is_crit else 1.0)
					var hit_res: Dictionary = collider.apply_hit(shot_dmg, is_crit, str(w["ammo_mod"]))
					hits.append(hit_res)
					if hit_res.get("exploded", false) and zombie_pool_ref != null:
						zombie_pool_ref.apply_explosion(hit_res.get("death_pos", hit_pos), float(hit_res.get("blast_radius", 5.5)), float(hit_res.get("blast_damage", 65.0)), fps_controller_ref)
					if (str(w["ammo_mod"]) == "dead_wire" or bool(cfg.get("wonder", false))) and zombie_pool_ref != null:
						var chain_left: int = int(cfg.get("chain_targets", 2))
						for z in zombie_pool_ref.get_active_zombies():
							if z != collider and z.global_position.distance_to(hit_pos) <= 7.0 and chain_left > 0:
								z.apply_hit(shot_dmg * 0.5, false, "dead_wire")
								chain_left -= 1
					if EventBus:
						EventBus.hitmarker_triggered.emit("crit" if is_crit else ("armor" if hit_res.get("hit_armor", false) else "body"))
				elif collider and collider.has_method("apply_damage"):
					collider.apply_damage(dmg * 0.65, hit_pos)

	if EventBus:
		EventBus.weapon_fired.emit(str(w["weapon_id"]), int(w["mag"]), int(w["reserve"]))
	_emit_weapon_state()
	return {"fired": true, "damage": dmg, "ammo_mod": w["ammo_mod"], "hits": hits}


func reload() -> bool:
	var w: Dictionary = get_current_weapon()
	if w.is_empty():
		return false
	var needed: int = int(w["mag_size"]) - int(w["mag"])
	if needed <= 0 or int(w["reserve"]) <= 0:
		return false
	var loaded: int = mini(needed, int(w["reserve"]))
	w["mag"] = int(w["mag"]) + loaded
	w["reserve"] = int(w["reserve"]) - loaded
	var cfg: Dictionary = WeaponCatalog.WEAPONS[w["weapon_id"]]
	_fire_cooldown = maxf(0.25, float(cfg["reload_time"]) / maxf(reload_speed_mult, 0.5)) * 0.35
	_emit_weapon_state()
	return true


func refill_ammo() -> void:
	for w in slots:
		w["reserve"] = int(w["reserve_max"])
	_emit_weapon_state()


func upgrade_pap(target_tier: int) -> bool:
	var w: Dictionary = get_current_weapon()
	if w.is_empty() or target_tier <= int(w["pap_tier"]) or target_tier > 3:
		return false
	w["pap_tier"] = target_tier
	w["mag_size"] = WeaponCatalog.get_pap_mag_size(str(w["weapon_id"]), target_tier)
	w["mag"] = int(w["mag_size"])
	var base_res: int = int(WeaponCatalog.WEAPONS[w["weapon_id"]]["reserve_max"])
	w["reserve_max"] = base_res * (1 + target_tier)
	w["reserve"] = int(w["reserve_max"])
	_rebuild_viewmodel()
	_emit_weapon_state()
	return true


func upgrade_rarity(target_rarity: int) -> bool:
	var w: Dictionary = get_current_weapon()
	if w.is_empty() or target_rarity <= int(w["rarity"]) or target_rarity > 4:
		return false
	w["rarity"] = target_rarity
	_emit_weapon_state()
	return true


func set_ammo_mod(mod_id: String) -> void:
	var w: Dictionary = get_current_weapon()
	if w.is_empty():
		return
	if mod_id == "" or WeaponCatalog.AMMO_MODS.has(mod_id):
		w["ammo_mod"] = mod_id
		_emit_weapon_state()


func melee_harvest_swing(camera: Camera3D = null) -> bool:
	if camera == null or not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var dir: Vector3 = -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 3.5)
	var res: Dictionary = space.intersect_ray(query)
	if not res.is_empty() and res["collider"]:
		var col = res["collider"]
		if col.has_method("apply_damage"):
			col.apply_damage(45.0, res["position"])
			return true
		if col.has_method("apply_hit"):
			col.apply_hit(65.0, false, "")
			return true
	return false


func _rebuild_viewmodel() -> void:
	if _gun_mesh == null or slots.is_empty():
		return
	var w: Dictionary = get_current_weapon()
	var cfg: Dictionary = WeaponCatalog.WEAPONS[w["weapon_id"]]
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.11, 0.56 if cfg["class"] != "Pistol" else 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cfg["color"]
	mat.metallic = 0.72
	mat.roughness = 0.35
	if int(w["pap_tier"]) > 0:
		mat.emission_enabled = true
		mat.emission = Color(0.55, 0.20, 0.95)
		mat.emission_energy_multiplier = 0.45 * float(w["pap_tier"])
	mesh.material = mat
	_gun_mesh.mesh = mesh


func _emit_weapon_state() -> void:
	if EventBus and not slots.is_empty():
		EventBus.weapon_updated.emit(get_current_weapon().duplicate())


func _process(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		if _muzzle_timer <= 0.0 and _muzzle_light:
			_muzzle_light.light_energy = 0.0
	_recoil_offset = _recoil_offset.lerp(Vector3.ZERO, clampf(14.0 * delta, 0.0, 1.0))

	var ads_now: bool = fps_controller_ref != null and bool(fps_controller_ref.is_ads)
	if _viewmodel_root:
		var base_pos := Vector3(0.0, -0.15, -0.34) if ads_now else Vector3(0.24, -0.22, -0.45)
		_viewmodel_root.position = _viewmodel_root.position.lerp(base_pos + _recoil_offset, clampf(18.0 * delta, 0.0, 1.0))

	if fps_controller_ref != null and not slots.is_empty():
		var cam: Camera3D = fps_controller_ref.get_camera()
		if cam:
			var w: Dictionary = get_current_weapon()
			var target_fov: float = float(WeaponCatalog.WEAPONS[w["weapon_id"]]["ads_fov"]) if ads_now else 78.0
			cam.fov = lerpf(cam.fov, target_fov, clampf(16.0 * delta, 0.0, 1.0))
