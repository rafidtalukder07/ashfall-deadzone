class_name MatchManager
extends Node
## Orchestrates Extraction Run (45-min timer + expanding Aether Storm + 45s Exfil Chopper) and Endless Free-Roam.

const EXTRACTION_DURATION: float = 2700.0
const EXFIL_DEFENSE_TIME: float = 45.0

var exfil_state: String = "idle" # "idle" | "incoming" | "boarding" | "extracted"
var exfil_timer: float = 0.0
var exfil_pos: Vector3 = Vector3.ZERO
var build_manager_ref = null


func start_match(mode: String = "extraction") -> void:
	GameState.reset_run(mode)
	GameState.match_time_left = EXTRACTION_DURATION
	GameState.storm_active = false
	GameState.storm_radius = 120.0
	exfil_state = "idle"
	exfil_timer = 0.0
	if mode == "endless" and build_manager_ref != null and SaveManager:
		build_manager_ref.import_chunk_deltas(SaveManager.load_endless_deltas())
	if EventBus:
		EventBus.exfil_state_changed.emit(exfil_state, 0.0)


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
		if EventBus:
			EventBus.storm_updated.emit(GameState.storm_radius, GameState.match_time_left)

	if exfil_state == "incoming":
		exfil_timer = maxf(0.0, exfil_timer - delta)
		if exfil_timer <= 0.0:
			exfil_state = "boarding"
			exfil_timer = 20.0
		if EventBus:
			EventBus.exfil_state_changed.emit(exfil_state, exfil_timer)
	elif exfil_state == "boarding":
		exfil_timer = maxf(0.0, exfil_timer - delta)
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
	if GameState.mode == "endless" and build_manager_ref != null and SaveManager:
		SaveManager.save_endless_deltas(build_manager_ref.export_chunk_deltas())
	var summary: Dictionary = SaveManager.commit_exfil({
		"kills": GameState.kills_this_run,
		"contracts": GameState.contracts_completed,
	})
	if EventBus:
		EventBus.exfil_state_changed.emit(exfil_state, 0.0)
	return summary


func handle_player_death() -> Dictionary:
	GameState.is_in_match = false
	if GameState.mode == "endless" and build_manager_ref != null and SaveManager:
		SaveManager.save_endless_deltas(build_manager_ref.export_chunk_deltas())
	return SaveManager.commit_death()
