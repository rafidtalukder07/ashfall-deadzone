class_name ZombiePool
extends Node3D
## Pre-allocated 48-actor zombie pool & zone-scaled horde director (including Zone III Abomination Boss).

const ZombieActorScript = preload("res://scripts/ai/zombie_actor.gd")
const ZombieCatalog = preload("res://scripts/data/zombie_catalog.gd")

var _pool: Array = []
var _spawn_timer: float = 0.0
var _flow_rebuild_timer: float = 0.0
var _boss_spawned: bool = false
var target_horde_size: int = 18


func preallocate(count: int = 48) -> void:
	for _i in range(count):
		var z = ZombieActorScript.new()
		add_child(z)
		_pool.append(z)


func deactivate_all() -> void:
	for z in _pool:
		z.deactivate()
	_boss_spawned = false


func spawn_zombie(variant_id: String, pos: Vector3, zone_tier: int = 1):
	var clamped_pos := Vector3(clampf(pos.x, -790.0, 790.0), 0.0, clampf(pos.z, -790.0, 790.0))
	for z in _pool:
		if not z.is_active:
			z.activate(variant_id, clamped_pos, zone_tier)
			return z
	return null


func get_active_zombies() -> Array:
	var out: Array = []
	for z in _pool:
		if z.is_active:
			out.append(z)
	return out


func get_active_count() -> int:
	var c: int = 0
	for z in _pool:
		if z.is_active:
			c += 1
	return c


func despawn_far(player_pos: Vector3, max_dist: float = 120.0) -> int:
	var count: int = 0
	for z in _pool:
		if z.is_active and z.global_position.distance_to(player_pos) > max_dist:
			if z.variant_id == "abomination_boss":
				_boss_spawned = false
			z.deactivate()
			count += 1
	return count


func apply_explosion(center: Vector3, radius: float, damage: float, player: Node3D = null) -> void:
	for z in _pool:
		if z.is_active and z.global_position.distance_to(center) <= radius:
			z.apply_hit(damage, false, "")
	if player != null and player.global_position.distance_to(center) <= radius and player.has_method("take_damage"):
		player.take_damage(damage * 0.5, true)


func pick_variant_for_zone(zone_tier: int) -> String:
	var table: Array[Dictionary] = ZombieCatalog.get_zone_spawn_table(zone_tier)
	var total: int = 0
	for row in table:
		total += int(row["weight"])
	var roll: int = randi_range(1, max(total, 1))
	var acc: int = 0
	for row in table:
		acc += int(row["weight"])
		if roll <= acc:
			return str(row["id"])
	return "shambler"


func tick_director(delta: float, player: Node3D, flow_field, build_manager, zone_tier: int) -> void:
	if player == null:
		return
	_flow_rebuild_timer -= delta
	if _flow_rebuild_timer <= 0.0 and flow_field != null:
		flow_field.rebuild_around(player.global_position, 22)
		_flow_rebuild_timer = 0.35

	despawn_far(player.global_position, 120.0)

	# Spawn Zone III Abomination Boss when entering Zone III
	if zone_tier == 3 and not _boss_spawned:
		var bpos := player.global_position + Vector3(32.0, 0.0, 0.0)
		if spawn_zombie("abomination_boss", bpos, 3) != null:
			_boss_spawned = true

	var desired: int = target_horde_size + (zone_tier - 1) * 10
	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and get_active_count() < mini(desired, _pool.size()):
		var angle: float = randf_range(0.0, TAU)
		var dist: float = randf_range(26.0, 52.0)
		var pos := player.global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		spawn_zombie(pick_variant_for_zone(zone_tier), pos, zone_tier)
		_spawn_timer = maxf(0.4, 1.8 - 0.45 * float(zone_tier - 1))

	for z in _pool:
		if z.is_active:
			z.step_ai(delta, player, flow_field, build_manager)

	if build_manager != null:
		var active: Array = get_active_zombies()
		for trap in build_manager.get_active_traps():
			trap.evaluate_targets(active)
