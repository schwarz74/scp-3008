class_name PauseMenu
extends Control
## In-game Pause Menu: Resume, Save Game, Settings (4-tab), Save & Main Menu, Quit.

signal open_settings_requested()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build_ui()
	visible = false


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 390)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var sub_lbl := Label.new()
	sub_lbl.text = "SCP-3008  //  SESSION PAUSED"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 11)
	sub_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	vb.add_child(sub_lbl)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	vb.add_child(title)

	vb.add_child(UITheme.make_divider())

	var resume_b := _btn("Resume Game")
	UITheme.apply_primary_button(resume_b)
	resume_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		GameManager.set_paused(false)
	)
	vb.add_child(resume_b)

	var save_b := _btn("Save Game")
	save_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		GameManager.save_active_game()
	)
	vb.add_child(save_b)

	var set_b := _btn("Settings")
	set_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		open_settings_requested.emit()
	)
	vb.add_child(set_b)

	var menu_b := _btn("Save & Return to Main Menu")
	menu_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		visible = false
		GameManager.return_to_main_menu(true)
	)
	vb.add_child(menu_b)

	var quit_b := _btn("Save & Quit")
	UITheme.apply_danger_button(quit_b)
	quit_b.pressed.connect(func() -> void:
		GameManager.save_active_game()
		get_tree().quit()
	)
	vb.add_child(quit_b)


func _btn(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 42)
	return b
