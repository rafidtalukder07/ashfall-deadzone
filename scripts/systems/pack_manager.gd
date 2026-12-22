extends Node
## Offline-first .pck Asset Pack Manager: downloads optional packs from GitHub Releases into user://packs/,
## verifies SHA-256, and mounts installed packs offline at boot via ProjectSettings.load_resource_pack().

const PACKS_DIR: String = "user://packs"
const DEFAULT_MANIFEST_URL: String = "https://github.com/rafidtalukder07/ashfall-deadzone/releases/latest/download/manifest.json"

signal manifest_loaded(packs: Array)
signal pack_downloaded(pack_id: String, ok: bool)

var available_packs: Array[Dictionary] = []
var _http: HTTPRequest = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PACKS_DIR))
	mount_installed_packs()


func parse_manifest(json_text: String) -> Array[Dictionary]:
	var parsed = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var raw_packs = parsed.get("packs", [])
	if not (raw_packs is Array):
		return []
	var out: Array[Dictionary] = []
	for item in raw_packs:
		if typeof(item) == TYPE_DICTIONARY and item.has("id") and item.has("url"):
			out.append(item)
	return out


func verify_sha256(file_path: String, expected_hex: String) -> bool:
	if not FileAccess.file_exists(file_path) or expected_hex.is_empty():
		return false
	var actual: String = FileAccess.get_sha256(file_path)
	return actual.to_lower() == expected_hex.to_lower()


func list_installed_packs() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(PACKS_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".pck"):
			out.append(PACKS_DIR + "/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func mount_installed_packs() -> int:
	var mounted: int = 0
	for pck_path in list_installed_packs():
		if ProjectSettings.load_resource_pack(pck_path, true):
			mounted += 1
	return mounted


func fetch_manifest_async(url: String = DEFAULT_MANIFEST_URL) -> void:
	if _http == null:
		_http = HTTPRequest.new()
		add_child(_http)
	if _http.request_completed.is_connected(_on_manifest_completed):
		_http.request_completed.disconnect(_on_manifest_completed)
	_http.request_completed.connect(_on_manifest_completed, CONNECT_ONE_SHOT)
	var err := _http.request(url)
	if err != OK:
		manifest_loaded.emit([])


func _on_manifest_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		manifest_loaded.emit([])
		return
	available_packs = parse_manifest(body.get_string_from_utf8())
	manifest_loaded.emit(available_packs)


func download_pack_async(pack_meta: Dictionary) -> void:
	var pack_id: String = str(pack_meta.get("id", ""))
	var url: String = str(pack_meta.get("url", ""))
	var sha: String = str(pack_meta.get("sha256", ""))
	if pack_id == "" or url == "":
		pack_downloaded.emit(pack_id, false)
		return
	var dest := "%s/%s.pck" % [PACKS_DIR, pack_id]
	var dl := HTTPRequest.new()
	dl.download_file = dest
	add_child(dl)
	dl.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray):
		var ok: bool = (result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300)
		if ok and sha != "" and not verify_sha256(dest, sha):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dest))
			ok = false
		if ok:
			ProjectSettings.load_resource_pack(dest, true)
		pack_downloaded.emit(pack_id, ok)
		dl.queue_free()
	, CONNECT_ONE_SHOT)
	var err := dl.request(url)
	if err != OK:
		dl.queue_free()
		pack_downloaded.emit(pack_id, false)
