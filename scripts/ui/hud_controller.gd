class_name HUDController
extends CanvasLayer
## Tactical 120fps FPS HUD with full PlayStation DualSense & complete Touch Fallback controls.

const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")

signal touch_action_pressed(action_name: String)
signal touch_move_changed(vec: Vector2)
signal craft_recipe_selected(recipe_id: String)

var _hp_label: Label
var _weapon_label: Label
var _essence_label: Label
var _materials_label: Label
var _zone_label: Label
var _contract_label: Label
var _prompt_label: Label
var _build_bar: PanelContainer
var _build_label: Label
var _craft_panel: PanelContainer
var _tip_panel: PanelContainer
var _tip_title: Label
var _tip_body: Label
var _tip_timer: float = 0.0
var _touch_layer: Control
var _crosshair: Label


func _ready() -> void:
	layer = 5
	_build_ui()
	if EventBus:
		EventBus.essence_changed.connect(_on_essence_changed)
		EventBus.materials_changed.connect(_on_materials_changed)
		EventBus.zone_changed.connect(_on_zone_changed)
		EventBus.weapon_updated.connect(_on_weapon_updated)
		EventBus.player_damaged.connect(_on_player_damaged)
		EventBus.contract_updated.connect(_on_contract_updated)
		EventBus.tip_requested.connect(_on_tip_requested)
		EventBus.input_mode_changed.connect(_on_input_mode_changed)
		EventBus.build_mode_changed.connect(_on_build_mode_changed)
		EventBus.exfil_state_changed.connect(_on_exfil_changed)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_crosshair = Label.new()
	_crosshair.text = "+"
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	root.add_child(_crosshair)

	var top_left := VBoxContainer.new()
	top_left.position = Vector2(56, 24)
	root.add_child(top_left)
	_zone_label = Label.new()
	_zone_label.text = "ZONE I — Outskirts Suburbs"
	top_left.add_child(_zone_label)
	_contract_label = Label.new()
	_contract_label.text = "No Active Contract — Find a green Radio Terminal"
	top_left.add_child(_contract_label)

	var top_right := VBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.position = Vector2(-390, 24)
	root.add_child(top_right)
	_essence_label = Label.new()
	_essence_label.text = "ESSENCE: 500"
	top_right.add_child(_essence_label)
	_materials_label = Label.new()
	_materials_label.text = "T:0  S:0  M:0  E:0  A:0"
	top_right.add_child(_materials_label)

	_hp_label = Label.new()
	_hp_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hp_label.position = Vector2(56, -74)
	_hp_label.text = "HP: 150 | ARMOR: 100"
	root.add_child(_hp_label)

	_weapon_label = Label.new()
	_weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_weapon_label.position = Vector2(-380, -74)
	_weapon_label.text = "M4A1 Tactical [Common]  30 / 240"
	root.add_child(_weapon_label)

	_prompt_label = Label.new()
	_prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_label.position = Vector2(-260, -140)
	_prompt_label.custom_minimum_size = Vector2(520, 32)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt_label)

	_build_bar = PanelContainer.new()
	_build_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_bar.position = Vector2(-360, -195)
	_build_bar.custom_minimum_size = Vector2(720, 44)
	_build_bar.visible = false
	_build_label = Label.new()
	_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_label.text = "BUILD MODE | R2: Place | R1: Cycle | L1: Place Trap | Hold □: Upgrade | D-Pad Up: Exit"
	_build_bar.add_child(_build_label)
	root.add_child(_build_bar)

	_craft_panel = PanelContainer.new()
	_craft_panel.set_anchors_preset(Control.PRESET_CENTER)
	_craft_panel.position = Vector2(-200, -140)
	_craft_panel.custom_minimum_size = Vector2(400, 260)
	_craft_panel.visible = false
	var craft_box := VBoxContainer.new()
	var craft_hdr := Label.new()
	craft_hdr.text = "FIELD CRAFTING (✕ to Craft, D-Pad Right to Close)"
	craft_box.add_child(craft_hdr)
	for rec_id in CraftCatalog.FIELD_RECIPES.keys():
		var rec: Dictionary = CraftCatalog.FIELD_RECIPES[rec_id]
		var btn := Button.new()
		btn.text = "%s — %s" % [rec["name"], str(rec["cost"])]
		btn.pressed.connect(func(): craft_recipe_selected.emit(rec_id))
		craft_box.add_child(btn)
	_craft_panel.add_child(craft_box)
	root.add_child(_craft_panel)

	_tip_panel = PanelContainer.new()
	_tip_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_tip_panel.position = Vector2(-280, 76)
	_tip_panel.custom_minimum_size = Vector2(560, 84)
	_tip_panel.visible = false
	var tbox := VBoxContainer.new()
	_tip_title = Label.new()
	_tip_body = Label.new()
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tbox.add_child(_tip_title)
	tbox.add_child(_tip_body)
	_tip_panel.add_child(tbox)
	root.add_child(_tip_panel)

	# Full Playable Touch Fallback Overlay (auto-hidden when PlayStation controller active)
	_touch_layer = Control.new()
	_touch_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_layer.visible = Input.get_connected_joypads().is_empty()
	# Left-side directional touch pad
	_add_touch_move_btn(_touch_layer, "▲", Vector2(0, -1), Vector2(110, -250))
	_add_touch_move_btn(_touch_layer, "▼", Vector2(0, 1), Vector2(110, -140))
	_add_touch_move_btn(_touch_layer, "◀", Vector2(-1, 0), Vector2(40, -195))
	_add_touch_move_btn(_touch_layer, "▶", Vector2(1, 0), Vector2(180, -195))
	# Right-side combat, interaction, building & menu buttons
	_add_touch_btn(_touch_layer, "FIRE", "fire", Vector2(-120, -200))
	_add_touch_btn(_touch_layer, "ADS", "ads", Vector2(-220, -200))
	_add_touch_btn(_touch_layer, "INTERACT", "interact", Vector2(-320, -200))
	_add_touch_btn(_touch_layer, "RELOAD", "reload", Vector2(-120, -270))
	_add_touch_btn(_touch_layer, "PLATE", "plate_up", Vector2(-220, -270))
	_add_touch_btn(_touch_layer, "SWAP", "swap_weapon", Vector2(-320, -270))
	_add_touch_btn(_touch_layer, "BUILD", "build_mode", Vector2(-120, -340))
	_add_touch_btn(_touch_layer, "CRAFT", "craft_wheel", Vector2(-220, -340))
	_add_touch_btn(_touch_layer, "HARVEST", "melee", Vector2(-320, -340))
	_add_touch_btn(_touch_layer, "PAUSE", "pause", Vector2(-120, -410))
	root.add_child(_touch_layer)


