extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var dir := DirAccess.open("res://tests")
	if dir == null:
		push_error("Could not open res://tests")
		quit(1)
		return

	var files: Array[String] = []
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.begins_with("test_") and name.ends_with(".gd"):
			files.append(name)
		name = dir.get_next()
	dir.list_dir_end()
	files.sort()

	for file_name in files:
		var path := "res://tests/" + file_name
		var script := load(path)
		if script == null:
			_record_fail(file_name, "Failed to load script: " + path)
			continue
		var suite = script.new()
		if suite is Node:
			root.add_child(suite)
		var methods: Array[Dictionary] = script.get_script_method_list()
		for m in methods:
			var m_name: String = m.get("name", "")
			if m_name.begins_with("test_"):
				var ctx := {"failed": false, "messages": []}
				suite.call(m_name, ctx)
				if ctx["failed"]:
					_record_fail("%s::%s" % [file_name, m_name], "; ".join(ctx["messages"]))
				else:
					_passed += 1
					print("  PASS  %s::%s" % [file_name, m_name])
		if suite is Node:
			suite.queue_free()

	print("\n=== TEST SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			print("  FAIL  " + f)
		quit(1)
	else:
		quit(0)


func _record_fail(label: String, msg: String) -> void:
	_failed += 1
	_failures.append("%s -> %s" % [label, msg])
	print("  FAIL  %s -> %s" % [label, msg])
