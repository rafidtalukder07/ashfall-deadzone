class_name ChunkGenerator
extends RefCounted
## Deterministic builder for each 100m x 100m open-world chunk: batched building shells, roads,
## destructible props/barricades/vehicles/crystals, and interactive stations.

const WorldConfig = preload("res://scripts/world/world_config.gd")
const DestructiblePropScript = preload("res://scripts/world/destructible_prop.gd")
const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")

const PROP_ARCHETYPES: Array[Dictionary] = [
	{"label": "Wooden Barricade", "mat": "timber", "yield": 18, "hp": 45.0, "size": Vector3(2.8, 1.4, 0.45), "color": Color(0.46, 0.33, 0.20), "metal": 0.05},
	{"label": "Abandoned Sedan", "mat": "scrap", "yield": 30, "hp": 110.0, "size": Vector3(2.1, 1.45, 4.4), "color": Color(0.28, 0.31, 0.35), "metal": 0.65},
	{"label": "Concrete Jersey Barrier", "mat": "masonry", "yield": 24, "hp": 95.0, "size": Vector3(3.2, 1.1, 0.7), "color": Color(0.48, 0.49, 0.47), "metal": 0.05},
	{"label": "Power Transformer", "mat": "electronics", "yield": 18, "hp": 70.0, "size": Vector3(1.5, 2.0, 1.5), "color": Color(0.22, 0.34, 0.32), "metal": 0.70},
	{"label": "Aether Crystal Cluster", "mat": "aether", "yield": 10, "hp": 80.0, "size": Vector3(1.1, 1.8, 1.1), "color": Color(0.55, 0.18, 0.92), "metal": 0.30, "emission": Color(0.65, 0.20, 1.0)},
]


