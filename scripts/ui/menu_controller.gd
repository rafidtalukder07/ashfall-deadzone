class_name MenuController
extends CanvasLayer
## 100% PlayStation-controller-navigable menus: Main Menu, Loadout/Stash & Material-Bank Crafting,
## Tactical Full Map, Pause & Settings, Content Packs, and Controls & Survival Guide.

const TipsManager = preload("res://scripts/ui/tips_manager.gd")
const CraftCatalog = preload("res://scripts/data/craft_catalog.gd")
const WeaponCatalog = preload("res://scripts/data/weapon_catalog.gd")
const WorldConfig = preload("res://scripts/world/world_config.gd")

signal deploy_requested(mode: String)
signal resume_requested()
signal quit_to_menu_requested()
signal check_packs_requested()
signal download_pack_requested(pack_meta: Dictionary)

var _container: PanelContainer
var _content_box: VBoxContainer


func _ready() -> void:
	layer = 10
	var bg := Control.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_container = PanelContainer.new()
	_container.set_anchors_preset(Control.PRESET_CENTER)
	_container.position = Vector2(-430, -290)
	_container.custom_minimum_size = Vector2(860, 580)
	bg.add_child(_container)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_container.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content_box)


func _clear_and_header(title_text: String, subtitle: String = "") -> void:
	visible = true
	for c in _content_box.get_children():
		_content_box.remove_child(c)
		c.queue_free()
	var title := Label.new()
	title.text = title_text
	_content_box.add_child(title)
	if subtitle != "":
		var sub := Label.new()
		sub.text = subtitle
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content_box.add_child(sub)


func _focus_first_button() -> void:
	for c in _content_box.get_children():
		if c is Button:
			c.grab_focus()
			return


func close_menus() -> void:
	visible = false


func open_main_menu() -> void:
	var rank: int = int(SaveManager.profile.get("rank", 1)) if SaveManager else 1
	_clear_and_header("ASHFALL: DEADZONE (v0.1 — 120FPS Metal)", "Rank %d | DualSense / DualShock Ready | Tip: %s" % [rank, TipsManager.LOADING_TIPS[0]])
	_add_btn("Deploy — Extraction Run (45 Min + Storm)", func(): deploy_requested.emit("extraction"))
	_add_btn("Deploy — Endless Free-Roam (Persistent Mega-Forts)", func(): deploy_requested.emit("endless"))
	_add_btn("Loadout, Stash & Schematic Crafting", open_loadout_stash)
	_add_btn("Controls & Survival Guide", open_survival_guide)
	_add_btn("Content Packs & Offline Updates (.pck)", func():
		open_content_packs([], "Checking GitHub Releases for optional .pck packs...")
		check_packs_requested.emit()
	)
	_focus_first_button()


func open_loadout_stash() -> void:
	var bank: Dictionary = SaveManager.profile.get("material_bank", {}) if SaveManager else {}
	var insured: Array = SaveManager.profile.get("insured_slots", ["m4_carbine", "pistol_9mm"]) if SaveManager else []
	var stash: Array = SaveManager.profile.get("stash", []) if SaveManager else []
	var unlocked_weapons: Array = SaveManager.profile.get("unlocked_weapons", ["m4_carbine", "pistol_9mm"]) if SaveManager else []
	_clear_and_header("LOADOUT, STASH & MATERIAL BANK CRAFTING", "Primary: %s | Secondary: %s | Stash Items: %d\nMaterial Bank: %s" % [str(insured[0]), str(insured[1]), stash.size(), str(bank)])

	_add_btn("Cycle Insured Primary Weapon (%s)" % WeaponCatalog.WEAPONS.get(str(insured[0]), {}).get("name", str(insured[0])), func():
		if SaveManager and not unlocked_weapons.is_empty():
			var idx: int = unlocked_weapons.find(insured[0])
			insured[0] = unlocked_weapons[(idx + 1) % unlocked_weapons.size()]
			SaveManager.save_profile()
			open_loadout_stash()
	)
	_add_btn("Cycle Insured Secondary Weapon (%s)" % WeaponCatalog.WEAPONS.get(str(insured[1]), {}).get("name", str(insured[1])), func():
		if SaveManager and not unlocked_weapons.is_empty():
			var idx: int = unlocked_weapons.find(insured[1])
			insured[1] = unlocked_weapons[(idx + 1) % unlocked_weapons.size()]
			SaveManager.save_profile()
			open_loadout_stash()
	)

	var unlocked_schems: Array = SaveManager.profile.get("unlocked_schematics", []) if SaveManager else []
	for schem_id in CraftCatalog.SCHEMATICS.keys():
		var s: Dictionary = CraftCatalog.SCHEMATICS[schem_id]
		var unlocked: bool = unlocked_schems is Array and unlocked_schems.has(schem_id)
		var label := "Craft %s (%s) — %s" % [s["name"], "UNLOCKED" if unlocked else "LOCKED", str(s["cost"])]
		_add_btn(label, func():
			if SaveManager and SaveManager.craft_schematic(schem_id):
				open_loadout_stash()
		)
	_add_btn("Back to Main Menu", open_main_menu)
	_focus_first_button()


func open_content_packs(packs: Array, status_msg: String = "") -> void:
	var installed: Array = PackManager.list_installed_packs() if PackManager else []
	_clear_and_header("CONTENT PACKS & OFFLINE UPDATES (.pck)", "Installed offline packs: %d\n%s" % [installed.size(), status_msg])
	if packs.is_empty():
		var lbl := Label.new()
		lbl.text = "No optional expansion packs published yet for v0.1.0 — core game is 100% playable offline!"
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content_box.add_child(lbl)
	else:
		for p in packs:
			var pid: String = str(p.get("id", "pack"))
			var mb: float = float(p.get("size_bytes", 0)) / 1048576.0
			_add_btn("Download %s (%.1f MB)" % [pid, mb], func(): download_pack_requested.emit(p))
	_add_btn("Back to Main Menu", open_main_menu)
	_focus_first_button()


func open_tactical_map() -> void:
	var poi_lines: Array[String] = []
	for poi in WorldConfig.POIS:
		poi_lines.append("• Zone %d — %s (%d, %d)" % [int(poi["zone"]), poi["name"], int(poi["center"].x), int(poi["center"].y)])
	_clear_and_header("TACTICAL OPEN-WORLD MAP (1.6 km × 1.6 km)", "\n".join(poi_lines))
	_add_btn("Resume Deployment", func():
		close_menus()
		resume_requested.emit()
	)
	_focus_first_button()


func open_pause_menu() -> void:
	_clear_and_header("PAUSED — ASHFALL: DEADZONE", "Use Left Stick / D-Pad and ✕ to navigate")
	_add_btn("Resume", func():
		close_menus()
		resume_requested.emit()
	)
	_add_btn("Tactical Map", open_tactical_map)
	_add_btn("Controls & Survival Guide", open_survival_guide)
	_add_btn("Return to Main Menu", func(): quit_to_menu_requested.emit())
	_focus_first_button()


func open_survival_guide() -> void:
	_clear_and_header("CONTROLS & SURVIVAL GUIDE")
	for sec in TipsManager.GUIDE_SECTIONS.keys():
		var h := Label.new()
		h.text = "\n[%s]\n%s" % [sec, TipsManager.GUIDE_SECTIONS[sec]]
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content_box.add_child(h)
	_add_btn("Back", func():
		if GameState and GameState.is_in_match:
			open_pause_menu()
		else:
			open_main_menu()
	)
	_focus_first_button()


func _add_btn(label: String, callback: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(callback)
	_content_box.add_child(b)
