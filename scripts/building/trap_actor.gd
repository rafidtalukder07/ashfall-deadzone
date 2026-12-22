class_name TrapActor
extends Area3D
## Tactical trap mounted onto player fortifications (Floor Spikes, Electric Ceiling, Wall Launcher, Sentry Turret, Cryo Pad, C4/Wire).

const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")

var trap_id: String = "floor_spikes"
var charges: int = 25
var _cooldown: float = 0.0


func setup(t_id: String) -> void:
	trap_id = t_id if CraftCatalog.TRAPS.has(t_id) else "floor_spikes"
	var cfg: Dictionary = CraftCatalog.TRAPS[trap_id]
	charges = int(cfg["charges"])

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 0.22, 2.4) if trap_id != "sentry_turret" else Vector3(0.7, 1.1, 0.7)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cfg["color"]
	mat.emission_enabled = true
	mat.emission = cfg["color"]
	mat.emission_energy_multiplier = 0.7
	box.material = mat
	mesh.mesh = box
	mesh.position.y = box.size.y * 0.5
	add_child(mesh)

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = float(cfg.get("range", cfg.get("radius", 2.4)))
	col.shape = sphere
	add_child(col)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)


func evaluate_targets(zombies: Array) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if charges <= 0 or _cooldown > 0.0 or zombies.is_empty():
		return results
	var cfg: Dictionary = CraftCatalog.TRAPS[trap_id]
	var max_r: float = float(cfg.get("range", cfg.get("radius", 3.0)))
	var dmg: float = float(cfg["damage"])
	var mod_tag: String = "cryo" if trap_id == "cryo_pad" else ("dead_wire" if trap_id == "electric_ceiling" else "")

	var hit_any: bool = false
	for z in zombies:
		if not is_instance_valid(z) or not z.get("is_active"):
			continue
		if z.global_position.distance_to(global_position) <= max_r:
			hit_any = true
			if z.has_method("apply_hit"):
				results.append(z.apply_hit(dmg, false, mod_tag))
			if trap_id == "sentry_turret":
				break # Single-target high-ROF turret
	if hit_any:
		charges -= 1
		_cooldown = float(cfg["cooldown"])
		if charges <= 0:
			queue_free()
	return results
