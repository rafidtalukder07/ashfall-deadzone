class_name InputDeviceTracker
extends Node
## Auto-detects PlayStation DualSense/DualShock controllers vs. Touch input and formats button prompts.

const PS_PROMPTS: Dictionary = {
	"fire": "R2",
	"ads": "L2",
	"reload": "□",
	"interact": "□",
	"jump": "✕",
	"crouch": "○",
	"swap_weapon": "△",
	"plate_up": "Hold △",
	"sprint": "L3",
	"melee": "R3",
	"tactical": "L1",
	"lethal": "R1",
	"ability": "L1 + R1",
	"build_mode": "D-Pad Up",
	"craft_wheel": "D-Pad Right",
	"flashlight": "D-Pad Down",
	"ammo_cycle": "D-Pad Left",
	"tactical_map": "Touchpad",
	"pause": "Options",
}

const TOUCH_PROMPTS: Dictionary = {
	"fire": "Tap Fire",
	"ads": "Tap ADS",
	"reload": "Tap Reload",
	"interact": "Tap Interact",
	"jump": "Tap Jump",
	"crouch": "Tap Crouch/Slide",
	"swap_weapon": "Tap Swap",
	"plate_up": "Tap Plate",
	"sprint": "Auto-Sprint",
	"melee": "Tap Harvest/Melee",
	"tactical": "Tap Tactical",
	"lethal": "Tap Lethal",
	"ability": "Tap Ability",
	"build_mode": "Tap Build",
	"craft_wheel": "Tap Craft",
	"flashlight": "Tap Light",
	"ammo_cycle": "Tap Ammo",
	"tactical_map": "Tap Map",
	"pause": "Tap Menu",
}

var is_controller_active: bool = false


func _ready() -> void:
	is_controller_active = Input.get_connected_joypads().size() > 0
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	set_controller_active(Input.get_connected_joypads().size() > 0)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25):
		set_controller_active(true)
	elif event is InputEventScreenTouch:
		set_controller_active(false)


func set_controller_active(active: bool) -> void:
	if is_controller_active == active:
		return
	is_controller_active = active
	if EventBus:
		EventBus.input_mode_changed.emit(is_controller_active)


func get_prompt(action: String) -> String:
	if is_controller_active:
		return str(PS_PROMPTS.get(action, action))
	return str(TOUCH_PROMPTS.get(action, "Tap " + action))
