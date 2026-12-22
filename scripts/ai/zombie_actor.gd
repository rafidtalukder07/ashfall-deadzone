class_name ZombieActor
extends CharacterBody3D
## Pooled zombie actor supporting all 10 variants + Zone III Abomination Boss with
## variant-accurate hitboxes, LOS-checked ranged attacks, Shield Brute mitigation, and physics-rate movement.

const ZombieCatalog = preload("res://scripts/data/zombie_catalog.gd")

var variant_id: String = "shambler"
var zone_tier: int = 1
var hp: float = 100.0
var max_hp: float = 100.0
var armor: float = 0.0
var speed: float = 3.4
var damage: float = 22.0
var wall_dps: float = 18.0
var essence_reward: int = 100
var can_hit_elevated: bool = false
var is_ranged: bool = false
var attack_range: float = 2.2
var head_height: float = 1.35
var frontal_mitigation: float = 0.0
var is_active: bool = false

var _burn_timer: float = 0.0
var _slow_timer: float = 0.0
var _stun_timer: float = 0.0
var _attack_cd: float = 0.0
var _tick_accum: float = 0.0
var _cached_dir: Vector3 = Vector3.ZERO
var _cached_breach_id: String = ""

var _body_mesh: MeshInstance3D = null
var _eye_mesh: MeshInstance3D = null
var _col: CollisionShape3D = null


func _ready() -> void:
	add_to_group("zombies")
	_col = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	_col.shape = cap
	_col.position.y = 0.9
	add_child(_col)

	_body_mesh = MeshInstance3D.new()
	add_child(_body_mesh)
	_eye_mesh = MeshInstance3D.new()
	add_child(_eye_mesh)

	deactivate()


func activate(v_id: String, spawn_pos: Vector3, z_tier: int = 1) -> void:
	variant_id = v_id if ZombieCatalog.VARIANTS.has(v_id) else "shambler"
	zone_tier = clampi(z_tier, 1, 3)
	var cfg: Dictionary = ZombieCatalog.VARIANTS[variant_id]
	var z_mult: float = ZombieCatalog.get_zone_hp_multiplier(zone_tier)
	max_hp = float(cfg["hp"]) * z_mult
	hp = max_hp
	armor = float(cfg["armor"]) * z_mult
	speed = float(cfg["speed"]) * (1.0 + 0.08 * (zone_tier - 1))
	damage = float(cfg["damage"]) * (1.0 + 0.35 * (zone_tier - 1))
	wall_dps = float(cfg["wall_dps"])
	essence_reward = int(cfg["essence"]) * zone_tier
	can_hit_elevated = bool(cfg.get("can_hit_elevated", false))
	is_ranged = bool(cfg.get("ranged", false))
	attack_range = float(cfg.get("range", 2.2))
	frontal_mitigation = float(cfg.get("frontal_mitigation", 0.0))

	var sc: Vector3 = cfg["scale"]
	head_height = sc.y * 0.72
	if _col and _col.shape is CapsuleShape3D:
		var cap: CapsuleShape3D = _col.shape
		cap.radius = maxf(0.38, minf(sc.x, sc.z) * 0.45)
		cap.height = maxf(cap.radius * 2.0 + 0.05, sc.y)
		_col.position.y = cap.height * 0.5

	_burn_timer = 0.0
	_slow_timer = 0.0
	_stun_timer = 0.0
	_attack_cd = 0.0
	_tick_accum = 0.0
	_cached_dir = Vector3.ZERO
	_cached_breach_id = ""
	is_active = true
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if _col:
		_col.disabled = false
	global_position = Vector3(clampf(spawn_pos.x, -792.0, 792.0), spawn_pos.y, clampf(spawn_pos.z, -792.0, 792.0))

	_apply_visual(cfg)


func deactivate() -> void:
	is_active = false
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	if _col:
		_col.disabled = true
	velocity = Vector3.ZERO


func _apply_visual(cfg: Dictionary) -> void:
	if _body_mesh == null:
		return
	var sc: Vector3 = cfg["scale"]
	var box := BoxMesh.new()
	box.size = sc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cfg["color"]
	mat.roughness = 0.85
	box.material = mat
	_body_mesh.mesh = box
	_body_mesh.position.y = sc.y * 0.5

	var eye := BoxMesh.new()
	eye.size = Vector3(sc.x * 0.55, 0.14, 0.12)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = cfg["eye_color"]
	emat.emission_enabled = true
	emat.emission = cfg["eye_color"]
	emat.emission_energy_multiplier = 2.6
	eye.material = emat
	_eye_mesh.mesh = eye
	_eye_mesh.position = Vector3(0.0, sc.y * 0.85, -sc.z * 0.48)


