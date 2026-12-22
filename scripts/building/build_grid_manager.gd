class_name BuildGridManager
extends Node3D
## 3m x 3m grid-snapped fortification & trap builder with cell occupancy enforcement,
## Wood -> Stone -> Metal upgrades, and full trap + HP chunk-delta persistence.

const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")
const WorldConfig = preload("res://scripts/world/world_config.gd")
const TrapActorScript = preload("res://scripts/building/trap_actor.gd")

const GRID_STEP: float = 3.0

var flow_field = null
var build_mode_active: bool = false
var selected_piece: String = "full_wall"
var selected_tier: int = 0
var selected_trap: String = "floor_spikes"

var _pieces: Dictionary = {} # piece_id -> Dict
var _occupied: Dictionary = {} # "x_y_z" -> piece_id
var _next_id: int = 1


func snap_to_grid(pos: Vector3) -> Vector3:
	return Vector3(
		clampf(round(pos.x / GRID_STEP) * GRID_STEP, -792.0, 792.0),
		clampf(round(pos.y / GRID_STEP) * GRID_STEP, 0.0, 30.0),
		clampf(round(pos.z / GRID_STEP) * GRID_STEP, -792.0, 792.0)
	)


func _occ_key(snapped: Vector3) -> String:
	return "%d_%d_%d" % [int(round(snapped.x)), int(round(snapped.y)), int(round(snapped.z))]


func clear_all() -> void:
	for rec in _pieces.values():
		if is_instance_valid(rec["node"]):
			rec["node"].queue_free()
	_pieces.clear()
	_occupied.clear()
	if flow_field != null:
		flow_field.clear_all_walls()
	build_mode_active = false


func toggle_build_mode() -> void:
	build_mode_active = not build_mode_active
	if EventBus:
		EventBus.build_mode_changed.emit(build_mode_active, selected_piece, selected_tier)


func cycle_piece() -> void:
	var keys: Array = CraftCatalog.FORT_PIECES.keys()
	var idx: int = keys.find(selected_piece)
	selected_piece = keys[(idx + 1) % keys.size()]
	if EventBus:
		EventBus.build_mode_changed.emit(build_mode_active, selected_piece, selected_tier)


func cycle_trap() -> void:
	var keys: Array = CraftCatalog.TRAPS.keys()
	var idx: int = keys.find(selected_trap)
	selected_trap = keys[(idx + 1) % keys.size()]


