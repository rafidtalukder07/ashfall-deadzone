class_name FPSController
extends CharacterBody3D
## 120fps first-person character controller tuned for PlayStation DualSense/DualShock + Touch fallback.

const BASE_SPEED: float = 6.0
const SPRINT_SPEED: float = 9.0
const TAC_SPRINT_SPEED: float = 11.2
const CROUCH_SPEED: float = 3.4
const SLIDE_SPEED: float = 13.5
const JUMP_VELOCITY: float = 5.4
const GRAVITY: float = 16.0

var hp: float = 150.0
var max_hp: float = 150.0
var armor: float = 100.0
var max_armor: float = 150.0
var armor_plates_reserve: int = 3
var lethals_count: int = 2
var tacticals_count: int = 2
var stamina: float = 100.0
var is_crouching: bool = false
var is_sliding: bool = false
var is_ads: bool = false
var is_dead: bool = false
var controls_locked: bool = false
var stealth_cloak_timer: float = 0.0
var frenzied_guard_timer: float = 0.0
var has_self_revive: bool = false
var speed_mult: float = 1.0
var explosive_immune: bool = false

var _slide_timer: float = 0.0
var _regen_delay: float = 0.0
var _camera_pivot: Node3D = null
var _camera: Camera3D = null
var _flashlight: SpotLight3D = null
var _pitch: float = 0.0
var _touch_move: Vector2 = Vector2.ZERO
var _touch_look: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("player")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)

	_camera_pivot = Node3D.new()
	_camera_pivot.name = "CameraPivot"
	_camera_pivot.position = Vector3(0.0, 1.62, 0.0)
	add_child(_camera_pivot)

	_camera = Camera3D.new()
	_camera.name = "FPSCamera"
	_camera.fov = 78.0
	_camera.far = 650.0
	_camera_pivot.add_child(_camera)

	_flashlight = SpotLight3D.new()
	_flashlight.light_energy = 2.8
	_flashlight.spot_range = 38.0
	_flashlight.spot_angle = 28.0
	_flashlight.visible = false
	_camera.add_child(_flashlight)

	if EventBus:
		EventBus.input_mode_changed.connect(_on_input_mode_changed)


func _on_input_mode_changed(_is_controller: bool) -> void:
	clear_transient_inputs()


func clear_transient_inputs() -> void:
	_touch_move = Vector2.ZERO
	_touch_look = Vector2.ZERO
	is_ads = false


func reset_for_deploy(spawn_pos: Vector3) -> void:
	max_hp = 150.0
	hp = 150.0
	max_armor = 150.0
	armor = 100.0
	armor_plates_reserve = 3
	lethals_count = 2
	tacticals_count = 2
	stamina = 100.0
	is_crouching = false
	is_sliding = false
	is_ads = false
	is_dead = false
	controls_locked = false
	stealth_cloak_timer = 0.0
	frenzied_guard_timer = 0.0
	has_self_revive = false
	speed_mult = 1.0
	explosive_immune = false
	clear_transient_inputs()
	velocity = Vector3.ZERO
	position = spawn_pos


func get_camera() -> Camera3D:
	return _camera


func set_touch_move(vec: Vector2) -> void:
	_touch_move = vec.limit_length(1.0)


func add_touch_look(delta_look: Vector2) -> void:
	_touch_look += delta_look


func toggle_flashlight() -> void:
	if _flashlight:
		_flashlight.visible = not _flashlight.visible


func apply_stick_curve(raw: Vector2, deadzone: float = 0.12, expo: float = 2.0) -> Vector2:
	var mag: float = raw.length()
	if mag <= deadzone:
		return Vector2.ZERO
	var norm_mag: float = clampf((mag - deadzone) / maxf(1.0 - deadzone, 0.001), 0.0, 1.0)
	return raw.normalized() * pow(norm_mag, expo)


func compute_aim_assist_factor(target_angle_deg: float, ads_active: bool) -> float:
	var settings: Dictionary = SaveManager.profile.get("settings", {}) if SaveManager else {}
	if not bool(settings.get("aim_assist", true)):
		return 1.0
	var cone: float = 6.5 if ads_active else 4.5
	if target_angle_deg >= cone:
		return 1.0
	var closeness: float = 1.0 - (target_angle_deg / cone)
	return lerpf(1.0, 0.42 if ads_active else 0.65, closeness)


func trigger_rumble(weak: float, strong: float, duration: float) -> void:
	var settings: Dictionary = SaveManager.profile.get("settings", {}) if SaveManager else {}
	if not bool(settings.get("rumble", true)):
		return
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		Input.start_joy_vibration(pads[0], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), duration)


