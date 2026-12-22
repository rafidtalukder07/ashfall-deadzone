extends Node


func _expect(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		ctx["failed"] = true
		ctx["messages"].append(msg)


func test_pack_manager_handles_corrupt_manifest_and_verifies_sha256(ctx: Dictionary) -> void:
	var pm = get_node_or_null("/root/PackManager")
	_expect(ctx, pm != null, "PackManager autoload missing")
	if pm == null:
		return
	var bad: Array[Dictionary] = pm.parse_manifest("{not_valid_json")
	_expect(ctx, bad.is_empty(), "Corrupt manifest must return empty array cleanly")

	var valid_json := '{"packs":[{"id":"hd_textures","url":"https://example.com/a.pck","sha256":"abc","size_bytes":1024}]}'
	var parsed: Array[Dictionary] = pm.parse_manifest(valid_json)
	_expect(ctx, parsed.size() == 1 and parsed[0]["id"] == "hd_textures", "Valid manifest should parse pack entry")

	var tmp_path := "user://packs/test_sha.bin"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://packs"))
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	f.store_string("ashfall")
	f.close()
	var true_hash: String = FileAccess.get_sha256(tmp_path)
	_expect(ctx, pm.verify_sha256(tmp_path, true_hash) == true, "Matching SHA-256 must pass")
	_expect(ctx, pm.verify_sha256(tmp_path, "0000deadbeef") == false, "Mismatched SHA-256 must fail")


func test_main_scene_boots_and_wires_all_managers(ctx: Dictionary) -> void:
	var packed = load("res://scenes/main.tscn")
	_expect(ctx, packed != null, "scenes/main.tscn missing")
	if packed == null:
		return
	var inst = packed.instantiate()
	add_child(inst)
	_expect(ctx, inst.get_node_or_null("ChunkStreamer") != null, "ChunkStreamer missing")
	_expect(ctx, inst.get_node_or_null("FPSController") != null, "FPSController missing")
	_expect(ctx, inst.get_node_or_null("BuildGridManager") != null, "BuildGridManager missing")
	_expect(ctx, inst.get_node_or_null("ZombiePool") != null, "ZombiePool missing")
	_expect(ctx, inst.get_node_or_null("ContractManager") != null, "ContractManager missing")
	_expect(ctx, inst.get_node_or_null("AbilityManager") != null, "AbilityManager missing")
	_expect(ctx, inst.get_node_or_null("MatchManager") != null, "MatchManager missing")
	_expect(ctx, inst.get_node_or_null("HUDController") != null, "HUDController missing")
	_expect(ctx, inst.get_node_or_null("MenuController") != null, "MenuController missing")
	_expect(ctx, inst.get_node_or_null("TipsManager") != null, "TipsManager missing")
	inst.queue_free()
