extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_zombie_pool_preallocates_spawns_and_recycles_far(ctx: Dictionary) -> void:
	var zp_script = load("res://scripts/ai/zombie_pool.gd")
	_expect(ctx, zp_script != null, "zombie_pool.gd missing")
	if zp_script == null:
		return
	var pool = zp_script.new()
	add_child(pool)
	pool.preallocate(48)
	_expect(ctx, pool.get_active_count() == 0, "Preallocated pool should start with 0 active")
	for i in range(40):
		var z = pool.spawn_zombie("shambler", Vector3(float(i * 4), 0.0, 0.0), 1)
		_expect(ctx, z != null, "Spawn %d should succeed" % i)
	_expect(ctx, pool.get_active_count() == 40, "Expected 40 active zombies, got %d" % pool.get_active_count())
	var recycled: int = pool.despawn_far(Vector3.ZERO, 120.0)
	_expect(ctx, recycled > 0 and pool.get_active_count() < 40, "Should recycle zombies beyond 120m")
	pool.queue_free()


func test_zombie_variants_armor_bloater_tick_lod_and_elevation(ctx: Dictionary) -> void:
	var za_script = load("res://scripts/ai/zombie_actor.gd")
	_expect(ctx, za_script != null, "zombie_actor.gd missing")
	if za_script == null:
		return
	var z = za_script.new()
	add_child(z)
	z.activate("armored_riot", Vector3.ZERO, 1)
	_expect(ctx, z.get_tick_interval(20.0) < z.get_tick_interval(70.0), "Near zombies must tick faster than far zombies")
	var armor_hit: Dictionary = z.apply_hit(50.0, false, "shatter")
	_expect(ctx, armor_hit.get("hit_armor", false) == true, "Armored Riot should absorb body hit into armor")

	z.activate("bloater", Vector3.ZERO, 1)
	var kill_res: Dictionary = z.apply_hit(9999.0, true, "")
	_expect(ctx, kill_res.get("killed", false) == true and kill_res.get("exploded", false) == true, "Bloater must explode on death")

	z.activate("acid_spitter", Vector3.ZERO, 2)
	_expect(ctx, z.can_hit_elevated == true, "Acid Spitter must be able to hit elevated players")
	z.queue_free()
