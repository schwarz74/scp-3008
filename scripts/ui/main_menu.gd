class_name MainMenu
extends Control
## Title screen with New Game (procedural world size + seed + intro option),
## Load Game (saved world browser), Settings, and Quit.

signal open_settings_requested()

var _new_game_panel: PanelContainer
var _load_game_panel: PanelContainer
var _saves_list: VBoxContainer

var _world_name_input: LineEdit
var _size_preset_opt: OptionButton
var _custom_size_slider: HSlider
var _custom_size_lbl: Label
var _seed_input: LineEdit
var _intro_chk: CheckBox


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build_ui()


func show_menu() -> void:
	visible = true
	_new_game_panel.visible = false
	_load_game_panel.visible = false
	AudioManager.enter_menu_music()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_ui() -> void:
	# Atmospheric dark blue-slate background with yellow IKEA accent stripe
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.035, 0.055, 0.10, 1.0)
	add_child(bg)

	var stripe := ColorRect.new()
	stripe.anchor_top = 0.0
	stripe.anchor_bottom = 0.0
	stripe.anchor_left = 0.0
	stripe.anchor_right = 1.0
	stripe.offset_top = 0.0
	stripe.offset_bottom = 8.0
	stripe.color = UITheme.COL_IKEA_YELLOW
	add_child(stripe)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_hbox := HBoxContainer.new()
	main_hbox.add_theme_constant_override("separation", 36)
	center.add_child(main_hbox)

	# Left column: Branding & Primary Navigation
	var nav_panel := PanelContainer.new()
	nav_panel.custom_minimum_size = Vector2(390, 480)
	main_hbox.add_child(nav_panel)

	var nav_vb := VBoxContainer.new()
	nav_vb.add_theme_constant_override("separation", 14)
	nav_panel.add_child(nav_vb)

	var badge := Label.new()
	badge.text = "SPECIAL CONTAINMENT PROCEDURES // CLASS: EUCLID"
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", UITheme.COL_MUTED)
	nav_vb.add_child(badge)

	var title := Label.new()
	title.text = "SCP-3008"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	nav_vb.add_child(title)

	var sub := Label.new()
	sub.text = "A Perfectly Normal, Regular Old Furniture Store"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD
	sub.add_theme_color_override("font_color", UITheme.COL_TEXT)
	nav_vb.add_child(sub)

	var blurb := Label.new()
	blurb.text = "Scavenge mundane home goods. Balance Yield vs. Noise vs. Speed. Fortify before the ceiling lights click off. Locate, breach, and survive the Sealed Fire Exit."
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
	blurb.add_theme_font_size_override("font_size", 13)
	blurb.add_theme_color_override("font_color", UITheme.COL_MUTED)
	nav_vb.add_child(blurb)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	nav_vb.add_child(spacer)

	var new_btn := _menu_button("New Game  (Generate Store)")
	new_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		_load_game_panel.visible = false
		_new_game_panel.visible = true
	)
	nav_vb.add_child(new_btn)

	var load_btn := _menu_button("Load Saved Game")
	load_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		_new_game_panel.visible = false
		_refresh_saves_list()
		_load_game_panel.visible = true
	)
	nav_vb.add_child(load_btn)

	var settings_btn := _menu_button("Settings")
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		open_settings_requested.emit()
	)
	nav_vb.add_child(settings_btn)

	var quit_btn := _menu_button("Quit to Desktop")
	quit_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		get_tree().quit()
	)
	nav_vb.add_child(quit_btn)

	# Right Column: Context panels (New Game or Load Game)
	_build_new_game_panel(main_hbox)
	_build_load_game_panel(main_hbox)