func place_piece(piece_type: String, world_pos: Vector3, yaw_step: int = 0, tier: int = 0, free_restore: bool = false) -> String:
	if not CraftCatalog.FORT_PIECES.has(piece_type):
		return ""
	var snapped: Vector3 = snap_to_grid(world_pos)
	var okey: String = _occ_key(snapped)
	if _occupied.has(okey):
		return "" # Prevent stacking multiple pieces in the same cell

	var t_idx: int = clampi(tier, 0, CraftCatalog.FORT_TIERS.size() - 1)
	var tier_cfg: Dictionary = CraftCatalog.FORT_TIERS[t_idx]
	if not free_restore:
		if not GameState.consume_materials({tier_cfg["material"]: int(tier_cfg["cost"])}):
			return ""

	var piece_cfg: Dictionary = CraftCatalog.FORT_PIECES[piece_type]
	var max_hp: float = float(piece_cfg["base_hp"]) * float(tier_cfg["hp_mult"])
	var piece_id := "fort_%d" % _next_id
	_next_id += 1

	var body := StaticBody3D.new()
	body.name = piece_id
	body.position = snapped
	body.rotation.y = float(yaw_step % 4) * (PI * 0.5)
	body.add_to_group("fortifications")
	body.set_meta("piece_id", piece_id)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = piece_cfg["size"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tier_cfg["color"]
	mat.roughness = 0.85 if t_idx < 2 else 0.45
	mat.metallic = 0.05 if t_idx < 2 else 0.72
	box.material = mat
	mesh_inst.mesh = box
	mesh_inst.position.y = box.size.y * 0.5
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position.y = box.size.y * 0.5
	body.add_child(col)
	add_child(body)

	var cell: Vector2i = flow_field.world_to_cell(snapped) if flow_field != null else Vector2i(int(snapped.x / 3.0), int(snapped.z / 3.0))
	if flow_field != null and bool(piece_cfg["blocks_path"]) and snapped.y < 1.5:
		flow_field.set_cell_wall(cell, max_hp, piece_id)

	_occupied[okey] = piece_id
	_pieces[piece_id] = {
		"node": body,
		"mesh": mesh_inst,
		"type": piece_type,
		"tier": t_idx,
		"hp": max_hp,
		"max_hp": max_hp,
		"pos": snapped,
		"occ_key": okey,
		"yaw": yaw_step % 4,
		"cell": cell,
		"traps": [],
	}
	return piece_id


func find_piece_near(world_pos: Vector3, max_dist: float = 4.5) -> String:
	var best_id: String = ""
	var best_d: float = max_dist
	for pid in _pieces.keys():
		var d: float = world_pos.distance_to(_pieces[pid]["pos"])
		if d < best_d:
			best_d = d
			best_id = pid
	return best_id


func upgrade_piece(piece_id: String) -> bool:
	if not _pieces.has(piece_id):
		return false
	var rec: Dictionary = _pieces[piece_id]
	var next_tier: int = int(rec["tier"]) + 1
	if next_tier >= CraftCatalog.FORT_TIERS.size():
		return false
	var tier_cfg: Dictionary = CraftCatalog.FORT_TIERS[next_tier]
	if not GameState.consume_materials({tier_cfg["material"]: int(tier_cfg["cost"])}):
		return false

	var piece_cfg: Dictionary = CraftCatalog.FORT_PIECES[rec["type"]]
	var new_max: float = float(piece_cfg["base_hp"]) * float(tier_cfg["hp_mult"])
	rec["tier"] = next_tier
	rec["max_hp"] = new_max
	rec["hp"] = new_max
	var mesh_inst: MeshInstance3D = rec["mesh"]
	if mesh_inst and mesh_inst.mesh is BoxMesh and mesh_inst.mesh.material is StandardMaterial3D:
		var m: StandardMaterial3D = mesh_inst.mesh.material
		m.albedo_color = tier_cfg["color"]
		m.metallic = 0.72 if next_tier == 2 else 0.05
	if flow_field != null and bool(piece_cfg["blocks_path"]):
		flow_field.set_cell_wall(rec["cell"], new_max, piece_id)
	return true


func damage_piece(piece_id: String, amount: float) -> bool:
	if not _pieces.has(piece_id) or amount <= 0.0:
		return false
	var rec: Dictionary = _pieces[piece_id]
	rec["hp"] = float(rec["hp"]) - amount
	if float(rec["hp"]) <= 0.0:
		if flow_field != null:
			flow_field.clear_cell_wall(rec["cell"])
		_occupied.erase(rec["occ_key"])
		if is_instance_valid(rec["node"]):
			rec["node"].queue_free()
		_pieces.erase(piece_id)
		return true
	return false


func place_trap(trap_id: String, host_piece_id: String, free_restore: bool = false) -> bool:
	if not CraftCatalog.TRAPS.has(trap_id) or not _pieces.has(host_piece_id):
		return false
	var cfg: Dictionary = CraftCatalog.TRAPS[trap_id]
	if not free_restore and not GameState.consume_materials(cfg["cost"]):
		return false
	var rec: Dictionary = _pieces[host_piece_id]
	var trap = TrapActorScript.new()
	trap.setup(trap_id)
	trap.position = Vector3(0.0, 0.3, 0.0)
	rec["node"].add_child(trap)
	rec["traps"].append(trap)
	return true


func get_active_traps() -> Array:
	var out: Array = []
	for rec in _pieces.values():
		for t in rec["traps"]:
			if is_instance_valid(t):
				out.append(t)
	return out


func export_chunk_deltas() -> Dictionary:
	var out: Dictionary = {}
	for pid in _pieces.keys():
		var rec: Dictionary = _pieces[pid]
		var ck: String = WorldConfig.chunk_key(WorldConfig.world_to_chunk(rec["pos"]))
		if not out.has(ck):
			out[ck] = []
		var trap_ids: Array = []
		for t in rec["traps"]:
			if is_instance_valid(t):
				trap_ids.append(t.trap_id)
		out[ck].append({
			"type": rec["type"],
			"tier": rec["tier"],
			"hp": rec["hp"],
			"pos": [rec["pos"].x, rec["pos"].y, rec["pos"].z],
			"yaw": rec["yaw"],
			"traps": trap_ids,
		})
	return out


func import_chunk_deltas(deltas: Dictionary) -> void:
	clear_all()
	for ck in deltas.keys():
		var arr = deltas[ck]
		if not (arr is Array):
			continue
		for item in arr:
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var p = item.get("pos", [])
			if not (p is Array) or p.size() < 3:
				continue
			var pid: String = place_piece(
				str(item.get("type", "full_wall")),
				Vector3(float(p[0]), float(p[1]), float(p[2])),
				int(item.get("yaw", 0)),
				int(item.get("tier", 0)),
				true
			)
			if pid != "":
				if item.has("hp"):
					_pieces[pid]["hp"] = minf(float(item["hp"]), float(_pieces[pid]["max_hp"]))
				var traps = item.get("traps", [])
				if traps is Array:
					for tid in traps:
						place_trap(str(tid), pid, true)