func _add_touch_move_btn(parent: Control, label: String, dir: Vector2, offset: Vector2) -> void:
	var btn := Button.new()
	btn.text = label
	btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn.position = offset
	btn.custom_minimum_size = Vector2(60, 52)
	btn.button_down.connect(func(): touch_move_changed.emit(dir))
	btn.button_up.connect(func(): touch_move_changed.emit(Vector2.ZERO))
	parent.add_child(btn)


func _add_touch_btn(parent: Control, label: String, action_name: String, offset: Vector2) -> void:
	var btn := Button.new()
	btn.text = label
	btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = offset
	btn.custom_minimum_size = Vector2(88, 52)
	btn.pressed.connect(func(): touch_action_pressed.emit(action_name))
	parent.add_child(btn)


func _process(delta: float) -> void:
	if _tip_timer > 0.0:
		_tip_timer -= delta
		if _tip_timer <= 0.0 and _tip_panel:
			_tip_panel.visible = false


func set_interaction_prompt(text: String) -> void:
	if _prompt_label:
		_prompt_label.text = text


func toggle_build_bar(active: bool) -> void:
	if _build_bar:
		_build_bar.visible = active


func toggle_craft_radial(active: bool) -> void:
	if _craft_panel:
		_craft_panel.visible = active
		if active:
			for child in _craft_panel.get_child(0).get_children():
				if child is Button:
					child.grab_focus()
					break


func show_tip_card(title: String, body: String) -> void:
	if _tip_panel == null:
		return
	_tip_title.text = "TIP: " + title
	_tip_body.text = body
	_tip_panel.visible = true
	_tip_timer = 7.5


func _on_essence_changed(new_amount: int) -> void:
	if _essence_label:
		_essence_label.text = "ESSENCE: %d" % new_amount


func _on_materials_changed(mats: Dictionary) -> void:
	if _materials_label:
		_materials_label.text = "T:%d  S:%d  M:%d  E:%d  A:%d" % [
			int(mats.get("timber", 0)), int(mats.get("scrap", 0)),
			int(mats.get("masonry", 0)), int(mats.get("electronics", 0)), int(mats.get("aether", 0))
		]


func _on_zone_changed(zone_tier: int, poi_name: String) -> void:
	if _zone_label:
		_zone_label.text = "ZONE %s — %s" % [["I", "II", "III"][clampi(zone_tier - 1, 0, 2)], poi_name]


func _on_weapon_updated(w: Dictionary) -> void:
	if _weapon_label and not w.is_empty():
		var rname: String = WeaponCatalog.RARITY_NAMES[clampi(int(w.get("rarity", 0)), 0, 4)]
		var pap: String = (" PaP %d" % int(w["pap_tier"])) if int(w.get("pap_tier", 0)) > 0 else ""
		var mod: String = (" [%s]" % str(w["ammo_mod"]).to_upper()) if str(w.get("ammo_mod", "")) != "" else ""
		_weapon_label.text = "%s [%s%s]%s  %d / %d" % [w["name"], rname, pap, mod, int(w["mag"]), int(w["reserve"])]


func _on_player_damaged(hp: float, armor: float) -> void:
	if _hp_label:
		_hp_label.text = "HP: %d | ARMOR: %d" % [int(round(hp)), int(round(armor))]


func _on_contract_updated(state: Dictionary) -> void:
	if _contract_label == null:
		return
	if state.is_empty():
		_contract_label.text = "No Active Contract — Find a green Radio Terminal"
	else:
		_contract_label.text = "CONTRACT: %s (%d%%)" % [state["name"], int(state["progress"])]


func _on_tip_requested(_tip_id: String, title: String, body: String) -> void:
	show_tip_card(title, body)


func _on_input_mode_changed(is_controller: bool) -> void:
	if _touch_layer:
		_touch_layer.visible = not is_controller


func _on_build_mode_changed(active: bool, piece_type: String, material_tier: int) -> void:
	toggle_build_bar(active)
	if _build_label and active:
		var tname: String = CraftCatalog.FORT_TIERS[clampi(material_tier, 0, 2)]["name"]
		_build_label.text = "BUILD MODE [%s | %s]  R2: Place | R1: Cycle | L1: Trap | Hold □: Upgrade | D-Pad Up: Exit" % [piece_type, tname]


func _on_exfil_changed(state: String, time_left: float) -> void:
	if _contract_label and state in ["incoming", "boarding"]:
		_contract_label.text = "EXFIL CHOPPER (%s): %ds" % [state.to_upper(), int(ceil(time_left))]