func _build_new_game_panel(parent: Control) -> void:
	_new_game_panel = PanelContainer.new()
	_new_game_panel.custom_minimum_size = Vector2(460, 480)
	_new_game_panel.visible = false
	parent.add_child(_new_game_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_new_game_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "NEW PROCEDURAL WORLD"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	vb.add_child(hdr)

	var n_lbl := Label.new()
	n_lbl.text = "Save / World Name"
	vb.add_child(n_lbl)
	_world_name_input = LineEdit.new()
	_world_name_input.placeholder_text = "e.g. Branch 3008-Alpha"
	_world_name_input.text = "Store Survivor 1"
	vb.add_child(_world_name_input)

	var s_lbl := Label.new()
	s_lbl.text = "World Size Preset"
	vb.add_child(s_lbl)
	_size_preset_opt = OptionButton.new()
	var keys := ["small", "medium", "large", "huge"]
	for i in range(keys.size()):
		var k: String = keys[i]
		_size_preset_opt.add_item(str(SaveManager.WORLD_SIZE_PRESETS[k]["label"]), i)
		_size_preset_opt.set_item_metadata(i, k)
	_size_preset_opt.selected = 1 # Medium default
	_size_preset_opt.item_selected.connect(func(idx: int) -> void:
		var k: String = str(_size_preset_opt.get_item_metadata(idx))
		var gs: int = int(SaveManager.WORLD_SIZE_PRESETS[k]["grid_size"])
		_custom_size_slider.set_value_no_signal(gs)
		_custom_size_lbl.text = "%d x %d cells (%dm x %dm)" % [gs, gs, gs * 12, gs * 12]
	)
	vb.add_child(_size_preset_opt)

	var cust_row := HBoxContainer.new()
	var cl := Label.new()
	cl.text = "Custom Grid Size"
	cl.custom_minimum_size = Vector2(140, 0)
	cust_row.add_child(cl)
	_custom_size_slider = HSlider.new()
	_custom_size_slider.min_value = 10
	_custom_size_slider.max_value = 48
	_custom_size_slider.step = 2
	_custom_size_slider.value = 20
	_custom_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cust_row.add_child(_custom_size_slider)
	vb.add_child(cust_row)

	_custom_size_lbl = Label.new()
	_custom_size_lbl.text = "20 x 20 cells (240m x 240m)"
	_custom_size_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	_custom_size_slider.value_changed.connect(func(v: float) -> void:
		var iv := int(v)
		_custom_size_lbl.text = "%d x %d cells (%dm x %dm)" % [iv, iv, iv * 12, iv * 12]
	)
	vb.add_child(_custom_size_lbl)

	var seed_lbl := Label.new()
	seed_lbl.text = "Random Seed (Optional — blank for random)"
	vb.add_child(seed_lbl)
	_seed_input = LineEdit.new()
	_seed_input.placeholder_text = "Leave blank for procedural random seed"
	vb.add_child(_seed_input)

	_intro_chk = CheckBox.new()
	_intro_chk.text = "Play Scripted Parking Lot Intro"
	_intro_chk.button_pressed = true
	vb.add_child(_intro_chk)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)

	var start_btn := Button.new()
	start_btn.text = "ENTER THE STORE"
	start_btn.custom_minimum_size = Vector2(0, 46)
	start_btn.pressed.connect(_on_start_new_game_pressed)
	vb.add_child(start_btn)


func _build_load_game_panel(parent: Control) -> void:
	_load_game_panel = PanelContainer.new()
	_load_game_panel.custom_minimum_size = Vector2(460, 480)
	_load_game_panel.visible = false
	parent.add_child(_load_game_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_load_game_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SAVED WORLDS"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	_saves_list = VBoxContainer.new()
	_saves_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_saves_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_saves_list)


func _refresh_saves_list() -> void:
	for child in _saves_list.get_children():
		child.queue_free()

	var saves := SaveManager.list_saves()
	if saves.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No saved games yet. Start a New Game to generate a procedural SCP-3008 store!"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		empty_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		_saves_list.add_child(empty_lbl)
		return

	for s in saves:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_card_style())
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var name_lbl := Label.new()
		name_lbl.text = str(s["world_name"])
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
		info.add_child(name_lbl)

		var mins := int(float(s["playtime_seconds"]) / 60.0)
		var meta_lbl := Label.new()
		meta_lbl.text = "Day %d  |  %dx%d Store  |  Seed %d  |  %d min\nSaved: %s" % [
			int(s["day_number"]),
			int(s["grid_size"]),
			int(s["grid_size"]),
			int(s["seed"]),
			mins,
			str(s["updated_at"]),
		]
		meta_lbl.add_theme_font_size_override("font_size", 12)
		meta_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		info.add_child(meta_lbl)

		var sid: String = str(s["save_id"])
		var load_b := Button.new()
		load_b.text = "Load"
		load_b.custom_minimum_size = Vector2(72, 36)
		load_b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", -2.0)
			visible = false
			GameManager.load_existing_game(sid)
		)
		hb.add_child(load_b)

		var del_b := Button.new()
		del_b.text = "Del"
		del_b.custom_minimum_size = Vector2(54, 36)
		del_b.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", -4.0)
			SaveManager.delete_save(sid)
			_refresh_saves_list()
		)
		hb.add_child(del_b)

		_saves_list.add_child(card)


func _on_start_new_game_pressed() -> void:
	AudioManager.play_sfx("ui_click", -2.0)
	var size_key := str(_size_preset_opt.get_item_metadata(_size_preset_opt.selected))
	var custom_grid := int(_custom_size_slider.value)
	var seed_txt := _seed_input.text.strip_edges()
	var custom_seed := -1
	if not seed_txt.is_empty():
		custom_seed = int(seed_txt) if seed_txt.is_valid_int() else absi(seed_txt.hash())

	visible = false
	GameManager.start_new_game(
		_world_name_input.text,
		size_key,
		custom_seed,
		not _intro_chk.button_pressed,
		custom_grid
	)


func _menu_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 44)
	return btn
