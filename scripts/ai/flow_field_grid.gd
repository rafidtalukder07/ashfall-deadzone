class_name FlowFieldGrid
extends RefCounted
## Fast 3m ground-plane Dijkstra flow-field layered over static chunk navigation.
## Funnels zombies through open trap tunnels; when completely walled off, picks the lowest-HP wall to breach.

const CELL_SIZE: float = 3.0
const MAX_CELL_COORD: int = 270 # Covers -810m..+810m safely

var _walls: Dictionary = {} # Vector2i -> {"hp": float, "piece_id": String}
var _costs: Dictionary = {} # Vector2i -> float
var _best_breach_piece: String = ""
var _target_cell: Vector2i = Vector2i.ZERO


func world_to_cell(pos: Vector3) -> Vector2i:
	var cx: int = clampi(int(round(pos.x / CELL_SIZE)), -MAX_CELL_COORD, MAX_CELL_COORD)
	var cz: int = clampi(int(round(pos.z / CELL_SIZE)), -MAX_CELL_COORD, MAX_CELL_COORD)
	return Vector2i(cx, cz)


func set_cell_wall(cell: Vector2i, hp: float, piece_id: String) -> void:
	_walls[cell] = {"hp": maxf(hp, 1.0), "piece_id": piece_id}


func clear_cell_wall(cell: Vector2i) -> void:
	_walls.erase(cell)


func rebuild_around(target_pos: Vector3, radius_cells: int = 24) -> void:
	_costs.clear()
	_best_breach_piece = ""
	_target_cell = world_to_cell(target_pos)
	_costs[_target_cell] = 0.0

	# Track lowest-HP adjacent wall encountered in case target is enclosed
	var lowest_wall_hp: float = INF
	var queue: Array[Vector2i] = [_target_cell]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head: int = 0

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var cur_cost: float = float(_costs[cur])

		for d in dirs:
			var nxt: Vector2i = cur + d
			if abs(nxt.x - _target_cell.x) > radius_cells or abs(nxt.y - _target_cell.y) > radius_cells:
				continue
			if abs(nxt.x) > MAX_CELL_COORD or abs(nxt.y) > MAX_CELL_COORD:
				continue
			var step_cost: float = 1.0
			if _walls.has(nxt):
				var w: Dictionary = _walls[nxt]
				var w_hp: float = float(w["hp"])
				if w_hp < lowest_wall_hp:
					lowest_wall_hp = w_hp
					_best_breach_piece = str(w["piece_id"])
				# Wall traversal has high cost proportional to HP so zombies prefer open tunnels,
				# but still route through the weakest wall if completely sealed off.
				step_cost = 15.0 + w_hp * 0.1
			var new_cost: float = cur_cost + step_cost
			if not _costs.has(nxt) or new_cost < float(_costs[nxt]):
				_costs[nxt] = new_cost
				queue.append(nxt)


func sample_direction(pos: Vector3) -> Dictionary:
	var cell: Vector2i = world_to_cell(pos)
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	var best_cell: Vector2i = _target_cell
	var best_cost: float = float(_costs.get(cell, INF))
	var breach_id: String = ""

	for d in dirs:
		var n: Vector2i = cell + d
		if _costs.has(n):
			var c: float = float(_costs[n])
			if c < best_cost:
				best_cost = c
				best_cell = n
				if _walls.has(n):
					breach_id = str(_walls[n]["piece_id"])
				else:
					breach_id = ""

	if breach_id == "" and _best_breach_piece != "" and best_cost >= 15.0:
		breach_id = _best_breach_piece

	var target_world := Vector3(best_cell.x * CELL_SIZE, pos.y, best_cell.y * CELL_SIZE)
	var dir_vec := (target_world - pos)
	dir_vec.y = 0.0
	if dir_vec.length_squared() < 0.001:
		var fallback := Vector3(_target_cell.x * CELL_SIZE - pos.x, 0.0, _target_cell.y * CELL_SIZE - pos.z)
		dir_vec = fallback.normalized() if fallback.length_squared() > 0.001 else Vector3.FORWARD
	else:
		dir_vec = dir_vec.normalized()

	return {"dir": dir_vec, "breach_piece_id": breach_id}