static func build_chunk(chunk_coord: Vector2i, destroyed_props: Array, on_prop_broken: Callable) -> Node3D:
	var root := Node3D.new()
	var c_key: String = WorldConfig.chunk_key(chunk_coord)
	root.name = "Chunk_" + c_key
	var origin: Vector3 = WorldConfig.chunk_to_world_origin(chunk_coord)
	root.position = origin

	var center_world: Vector3 = origin + Vector3(50.0, 0.0, 50.0)
	var zone_tier: int = WorldConfig.get_zone_tier(center_world)

	var rng := RandomNumberGenerator.new()
	rng.seed = hash("ashfall_%d_%d" % [chunk_coord.x, chunk_coord.y])

	# Ground slab (batched static collider + zone-tinted gritty asphalt/earth material)
	var ground := StaticBody3D.new()
	var ground_mesh := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(WorldConfig.CHUNK_SIZE, 0.5, WorldConfig.CHUNK_SIZE)
	var gmat := StandardMaterial3D.new()
	match zone_tier:
		3: gmat.albedo_color = Color(0.18, 0.14, 0.15)
		2: gmat.albedo_color = Color(0.21, 0.21, 0.20)
		_: gmat.albedo_color = Color(0.22, 0.25, 0.20)
	gmat.roughness = 0.94
	plane.material = gmat
	ground_mesh.mesh = plane
	ground_mesh.position = Vector3(50.0, -0.25, 50.0)
	ground.add_child(ground_mesh)

	var gcol := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = plane.size
	gcol.shape = gshape
	gcol.position = ground_mesh.position
	ground.add_child(gcol)
	root.add_child(ground)

	# Road cross strip on even chunks for clean navigation & Escort routes
	if chunk_coord.x % 2 == 0 or chunk_coord.y % 2 == 0:
		var road := MeshInstance3D.new()
		var rmesh := BoxMesh.new()
		rmesh.size = Vector3(12.0 if chunk_coord.x % 2 == 0 else 100.0, 0.06, 100.0 if chunk_coord.x % 2 == 0 else 12.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color(0.13, 0.13, 0.14)
		rmat.roughness = 0.9
		rmesh.material = rmat
		road.mesh = rmesh
		road.position = Vector3(50.0, 0.03, 50.0)
		root.add_child(road)

	# Batched static outer building shells (2-3 per chunk, leaving road corridors clear)
	var bldg_count: int = 2 + (zone_tier - 1)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.26, 0.27, 0.29) if zone_tier == 2 else (Color(0.20, 0.18, 0.20) if zone_tier == 3 else Color(0.32, 0.30, 0.27))
	bmat.roughness = 0.88
	for i in range(bldg_count):
		var bx: float = 18.0 if (i % 2 == 0) else 82.0
		var bz: float = 20.0 + float(i) * 24.0
		var bw: float = rng.randf_range(12.0, 18.0)
		var bd: float = rng.randf_range(12.0, 18.0)
		var bh: float = rng.randf_range(6.0, 10.0 + float(zone_tier) * 6.0)
		var bbody := StaticBody3D.new()
		var bm := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(bw, bh, bd)
		bmesh.material = bmat
		bm.mesh = bmesh
		bm.position = Vector3(bx, bh * 0.5, bz)
		bbody.add_child(bm)
		var bcol := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = bmesh.size
		bcol.shape = bshape
		bcol.position = bm.position
		bbody.add_child(bcol)
		root.add_child(bbody)

	# Destructible world props (6 per chunk; skip already-destroyed IDs)
	for p_idx in range(6):
		var p_id := "prop_%s_%d" % [c_key, p_idx]
		if destroyed_props.has(p_id):
			continue
		var arch_idx: int = rng.randi_range(0, 3 if zone_tier == 1 else 4)
		var arch: Dictionary = PROP_ARCHETYPES[arch_idx]
		var prop = DestructiblePropScript.new()
		prop.prop_id = p_id
		prop.chunk_key = c_key
		prop.prop_label = arch["label"]
		prop.material_id = arch["mat"]
		prop.yield_amount = int(arch["yield"]) * zone_tier
		prop.max_hp = float(arch["hp"]) * (1.0 + 0.35 * (zone_tier - 1))
		var px: float = rng.randf_range(10.0, 90.0)
		var pz: float = rng.randf_range(10.0, 90.0)
		prop.position = Vector3(px, 0.0, pz)
		prop.rotation.y = rng.randf_range(0.0, TAU)
		prop.setup_visual(arch["size"], arch["color"], float(arch["metal"]), 0.8, arch.get("emission", Color.BLACK))
		if on_prop_broken.is_valid():
			prop.broken.connect(on_prop_broken)
		root.add_child(prop)

	# Interactive Stations (Pack-a-Punch, Perk Machine, Contract Radio, Buy Station, Exfil Beacon)
	var station_hash: int = (chunk_coord.x * 7 + chunk_coord.y * 13) % 10
	if station_hash == 0:
		_add_station(root, "pap", "Pack-a-Punch Tier %d (%d Essence)" % [zone_tier, [5000, 10000, 15000][zone_tier - 1]],
			Vector3(58.0, 0.0, 58.0), Color(0.55, 0.22, 0.95), {"zone_tier": zone_tier})
	elif station_hash == 2:
		var perk_keys: Array = CraftCatalog.PERKS.keys()
		var perk_id: String = perk_keys[(chunk_coord.x + chunk_coord.y) % perk_keys.size()]
		var perk: Dictionary = CraftCatalog.PERKS[perk_id]
		_add_station(root, "perk", "%s Machine (%d Essence)" % [perk["name"], int(perk["cost"])],
			Vector3(42.0, 0.0, 56.0), perk["color"], {"perk_id": perk_id})
	elif station_hash in [3, 6, 8]:
		var ctypes := ["bounty", "holdout", "spore_purge", "safe_crack", "stronghold", "escort"]
		var ctype: String = ctypes[(chunk_coord.x * 3 + chunk_coord.y) % ctypes.size()]
		_add_station(root, "contract", "Contract Terminal: %s (Zone %d)" % [ctype.capitalize(), zone_tier],
			Vector3(54.0, 0.0, 44.0), Color(0.18, 0.85, 0.55), {"contract_type": ctype, "zone_tier": zone_tier})
	elif station_hash == 5:
		_add_station(root, "buy_station", "Tactical Buy Station",
			Vector3(44.0, 0.0, 44.0), Color(0.95, 0.72, 0.16), {"zone_tier": zone_tier})

	# Check if an Exfil Beacon lives in this chunk
	for exfil_pos in WorldConfig.EXFIL_BEACONS:
		if WorldConfig.world_to_chunk(exfil_pos) == chunk_coord:
			var local_pos: Vector3 = exfil_pos - origin
			_add_station(root, "exfil", "Call Exfil Chopper", local_pos, Color(0.15, 0.95, 0.35), {"world_pos": exfil_pos})

	return root


static func _add_station(parent: Node3D, station_type: String, label: String, local_pos: Vector3, glow_color: Color, meta: Dictionary) -> void:
	var station := Area3D.new()
	station.name = "Station_" + station_type
	station.position = local_pos
	station.add_to_group("interactables")
	station.set_meta("station_type", station_type)
	station.set_meta("label", label)
	station.set_meta("station_meta", meta)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.4, 2.2, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glow_color.darkened(0.35)
	mat.emission_enabled = true
	mat.emission = glow_color
	mat.emission_energy_multiplier = 2.0
	box.material = mat
	mesh_inst.mesh = box
	mesh_inst.position.y = 1.1
	station.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.6
	col.shape = sphere
	col.position.y = 1.1
	station.add_child(col)
	parent.add_child(station)
