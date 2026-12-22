class_name ChunkStreamer
extends Node3D
## Streams a 5x5 neighborhood of 100m chunks around the player, tracks per-chunk deltas across unloads,
## and drives gritty time-of-day lighting and exponential fog.

const WorldConfig = preload("res://scripts/world/world_config.gd")
const ChunkGenerator = preload("res://scripts/world/chunk_generator.gd")

const ACTIVE_RADIUS: int = 2 # 5x5 = up to 25 chunks

var _active_chunks: Dictionary = {} # chunk_key -> Node3D
var _chunk_deltas: Dictionary = {} # chunk_key -> {"destroyed_props": Array, "forts": Dictionary}
var _last_center_chunk: Vector2i = Vector2i(-999, -999)
var _time_of_day: float = 0.28 # Overcast dusk start
var _sun_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null


func _ready() -> void:
	_setup_atmosphere()


func _setup_atmosphere() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.rotation_degrees = Vector3(-38.0, 35.0, 0.0)
	_sun_light.light_energy = 1.15
	_sun_light.light_color = Color(1.0, 0.92, 0.82)
	_sun_light.shadow_enabled = true
	add_child(_sun_light)

	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.12, 0.15)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.32, 0.38)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.18, 0.22)
	env.fog_density = 0.0085
	_world_env.environment = env
	add_child(_world_env)


func _process(delta: float) -> void:
	# Subtle 12-minute full day/night cycle
	_time_of_day = fmod(_time_of_day + delta / 720.0, 1.0)
	if _sun_light:
		var sun_pitch: float = lerpf(-12.0, -72.0, sin(_time_of_day * PI))
		_sun_light.rotation_degrees.x = sun_pitch
		_sun_light.light_energy = lerpf(0.35, 1.25, maxf(0.0, sin(_time_of_day * PI)))


func update_focus(player_pos: Vector3) -> void:
	var center: Vector2i = WorldConfig.world_to_chunk(player_pos)
	if GameState:
		GameState.set_zone(WorldConfig.get_zone_tier(player_pos), WorldConfig.get_poi_at(player_pos))
	if center == _last_center_chunk and not _active_chunks.is_empty():
		return
	_last_center_chunk = center

	var desired: Dictionary = {}
	for dx in range(-ACTIVE_RADIUS, ACTIVE_RADIUS + 1):
		for dz in range(-ACTIVE_RADIUS, ACTIVE_RADIUS + 1):
			var cx: int = center.x + dx
			var cz: int = center.y + dz
			if cx >= 0 and cx < WorldConfig.GRID_DIM and cz >= 0 and cz < WorldConfig.GRID_DIM:
				var coord := Vector2i(cx, cz)
				desired[WorldConfig.chunk_key(coord)] = coord

	# Unload distant chunks
	for k in _active_chunks.keys():
		if not desired.has(k):
			var node: Node3D = _active_chunks[k]
			node.queue_free()
			_active_chunks.erase(k)

	# Load missing chunks
	for k in desired.keys():
		if not _active_chunks.has(k):
			var destroyed: Array = _chunk_deltas.get(k, {}).get("destroyed_props", [])
			var chunk_node: Node3D = ChunkGenerator.build_chunk(desired[k], destroyed, Callable(self, "record_prop_destroyed"))
			add_child(chunk_node)
			_active_chunks[k] = chunk_node


func record_prop_destroyed(c_key: String, prop_id: String, _world_pos: Vector3 = Vector3.ZERO) -> void:
	if not _chunk_deltas.has(c_key):
		_chunk_deltas[c_key] = {"destroyed_props": [], "forts": {}}
	var arr: Array = _chunk_deltas[c_key]["destroyed_props"]
	if not arr.has(prop_id):
		arr.append(prop_id)


func get_chunk_deltas() -> Dictionary:
	return _chunk_deltas.duplicate(true)


func load_chunk_deltas(deltas: Dictionary) -> void:
	_chunk_deltas = deltas.duplicate(true)


func get_active_chunk_count() -> int:
	return _active_chunks.size()