func take_damage(amount: float, is_explosive: bool = false) -> void:
	if is_dead or amount <= 0.0:
		return
	if is_explosive and explosive_immune:
		return
	_regen_delay = 3.5
	var remaining: float = amount
	if armor > 0.0:
		var absorbed: float = minf(armor, remaining)
		armor -= absorbed
		remaining -= absorbed
	if remaining > 0.0:
		hp = maxf(0.0, hp - remaining)
	trigger_rumble(0.45, 0.85, 0.16)
	if EventBus:
		EventBus.player_damaged.emit(hp, armor)
	if hp <= 0.0:
		if has_self_revive:
			has_self_revive = false
			hp = max_hp * 0.6
			armor = max_armor * 0.5
			if EventBus:
				EventBus.player_damaged.emit(hp, armor)
				EventBus.tip_requested.emit("self_revive_used", "Quick Revive Triggered!", "You self-revived! Find cover and plate up immediately.")
		else:
			is_dead = true


func insert_armor_plate() -> bool:
	if armor >= max_armor or armor_plates_reserve <= 0:
		return false
	armor_plates_reserve -= 1
	armor = minf(max_armor, armor + 50.0)
	if EventBus:
		EventBus.player_damaged.emit(hp, armor)
	return true


func _physics_process(delta: float) -> void:
	if is_dead or controls_locked or not GameState or not GameState.is_in_match:
		return

	if stealth_cloak_timer > 0.0:
		stealth_cloak_timer = maxf(0.0, stealth_cloak_timer - delta)
	if frenzied_guard_timer > 0.0:
		frenzied_guard_timer = maxf(0.0, frenzied_guard_timer - delta)
	if _regen_delay > 0.0:
		_regen_delay -= delta
	elif hp < max_hp:
		hp = minf(max_hp, hp + 18.0 * delta)

	var settings: Dictionary = SaveManager.profile.get("settings", {}) if SaveManager else {}
	var deadzone: float = float(settings.get("deadzone", 0.12))
	var sens: float = float(settings.get("ads_sensitivity", 0.65)) if is_ads else float(settings.get("look_sensitivity", 1.0))
	var raw_look := Vector2(
		Input.get_action_strength("look_right") - Input.get_action_strength("look_left"),
		Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
	)
	var look_vec: Vector2 = apply_stick_curve(raw_look, deadzone, 1.8) * 3.1 * sens * delta + _touch_look * 0.004 * sens
	_touch_look = Vector2.ZERO
	if bool(settings.get("invert_y", false)):
		look_vec.y = -look_vec.y
	rotate_y(-look_vec.x)
	_pitch = clampf(_pitch - look_vec.y, deg_to_rad(-84.0), deg_to_rad(84.0))
	if _camera_pivot:
		_camera_pivot.rotation.x = _pitch

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
		is_sliding = false

	var raw_move := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	)
	if raw_move.length() < deadzone and _touch_move.length() > 0.05:
		raw_move = _touch_move
	var move_input: Vector2 = apply_stick_curve(raw_move, deadzone, 1.3)
	var move_dir: Vector3 = (transform.basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()

	var sprinting: bool = Input.is_action_pressed("sprint") and move_input.y < -0.25 and not is_ads and stamina > 5.0
	if Input.is_action_just_pressed("crouch"):
		if sprinting and is_on_floor() and not is_sliding:
			is_sliding = true
			_slide_timer = 0.55
		else:
			is_crouching = not is_crouching

	var target_speed: float = BASE_SPEED
	if is_sliding:
		_slide_timer -= delta
		target_speed = SLIDE_SPEED
		if _slide_timer <= 0.0:
			is_sliding = false
	elif sprinting:
		target_speed = TAC_SPRINT_SPEED if stamina > 40.0 else SPRINT_SPEED
		stamina = maxf(0.0, stamina - 16.0 * delta)
	else:
		stamina = minf(100.0, stamina + 24.0 * delta)
		if is_crouching:
			target_speed = CROUCH_SPEED
	target_speed *= speed_mult

	if _camera_pivot:
		var target_y: float = 1.05 if (is_crouching or is_sliding) else 1.62
		_camera_pivot.position.y = lerpf(_camera_pivot.position.y, target_y, clampf(14.0 * delta, 0.0, 1.0))

	velocity.x = lerpf(velocity.x, move_dir.x * target_speed, clampf(12.0 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, move_dir.z * target_speed, clampf(12.0 * delta, 0.0, 1.0))
	move_and_slide()
	# Clamp player within world perimeter so they can never fall into the void
	global_position.x = clampf(global_position.x, -795.0, 795.0)
	global_position.z = clampf(global_position.z, -795.0, 795.0)
