class_name MatchManager
extends Node
## Orchestrates Extraction Run (45-min timer + expanding Aether Storm + 45s Exfil Chopper) and Endless Free-Roam.

const EXTRACTION_DURATION: float = 2700.0
const EXFIL_DEFENSE_TIME: float = 45.0

var exfil_state: String = "idle" # "idle" | "incoming" | "boarding" | "extracted"
var exfil_timer: float = 0.0
var exfil_pos: Vector3 = Vector3.ZERO
var build_manager_ref = null
var chunk_streamer_ref = null
var player_ref = null


func start_match(mode: String = "extraction") -> void:
	GameState.reset_run(mode)
	GameState.match_time_left = EXTRACTION_DURATION
	GameState.storm_active = false
	GameState.storm_radius = 120.0
	exfil_state = "idle"
	exfil_timer = 0.0
	if build_manager_ref != null:
		build_manager_ref.clear_all()
	if mode == "endless" and SaveManager:
		var saved: Dictionary = SaveManager.load_endless_deltas()
		if build_manager_ref != null and saved.has("forts") and saved["forts"] is Dictionary:
			build_manager_ref.import_chunk_deltas(saved["forts"])
		if chunk_streamer_ref != null and saved.has("chunks") and saved["chunks"] is Dictionary:
			chunk_streamer_ref.load_chunk_deltas(saved["chunks"])
	if EventBus:
		EventBus.exfil_state_changed.emit(exfil_state, 0.0)


func save_endless_state() -> void:
	if GameState.mode != "endless" or not SaveManager:
		return
	var payload := {
		"forts": build_manager_ref.export_chunk_deltas() if build_manager_ref != null else {},
		"chunks": chunk_streamer_ref.get_chunk_deltas() if chunk_streamer_ref != null else {},
	}
	SaveManager.save_endless_deltas(payload)


func tick_match(delta: float) -> void:
	if not GameState or not GameState.is_in_match:
		return

	if GameState.mode == "extraction":
		if not GameState.storm_active:
			GameState.match_time_left = maxf(0.0, GameState.match_time_left - delta)
			if GameState.match_time_left <= 0.0:
				GameState.storm_active = true
				if EventBus:
					EventBus.tip_requested.emit("storm_expanding", "Aether Storm Expanding!", "Reach a green Exfil beacon immediately before the storm engulfs the map!")
		else:
			GameState.storm_radius = minf(1150.0, GameState.storm_radius + 14.0 * delta)
			if player_ref != null and Vector2(player_ref.global_position.x, player_ref.global_position.z).length() <= GameState.storm_radius:
				player_ref.take_damage(12.0 * delta)
		if EventBus:
			EventBus.storm_updated.emit(GameState.storm_radius, GameState.match_time_left)

	if exfil_state == "incoming":
		exfil_timer = maxf(0.0, exfil_timer - delta)
		if exfil_timer <= 0.0:
			exfil_state = "boarding"
			exfil_timer = 20.0
			if EventBus:
				EventBus.tip_requested.emit("exfil_boarding", "Chopper Landed!", "Board the green Exfil beacon now (Hold □) to extract with your loot!")
		if EventBus:
			EventBus.exfil_state_changed.emit(exfil_state, exfil_timer)
	elif exfil_state == "boarding":
		exfil_timer = maxf(0.0, exfil_timer - delta)
		if player_ref != null and player_ref.global_position.distance_to(exfil_pos) <= 5.5:
			complete_exfil()
			return
		if exfil_timer <= 0.0:
			exfil_state = "idle"
		if EventBus:
			EventBus.exfil_state_changed.emit(exfil_state, exfil_timer)


func call_exfil(beacon_pos: Vector3) -> bool:
	if exfil_state != "idle":
		return false
	exfil_pos = beacon_pos
	exfil_state = "incoming"
	exfil_timer = EXFIL_DEFENSE_TIME
	if EventBus:
		EventBus.exfil_state_changed.emit(exfil_state, exfil_timer)
		EventBus.tip_requested.emit("exfil_called", "Exfil Chopper Inbound (45s)", "Hold the landing zone! Build barricades and traps to survive the exfil horde.")
	return true


func complete_exfil() -> Dictionary:
	exfil_state = "extracted"
	GameState.is_in_match = false
	save_endless_state()
	var summary: Dictionary = SaveManager.commit_exfil({
		"kills": GameState.kills_this_run,
		"contracts": GameState.contracts_completed,
	})
	if EventBus:
		EventBus.exfil_state_changed.emit(exfil_state, 0.0)
	return summary


func handle_player_death() -> Dictionary:
	GameState.is_in_match = false
	save_endless_state()
	return SaveManager.commit_death()
