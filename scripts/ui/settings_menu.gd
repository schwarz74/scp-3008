class_name SettingsMenu
extends Control
## 4-Tab Settings Menu:
##   1. Audio (Master, Music, FX separate volume sliders)
##   2. Video (Fullscreen / Windowed / Borderless Windowed + Resolution dropdown + VSync + Quality + Brightness)
##   3. Gameplay (FOV, Mouse Sensitivity, Invert Y, Head Bob, Difficulty, Day Cycle, Holdout Duration, Subtitles, Noise Meter)
##   4. Controls (Interactive keybind remapping with predefined defaults + Restore Defaults button)

signal closed()

var _tabs: TabContainer
var _listening_action: String = ""
var _keybind_buttons: Dictionary = {} # action_name -> Button
var _status_label: Label

# Audio controls
var _master_slider: HSlider
var _master_val: Label
var _music_slider: HSlider
var _music_val: Label
var _fx_slider: HSlider
var _fx_val: Label

# Video controls
var _display_mode_opt: OptionButton
var _resolution_opt: OptionButton
var _vsync_chk: CheckBox
var _shadow_opt: OptionButton
var _brightness_slider: HSlider
var _brightness_val: Label

# Gameplay controls
var _fov_slider: HSlider
var _fov_val: Label
var _sens_slider: HSlider
var _sens_val: Label
var _invert_y_chk: CheckBox
var _head_bob_chk: CheckBox
var _difficulty_opt: OptionButton
var _cycle_slider: HSlider
var _cycle_val: Label
var _holdout_slider: HSlider
var _holdout_val: Label
var _subtitles_chk: CheckBox
var _noise_meter_chk: CheckBox


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build_ui()
	sync_from_settings()
	visible = false


func open_settings() -> void:
	_listening_action = ""
	sync_from_settings()
	visible = true


func _input(event: InputEvent) -> void:
	if not visible or _listening_action.is_empty():
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_ESCAPE:
			_listening_action = ""
			_refresh_keybind_labels()
			_status_label.text = "Rebind cancelled."
		else:
			SettingsManager.set_keybind(_listening_action, k)
			_status_label.text = "Bound '%s' to %s" % [
				str(SettingsManager.ACTION_LABELS.get(_listening_action, _listening_action)),
				SettingsManager.get_binding_display_name(_listening_action),
			]
			_listening_action = ""
			_refresh_keybind_labels()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		SettingsManager.set_keybind(_listening_action, mb)
		_status_label.text = "Bound '%s' to %s" % [
			str(SettingsManager.ACTION_LABELS.get(_listening_action, _listening_action)),
			SettingsManager.get_binding_display_name(_listening_action),
		]
		_listening_action = ""
		_refresh_keybind_labels()
		get_viewport().set_input_as_handled()


