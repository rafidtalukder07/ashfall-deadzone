class_name WorldConfig
extends RefCounted
## Deterministic 1.6 km x 1.6 km (16x16 chunks of 100m) open-world layout with 3 concentric Threat Zones & 8 POIs.

const WORLD_SIZE: float = 1600.0
const HALF_WORLD: float = 800.0
const CHUNK_SIZE: float = 100.0
const GRID_DIM: int = 16

const ZONE3_RADIUS: float = 240.0
const ZONE2_RADIUS: float = 520.0

const POIS: Array[Dictionary] = [
	{"name": "Ground Zero Crater", "center": Vector2(0.0, 0.0), "radius": 180.0, "zone": 3},
	{"name": "Military Command Bunker", "center": Vector2(160.0, -140.0), "radius": 130.0, "zone": 3},
	{"name": "St. Jude Quarantine Hospital", "center": Vector2(-340.0, -180.0), "radius": 160.0, "zone": 2},
	{"name": "Ironworks Industrial Foundry", "center": Vector2(360.0, 120.0), "radius": 170.0, "zone": 2},
	{"name": "Eastside Fuel Depot", "center": Vector2(220.0, 340.0), "radius": 140.0, "zone": 2},
	{"name": "North Ridge Quarry", "center": Vector2(-180.0, -560.0), "radius": 180.0, "zone": 1},
	{"name": "I-95 Highway Overpass", "center": Vector2(480.0, -460.0), "radius": 180.0, "zone": 1},
	{"name": "Outskirts Suburbs", "center": Vector2(-560.0, 480.0), "radius": 240.0, "zone": 1},
]

const EXFIL_BEACONS: Array[Vector3] = [
	Vector3(-640.0, 0.0, 560.0),
	Vector3(620.0, 0.0, 580.0),
	Vector3(640.0, 0.0, -560.0),
	Vector3(-600.0, 0.0, -580.0),
]


static func world_to_chunk(pos: Vector3) -> Vector2i:
	var cx: int = clampi(int(floor((pos.x + HALF_WORLD) / CHUNK_SIZE)), 0, GRID_DIM - 1)
	var cz: int = clampi(int(floor((pos.z + HALF_WORLD) / CHUNK_SIZE)), 0, GRID_DIM - 1)
	return Vector2i(cx, cz)


static func chunk_to_world_origin(chunk_coord: Vector2i) -> Vector3:
	var cx: int = clampi(chunk_coord.x, 0, GRID_DIM - 1)
	var cz: int = clampi(chunk_coord.y, 0, GRID_DIM - 1)
	return Vector3(-HALF_WORLD + cx * CHUNK_SIZE, 0.0, -HALF_WORLD + cz * CHUNK_SIZE)


static func chunk_key(chunk_coord: Vector2i) -> String:
	return "%d_%d" % [chunk_coord.x, chunk_coord.y]


static func get_zone_tier(pos: Vector3) -> int:
	var dist: float = Vector2(pos.x, pos.z).length()
	if dist <= ZONE3_RADIUS:
		return 3
	if dist <= ZONE2_RADIUS:
		return 2
	return 1


static func get_poi_at(pos: Vector3) -> String:
	var p2 := Vector2(pos.x, pos.z)
	for poi in POIS:
		if p2.distance_to(poi["center"]) <= float(poi["radius"]):
			return str(poi["name"])
	match get_zone_tier(pos):
		3: return "Red Quarantine Sector"
		2: return "Industrial Core"
		_: return "Outskirts Perimeter"


static func get_escort_route(chunk_coord: Vector2i) -> PackedVector3Array:
	var origin: Vector3 = chunk_to_world_origin(chunk_coord) + Vector3(50.0, 0.0, 50.0)
	var raw: Array[Vector3] = [
		origin,
		origin + Vector3(45.0, 0.0, 0.0),
		origin + Vector3(45.0, 0.0, 45.0),
		origin + Vector3(90.0, 0.0, 45.0),
	]
	var clamped := PackedVector3Array()
	for p in raw:
		clamped.append(Vector3(clampf(p.x, -795.0, 795.0), 0.0, clampf(p.z, -795.0, 795.0)))
	return clamped