func get_tick_interval(dist_to_player: float) -> float:
	if dist_to_player <= 40.0:
		return 0.016
	if dist_to_player <= 80.0:
		return 0.08
	return 0.18


func apply_hit(raw_damage: float, is_crit: bool, ammo_mod: String = "") -> Dictionary:
	if not is_active or raw_damage <= 0.0:
		return {"killed": false, "hit_armor": false, "exploded": false}

	var dmg: float = raw_damage
	var hit_armor: bool = false
	if frontal_mitigation > 0.0 and not is_crit and ammo_mod != "shatter":
		dmg *= (1.0 - frontal_mitigation)

	if ammo_mod == "napalm":
		_burn_timer = 4.0
	elif ammo_mod == "cryo":
		_slow_timer = 3.5
	elif ammo_mod == "dead_wire":
		_stun_timer = 1.6

	if armor > 0.0 and not is_crit:
		hit_armor = true
		var armor_dmg: float = dmg * (3.0 if ammo_mod == "shatter" else 1.0)
		var absorbed: float = minf(armor, armor_dmg)
		armor -= absorbed
		dmg = maxf(0.0, dmg - absorbed * 0.6)

	hp -= dmg
	if hp <= 0.0:
		var cfg: Dictionary = ZombieCatalog.VARIANTS[variant_id]
		var exploded: bool = bool(cfg.get("explodes_on_death", false))
		var death_pos: Vector3 = global_position
		if GameState:
			GameState.add_essence(essence_reward)
			GameState.kills_this_run += 1
		if EventBus:
			EventBus.player_killed_zombie.emit(variant_id, is_crit, zone_tier)
		deactivate()
		return {
			"killed": true,
			"hit_armor": hit_armor,
			"exploded": exploded,
			"death_pos": death_pos,
			"blast_radius": float(cfg.get("blast_radius", 0.0)),
			"blast_damage": float(cfg.get("blast_damage", 0.0)),
		}
	return {"killed": false, "hit_armor": hit_armor, "exploded": false}


func _has_line_of_sight(target_pos: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var space := get_world_3d().direct_space_state
	var from: Vector3 = global_position + Vector3(0.0, head_height, 0.0)
	var to: Vector3 = target_pos + Vector3(0.0, 1.3, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return true
	var col = hit["collider"]
	return col != null and col.is_in_group("player")


func step_ai(delta: float, player: Node3D, flow_field, build_manager) -> void:
	if not is_active or player == null:
		return
	if _burn_timer > 0.0:
		_burn_timer -= delta
		apply_hit(18.0 * delta, false, "")
		if not is_active:
			return
	if _slow_timer > 0.0:
		_slow_timer -= delta
	if _stun_timer > 0.0:
		_stun_timer -= delta
		return
	if _attack_cd > 0.0:
		_attack_cd -= delta

	if player.get("stealth_cloak_timer") != null and float(player.get("stealth_cloak_timer")) > 0.0:
		return

	var dist: float = global_position.distance_to(player.global_position)
	_tick_accum += delta
	if _tick_accum >= get_tick_interval(dist) or _cached_dir == Vector3.ZERO:
		_tick_accum = 0.0
		var sample: Dictionary = flow_field.sample_direction(global_position) if flow_field != null else {"dir": (player.global_position - global_position).normalized(), "breach_piece_id": ""}
		_cached_dir = sample["dir"]
		_cached_breach_id = str(sample.get("breach_piece_id", ""))

	# Ranged elites attack elevated players only with line of sight
	if is_ranged and dist <= attack_range and _has_line_of_sight(player.global_position):
		if _attack_cd <= 0.0 and player.has_method("take_damage"):
			player.take_damage(damage)
			_attack_cd = 2.0
		return

	# Melee attack player when close
	if dist <= 2.2 and absf(player.global_position.y - global_position.y) <= 2.3:
		if _attack_cd <= 0.0 and player.has_method("take_damage"):
			player.take_damage(damage)
			_attack_cd = 1.15
		return

	# Only bash blocking wall when directly adjacent (flow field only reports adjacent wall cells)
	if _cached_breach_id != "" and build_manager != null:
		if _attack_cd <= 0.0:
			build_manager.damage_piece(_cached_breach_id, wall_dps)
			_attack_cd = 1.0
		return

	# Move every physics frame at consistent speed using cached steering direction
	var move_speed: float = speed * (0.45 if _slow_timer > 0.0 else 1.0)
	velocity = Vector3(_cached_dir.x * move_speed, 0.0, _cached_dir.z * move_speed)
	move_and_slide()
	if _cached_dir.length_squared() > 0.01:
		look_at(global_position + Vector3(_cached_dir.x, 0.0, _cached_dir.z), Vector3.UP)
