class_name FlowFieldGrid
extends RefCounted
## Fast 3m ground-plane Dijkstra flow-field layered over static chunk navigation.
## Funnels zombies through open trap tunnels; only triggers wall breach when directly adjacent to a blocking wall.

const CELL_SIZE: float = 3.0
const MAX_CELL_COORD: int = 265 # Covers -795m..+795m safely

var _walls: Dictionary = {} # Vector2i -> {"hp": float, "piece_id": String}
var _costs: Dictionary = {} # Vector2i -> float
var _target_cell: Vector2i = Vector2i.ZERO


func world_to_cell(pos: Vector3) -> Vector2i:
	var cx: int = clampi(int(round(pos.x / CELL_SIZE)), -MAX_CELL_COORD, MAX_CELL_COORD)
	var cz: int = clampi(int(round(pos.z / CELL_SIZE)), -MAX_CELL_COORD, MAX_CELL_COORD)
	return Vector2i(cx, cz)


func set_cell_wall(cell: Vector2i, hp: float, piece_id: String) -> void:
	_walls[cell] = {"hp": maxf(hp, 1.0), "piece_id": piece_id}


func clear_cell_wall(cell: Vector2i) -> void:
	_walls.erase(cell)


func clear_all_walls() -> void:
	_walls.clear()


func rebuild_around(target_pos: Vector3, radius_cells: int = 22) -> void:
	_costs.clear()
	_target_cell = world_to_cell(target_pos)
	_costs[_target_cell] = 0.0

	# Min-heap priority queue: entries are [cost: float, cell: Vector2i]
	var heap: Array = [[0.0, _target_cell]]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	while not heap.is_empty():
		var top: Array = _heap_pop(heap)
		var cur_cost: float = float(top[0])
		var cur: Vector2i = top[1]
		if cur_cost > float(_costs.get(cur, INF)):
			continue

		for d in dirs:
			var nxt: Vector2i = cur + d
			if abs(nxt.x - _target_cell.x) > radius_cells or abs(nxt.y - _target_cell.y) > radius_cells:
				continue
			if abs(nxt.x) > MAX_CELL_COORD or abs(nxt.y) > MAX_CELL_COORD:
				continue
			var step_cost: float = 1.0
			if _walls.has(nxt):
				step_cost = 15.0 + float(_walls[nxt]["hp"]) * 0.1
			var new_cost: float = cur_cost + step_cost
			if new_cost < float(_costs.get(nxt, INF)):
				_costs[nxt] = new_cost
				_heap_push(heap, [new_cost, nxt])


func sample_direction(pos: Vector3) -> Dictionary:
	var cell: Vector2i = world_to_cell(pos)
	# If outside local flow-field radius, steer directly toward target with NO remote wall breach
	if not _costs.has(cell):
		var direct := Vector3(_target_cell.x * CELL_SIZE - pos.x, 0.0, _target_cell.y * CELL_SIZE - pos.z)
		return {
			"dir": direct.normalized() if direct.length_squared() > 0.001 else Vector3.FORWARD,
			"breach_piece_id": "",
		}

	# 4-neighbor sampling matching 4-neighbor Dijkstra prevents diagonal corner-cutting into walls
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var best_cell: Vector2i = cell
	var best_cost: float = float(_costs[cell])
	var breach_id: String = ""

	for d in dirs:
		var n: Vector2i = cell + d
		if _costs.has(n):
			var c: float = float(_costs[n])
			if c < best_cost:
				best_cost = c
				best_cell = n
				breach_id = str(_walls[n]["piece_id"]) if _walls.has(n) else ""

	var target_world := Vector3(best_cell.x * CELL_SIZE, pos.y, best_cell.y * CELL_SIZE)
	var dir_vec := target_world - pos
	dir_vec.y = 0.0
	if dir_vec.length_squared() < 0.001:
		var fallback := Vector3(_target_cell.x * CELL_SIZE - pos.x, 0.0, _target_cell.y * CELL_SIZE - pos.z)
		dir_vec = fallback.normalized() if fallback.length_squared() > 0.001 else Vector3.FORWARD
	else:
		dir_vec = dir_vec.normalized()

	return {"dir": dir_vec, "breach_piece_id": breach_id}


func _heap_push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i: int = heap.size() - 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if float(heap[i][0]) < float(heap[p][0]):
			var tmp = heap[i]
			heap[i] = heap[p]
			heap[p] = tmp
			i = p
		else:
			break


func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i: int = 0
		var n: int = heap.size()
		while true:
			var l: int = (i << 1) + 1
			var r: int = l + 1
			var smallest: int = i
			if l < n and float(heap[l][0]) < float(heap[smallest][0]):
				smallest = l
			if r < n and float(heap[r][0]) < float(heap[smallest][0]):
				smallest = r
			if smallest != i:
				var tmp = heap[i]
				heap[i] = heap[smallest]
				heap[smallest] = tmp
				i = smallest
			else:
				break
	return top