func sync_from_settings() -> void:
	_master_slider.set_value_no_signal(SettingsManager.master_volume * 100.0)
	_master_val.text = "%d%%" % int(round(SettingsManager.master_volume * 100.0))
	_music_slider.set_value_no_signal(SettingsManager.music_volume * 100.0)
	_music_val.text = "%d%%" % int(round(SettingsManager.music_volume * 100.0))
	_fx_slider.set_value_no_signal(SettingsManager.fx_volume * 100.0)
	_fx_val.text = "%d%%" % int(round(SettingsManager.fx_volume * 100.0))

	_display_mode_opt.selected = SettingsManager.display_mode
	_resolution_opt.selected = SettingsManager.resolution_index
	_vsync_chk.button_pressed = SettingsManager.vsync_enabled
	_shadow_opt.selected = SettingsManager.shadow_quality
	_brightness_slider.set_value_no_signal(SettingsManager.brightness * 100.0)
	_brightness_val.text = "%d%%" % int(round(SettingsManager.brightness * 100.0))

	_fov_slider.set_value_no_signal(SettingsManager.fov)
	_fov_val.text = "%d°" % int(round(SettingsManager.fov))
	_sens_slider.set_value_no_signal(SettingsManager.mouse_sensitivity * 100.0)
	_sens_val.text = "%.2f" % SettingsManager.mouse_sensitivity
	_invert_y_chk.button_pressed = SettingsManager.invert_y
	_head_bob_chk.button_pressed = SettingsManager.head_bob_enabled
	_difficulty_opt.selected = SettingsManager.difficulty
	_cycle_slider.set_value_no_signal(SettingsManager.day_cycle_minutes)
	_cycle_val.text = "%.1f min" % SettingsManager.day_cycle_minutes
	_holdout_slider.set_value_no_signal(SettingsManager.holdout_duration_seconds)
	_holdout_val.text = "%d sec" % int(round(SettingsManager.holdout_duration_seconds))
	_subtitles_chk.button_pressed = SettingsManager.show_subtitles
	_noise_meter_chk.button_pressed = SettingsManager.show_noise_meter

	_refresh_keybind_labels()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 560)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	vbox.add_child(title)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_tabs)

	_tabs.add_child(_build_audio_tab())
	_tabs.add_child(_build_video_tab())
	_tabs.add_child(_build_gameplay_tab())
	_tabs.add_child(_build_controls_tab())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	vbox.add_child(footer)

	_status_label = Label.new()
	_status_label.text = "Changes save automatically."
	_status_label.add_theme_color_override("font_color", UITheme.COL_MUTED)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_status_label)

	var close_btn := Button.new()
	close_btn.text = "Save & Close"
	close_btn.custom_minimum_size = Vector2(160, 40)
	UITheme.apply_primary_button(close_btn)
	close_btn.pressed.connect(func() -> void:
		SettingsManager.save_settings()
		AudioManager.play_sfx("ui_click", -3.0)
		visible = false
		closed.emit()
	)
	footer.add_child(close_btn)


func _build_audio_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Audio"
	box.add_theme_constant_override("separation", 18)

	var r1 := _make_slider_row("Master Volume", 0.0, 100.0, 1.0)
	_master_slider = r1["slider"]
	_master_val = r1["value_label"]
	_master_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.master_volume = v / 100.0
		_master_val.text = "%d%%" % int(round(v))
		SettingsManager.apply_audio_settings()
	)
	box.add_child(r1["row"])

	var r2 := _make_slider_row("Music Volume", 0.0, 100.0, 1.0)
	_music_slider = r2["slider"]
	_music_val = r2["value_label"]
	_music_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.music_volume = v / 100.0
		_music_val.text = "%d%%" % int(round(v))
		SettingsManager.apply_audio_settings()
	)
	box.add_child(r2["row"])

	var r3 := _make_slider_row("FX Volume", 0.0, 100.0, 1.0)
	_fx_slider = r3["slider"]
	_fx_val = r3["value_label"]
	_fx_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.fx_volume = v / 100.0
		_fx_val.text = "%d%%" % int(round(v))
		SettingsManager.apply_audio_settings()
	)
	box.add_child(r3["row"])

	var test_btn := Button.new()
	test_btn.text = "Test FX Sound (Store PA Chime)"
	test_btn.custom_minimum_size = Vector2(260, 36)
	test_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	test_btn.pressed.connect(func() -> void: AudioManager.play_sfx("pa_chime", -2.0))
	box.add_child(test_btn)

	return box


