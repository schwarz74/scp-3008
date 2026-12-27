class_name EndScreenUI
extends Control
## Game Over & Escape Victory screen with run telemetry summary.

var _title_lbl: Label
var _body_lbl: Label
var _reload_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build_ui()
	visible = false

	GameEvents.player_died.connect(_show_game_over)
	GameEvents.player_escaped.connect(_show_victory)


func _show_game_over(reason: String) -> void:
	_title_lbl.text = "YOU DID NOT EXIT THE BUILDING"
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_DANGER)
	_body_lbl.text = "%s\n\nAnother lost customer joins the endless aisles of SCP-3008." % reason
	_reload_btn.visible = not str(GameManager.active_save_data.get("save_id", "")).is_empty()
	visible = true


func _show_victory(stats: Dictionary) -> void:
	_title_lbl.text = "ESCAPED SCP-3008!"
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS)
	var mins := int(float(stats.get("playtime_seconds", 0.0)) / 60.0)
	var secs := int(fmod(float(stats.get("playtime_seconds", 0.0)), 60.0))
	_body_lbl.text = "You breached the Sealed Fire Exit, survived the Store Closing holdout, and stepped back into real daylight!\n\nWorld: %s\nDays Survived: %d\nTime Elapsed: %d:%02d\nFurniture Scavenged: %d\nItems Crafted: %d\nFortifications Built: %d\nSCP-3008-2 Staff Defeated: %d" % [
		str(stats.get("world_name", "SCP-3008")),
		int(stats.get("days_survived", 1)),
		mins, secs,
		int(stats.get("resources_harvested", 0)),
		int(stats.get("items_crafted", 0)),
		int(stats.get("structures_built", 0)),
		int(stats.get("staff_defeated", 0)),
	]
	_reload_btn.visible = false
	visible = true


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.86)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 380)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 28)
	vb.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_body_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	_reload_btn = Button.new()
	_reload_btn.text = "Load Last Save"
	_reload_btn.custom_minimum_size = Vector2(190, 44)
	UITheme.apply_primary_button(_reload_btn)
	_reload_btn.pressed.connect(func() -> void:
		visible = false
		var sid := str(GameManager.active_save_data.get("save_id", ""))
		if not sid.is_empty():
			GameManager.load_existing_game(sid)
	)
	btn_row.add_child(_reload_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Return to Main Menu"
	menu_btn.custom_minimum_size = Vector2(210, 44)
	menu_btn.pressed.connect(func() -> void:
		visible = false
		GameManager.return_to_main_menu(false)
	)
	btn_row.add_child(menu_btn)
