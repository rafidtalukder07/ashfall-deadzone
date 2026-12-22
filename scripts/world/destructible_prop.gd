class_name DestructibleProp
extends StaticBody3D
## Destructible world prop (cars, crates, barricades, generators, Aether crystals) that drops crafting materials.

signal broken(chunk_key: String, prop_id: String, world_pos: Vector3)

var prop_id: String = ""
var chunk_key: String = ""
var prop_label: String = "Scrap Crate"
var material_id: String = "scrap"
var yield_amount: int = 15
var max_hp: float = 60.0
var hp: float = 60.0
var is_broken: bool = false

var _mesh_instance: MeshInstance3D = null
var _base_material: StandardMaterial3D = null


func _ready() -> void:
	hp = max_hp
	add_to_group("destructible_props")


func setup_visual(size: Vector3, color: Color, metallic: float = 0.2, roughness: float = 0.85, emission: Color = Color.BLACK) -> void:
	var box := BoxMesh.new()
	box.size = size
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = color
	_base_material.metallic = metallic
	_base_material.roughness = roughness
	if emission != Color.BLACK:
		_base_material.emission_enabled = true
		_base_material.emission = emission
		_base_material.emission_energy_multiplier = 1.6
	box.material = _base_material

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = box
	_mesh_instance.position.y = size.y * 0.5
	add_child(_mesh_instance)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y * 0.5
	add_child(col)


func apply_damage(amount: float, _hit_pos: Vector3 = Vector3.ZERO) -> bool:
	if is_broken or amount <= 0.0:
		return false
	hp -= amount
	if _base_material != null:
		var dmg_ratio: float = clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		_base_material.albedo_color = _base_material.albedo_color.lerp(Color(0.95, 0.95, 0.95), 0.18 * (1.0 - dmg_ratio))
	if hp <= 0.0:
		is_broken = true
		if GameState:
			GameState.add_material(material_id, yield_amount)
		broken.emit(chunk_key, prop_id, global_position)
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED
		for child in get_children():
			if child is CollisionShape3D:
				child.disabled = true
		return true
	return false