func _build_video_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Video"
	box.add_theme_constant_override("separation", 16)

	# Display Mode dropdown
	var mode_row := HBoxContainer.new()
	var mode_lbl := Label.new()
	mode_lbl.text = "Display Mode"
	mode_lbl.custom_minimum_size = Vector2(230, 0)
	mode_row.add_child(mode_lbl)
	_display_mode_opt = OptionButton.new()
	_display_mode_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_display_mode_opt.add_item("Fullscreen", SettingsManager.DisplayMode.FULLSCREEN)
	_display_mode_opt.add_item("Windowed", SettingsManager.DisplayMode.WINDOWED)
	_display_mode_opt.add_item("Borderless Windowed", SettingsManager.DisplayMode.BORDERLESS_WINDOWED)
	_display_mode_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.display_mode = idx
		SettingsManager.apply_video_settings()
		SettingsManager.save_settings()
	)
	mode_row.add_child(_display_mode_opt)
	box.add_child(mode_row)

	# Resolution dropdown
	var res_row := HBoxContainer.new()
	var res_lbl := Label.new()
	res_lbl.text = "Resolution"
	res_lbl.custom_minimum_size = Vector2(230, 0)
	res_row.add_child(res_lbl)
	_resolution_opt = OptionButton.new()
	_resolution_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(SettingsManager.AVAILABLE_RESOLUTIONS.size()):
		var r := SettingsManager.AVAILABLE_RESOLUTIONS[i]
		_resolution_opt.add_item("%d x %d" % [r.x, r.y], i)
	_resolution_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.resolution_index = idx
		SettingsManager.apply_video_settings()
		SettingsManager.save_settings()
	)
	res_row.add_child(_resolution_opt)
	box.add_child(res_row)

	# VSync
	_vsync_chk = CheckBox.new()
	_vsync_chk.text = "Enable V-Sync"
	_vsync_chk.toggled.connect(func(on: bool) -> void:
		SettingsManager.vsync_enabled = on
		SettingsManager.apply_video_settings()
	)
	box.add_child(_vsync_chk)

	# Graphics Quality
	var sh_row := HBoxContainer.new()
	var sh_lbl := Label.new()
	sh_lbl.text = "Lighting & Shadow Quality"
	sh_lbl.custom_minimum_size = Vector2(230, 0)
	sh_row.add_child(sh_lbl)
	_shadow_opt = OptionButton.new()
	_shadow_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shadow_opt.add_item("Low (High FPS)", 0)
	_shadow_opt.add_item("Medium (Balanced)", 1)
	_shadow_opt.add_item("High (Atmospheric)", 2)
	_shadow_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.shadow_quality = idx
		SettingsManager.apply_video_settings()
	)
	sh_row.add_child(_shadow_opt)
	box.add_child(sh_row)

	# Brightness slider
	var br := _make_slider_row("Brightness / Gamma", 70.0, 140.0, 5.0)
	_brightness_slider = br["slider"]
	_brightness_val = br["value_label"]
	_brightness_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.brightness = v / 100.0
		_brightness_val.text = "%d%%" % int(round(v))
		SettingsManager.apply_video_settings()
	)
	box.add_child(br["row"])

	return box


func _build_gameplay_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Gameplay"
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 13)
	scroll.add_child(box)

	var r_fov := _make_slider_row("Field of View (FOV)", 60.0, 110.0, 1.0)
	_fov_slider = r_fov["slider"]
	_fov_val = r_fov["value_label"]
	_fov_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.fov = v
		_fov_val.text = "%d°" % int(round(v))
		GameEvents.settings_changed.emit("gameplay")
	)
	box.add_child(r_fov["row"])

	var r_sens := _make_slider_row("Mouse Sensitivity", 5.0, 100.0, 1.0)
	_sens_slider = r_sens["slider"]
	_sens_val = r_sens["value_label"]
	_sens_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.mouse_sensitivity = v / 100.0
		_sens_val.text = "%.2f" % SettingsManager.mouse_sensitivity
		GameEvents.settings_changed.emit("gameplay")
	)
	box.add_child(r_sens["row"])

	_invert_y_chk = CheckBox.new()
	_invert_y_chk.text = "Invert Y-Axis Look"
	_invert_y_chk.toggled.connect(func(on: bool) -> void: SettingsManager.invert_y = on)
	box.add_child(_invert_y_chk)

	_head_bob_chk = CheckBox.new()
	_head_bob_chk.text = "Enable First-Person Head Bob"
	_head_bob_chk.toggled.connect(func(on: bool) -> void: SettingsManager.head_bob_enabled = on)
	box.add_child(_head_bob_chk)

	var diff_row := HBoxContainer.new()
	var diff_lbl := Label.new()
	diff_lbl.text = "Survival Difficulty"
	diff_lbl.custom_minimum_size = Vector2(230, 0)
	diff_row.add_child(diff_lbl)
	_difficulty_opt = OptionButton.new()
	_difficulty_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_difficulty_opt.add_item("Forgiving (Lower Staff Damage & Needs)", 0)
	_difficulty_opt.add_item("Standard (Intended SCP-3008)", 1)
	_difficulty_opt.add_item("Hardcore (Lethal Night & Fast Needs)", 2)
	_difficulty_opt.item_selected.connect(func(idx: int) -> void: SettingsManager.difficulty = idx)
	diff_row.add_child(_difficulty_opt)
	box.add_child(diff_row)

	var r_cyc := _make_slider_row("Full Day/Night Cycle Length", 2.0, 12.0, 0.5)
	_cycle_slider = r_cyc["slider"]
	_cycle_val = r_cyc["value_label"]
	_cycle_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.day_cycle_minutes = v
		_cycle_val.text = "%.1f min" % v
	)
	box.add_child(r_cyc["row"])

	var r_hold := _make_slider_row("Exit Breach Holdout Duration", 120.0, 180.0, 10.0)
	_holdout_slider = r_hold["slider"]
	_holdout_val = r_hold["value_label"]
	_holdout_slider.value_changed.connect(func(v: float) -> void:
		SettingsManager.holdout_duration_seconds = v
		_holdout_val.text = "%d sec" % int(round(v))
	)
	box.add_child(r_hold["row"])

	_subtitles_chk = CheckBox.new()
	_subtitles_chk.text = "Show Subtitles & Staff Voice Captions"
	_subtitles_chk.toggled.connect(func(on: bool) -> void: SettingsManager.show_subtitles = on)
	box.add_child(_subtitles_chk)

	_noise_meter_chk = CheckBox.new()
	_noise_meter_chk.text = "Show HUD Acoustic Noise & Stealth Meter"
	_noise_meter_chk.toggled.connect(func(on: bool) -> void:
		SettingsManager.show_noise_meter = on
		GameEvents.settings_changed.emit("gameplay")
	)
	box.add_child(_noise_meter_chk)

	return scroll


func _build_controls_tab() -> Control:
	var outer := VBoxContainer.new()
	outer.name = "Controls"
	outer.add_theme_constant_override("separation", 10)

	var header := HBoxContainer.new()
	var info := Label.new()
	info.text = "Click any binding to rebind (Keyboard or Mouse). Press ESC to cancel."
	info.add_theme_color_override("font_color", UITheme.COL_MUTED)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)

	var restore_btn := Button.new()
	restore_btn.text = "Restore Default Keybinds"
	restore_btn.custom_minimum_size = Vector2(215, 34)
	restore_btn.pressed.connect(func() -> void:
		_listening_action = ""
		SettingsManager.restore_default_keybinds()
		_refresh_keybind_labels()
		AudioManager.play_sfx("ui_click", -2.0)
		_status_label.text = "All control keybinds restored to defaults!"
	)
	header.add_child(restore_btn)
	outer.add_child(header)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for action_name in SettingsManager.ACTION_ORDER:
		var row := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = str(SettingsManager.ACTION_LABELS.get(action_name, action_name))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var bind_btn := Button.new()
		bind_btn.custom_minimum_size = Vector2(180, 32)
		var captured_action := action_name
		bind_btn.pressed.connect(func() -> void:
			_listening_action = captured_action
			_refresh_keybind_labels()
			_status_label.text = "Press any key or mouse button for '%s'..." % str(SettingsManager.ACTION_LABELS.get(captured_action, captured_action))
		)
		row.add_child(bind_btn)
		_keybind_buttons[action_name] = bind_btn
		list.add_child(row)

	return outer


func _refresh_keybind_labels() -> void:
	for action_name in _keybind_buttons:
		var btn: Button = _keybind_buttons[action_name]
		if action_name == _listening_action:
			btn.text = "[ PRESS KEY... ]"
		else:
			btn.text = SettingsManager.get_binding_display_name(action_name)


func _make_slider_row(label_text: String, min_v: float, max_v: float, step_v: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(230, 0)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(74, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)
	return {"row": row, "slider": slider, "value_label": val_lbl}
