class_name BuildMenuUI
extends Control
## Intuitive Visual Build Mode Picker Menu:
## Displays all buildable fortifications & utility structures in a clean picture
## grid with images, names below, HP, affordability badges, and material costs.
## Clicking a tile selects that blueprint and enters 3D placement immediately!

signal closed()

var world_ref: GameWorld = null
var player_ref: PlayerController = null

var _grid: GridContainer
var _hover_title: Label
var _hover_desc: Label
var _hover_cost: Label
var _exit_build_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build_ui()
	visible = false
	GameEvents.inventory_changed.connect(func() -> void:
		if visible:
			refresh()
	)


func bind_world(p_world: GameWorld) -> void:
	world_ref = p_world
	player_ref = p_world.player


func open_menu() -> void:
	visible = true
	refresh()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_menu(exit_build_mode: bool = false) -> void:
	visible = false
	if exit_build_mode and player_ref:
		player_ref.set_build_mode(false)
	if GameManager.current_state == GameManager.GameState.PLAYING and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func refresh() -> void:
	if player_ref == null or player_ref.inventory == null:
		return
	var inv := player_ref.inventory
	var selected_id := player_ref.get_selected_structure_id()

	if _exit_build_btn:
		_exit_build_btn.visible = player_ref.build_mode_active

	for c in _grid.get_children():
		c.queue_free()

	for st_id in ItemDB.get_all_structure_ids():
		var st := ItemDB.get_structure(st_id)
		var affordable := inv.can_build(st_id)
		var is_current := player_ref.build_mode_active and st_id == selected_id
		_grid.add_child(_create_structure_tile(st_id, st, inv, affordable, is_current))

	_show_structure_info(selected_id, inv)


func _create_structure_tile(st_id: String, st: Dictionary, inv: PlayerInventory, affordable: bool, is_current: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(194, 144)
	btn.focus_mode = Control.FOCUS_NONE

	var border_col := UITheme.COL_IKEA_YELLOW if is_current else (UITheme.COL_SUCCESS if affordable else Color(0.28, 0.34, 0.44, 0.72))
	var bg_col := Color(0.11, 0.19, 0.33, 0.96) if is_current else (Color(0.085, 0.135, 0.225, 0.94) if affordable else Color(0.055, 0.08, 0.13, 0.85))
	var sb := UITheme.make_card_style(border_col, bg_col, 10)
	sb.set_border_width_all(2 if (is_current or affordable) else 1)
	var hov_sb := UITheme.make_card_style(UITheme.COL_IKEA_YELLOW, Color(0.12, 0.22, 0.38, 0.98), 10)
	hov_sb.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov_sb)
	btn.add_theme_stylebox_override("pressed", hov_sb)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	btn.add_child(margin)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	margin.add_child(vb)

	# Top row: HP tag + Ready/Missing indicator
	var top_hb := HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_hb)

	var hp_lbl := Label.new()
	hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_lbl.text = "HP %.0f" % float(st.get("max_hp", 100.0))
	hp_lbl.add_theme_font_size_override("font_size", 11)
	hp_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
	hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(hp_lbl)

	var status_lbl := Label.new()
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_lbl.text = "READY" if affordable else "MISSING"
	status_lbl.add_theme_font_size_override("font_size", 10)
	status_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS if affordable else Color(0.86, 0.42, 0.40))
	top_hb.add_child(status_lbl)

	# Crisp 54x54 Structure Picture (fits all 11 structures cleanly on one screen with breathing room!)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = ItemIcons.get_structure_icon(st_id)
	icon.custom_minimum_size = Vector2(54, 54)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not affordable:
		icon.modulate = Color(0.72, 0.75, 0.80, 0.82)
	vb.add_child(icon)

	# Structure Name clearly below picture
	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = str(st.get("name", st_id))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW if is_current else (UITheme.COL_TEXT if affordable else UITheme.COL_MUTED))
	vb.add_child(name_lbl)

	# Compact cost line
	var cost_short: Array[String] = []
	for k in st.get("cost", {}):
		var short_n := str(ItemDB.get_item(str(k)).get("name", k)).split(" ")[0]
		cost_short.append("%s %d/%d" % [short_n, inv.get_count(str(k)), int(st["cost"][k])])
	var cost_lbl := Label.new()
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_lbl.text = " • ".join(cost_short)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	cost_lbl.add_theme_font_size_override("font_size", 10)
	cost_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS if affordable else Color(0.62, 0.66, 0.74))
	vb.add_child(cost_lbl)

	var cap_id := st_id
	btn.mouse_entered.connect(func() -> void:
		_show_structure_info(cap_id, inv)
	)
	btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -3.0)
		close_menu(false)
		if player_ref:
			player_ref.set_build_mode(true, cap_id)
	)
	return btn


func _show_structure_info(st_id: String, inv: PlayerInventory) -> void:
	var st := ItemDB.get_structure(st_id)
	if st.is_empty():
		return
	_hover_title.text = "%s   (HP: %.0f)" % [str(st.get("name", st_id)), float(st.get("max_hp", 100.0))]
	_hover_desc.text = str(st.get("description", ""))
	var parts: Array[String] = []
	for k in st.get("cost", {}):
		var need := int(st["cost"][k])
		var have := inv.get_count(str(k))
		parts.append("%s: %d/%d" % [str(ItemDB.get_item(str(k)).get("name", k)), have, need])
	_hover_cost.text = "Materials Required:  " + "   |   ".join(parts)
	_hover_cost.add_theme_color_override("font_color", UITheme.COL_SUCCESS if inv.can_build(st_id) else UITheme.COL_IKEA_YELLOW)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.055, 0.74)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(880, 646)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	# Header bar
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	vb.add_child(hdr_row)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(title_box)

	var title := Label.new()
	title.text = "BUILD BLUEPRINTS"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	title_box.add_child(title)

	var hint := Label.new()
	hint.text = "Click any structure to start placing it. You can also scroll Mouse Wheel in 3D Build Mode to switch."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", UITheme.COL_MUTED)
	title_box.add_child(hint)

	_exit_build_btn = Button.new()
	_exit_build_btn.text = "Exit Build Mode"
	UITheme.apply_danger_button(_exit_build_btn)
	_exit_build_btn.pressed.connect(func() -> void: close_menu(true))
	hdr_row.add_child(_exit_build_btn)

	var close_b := Button.new()
	close_b.text = "Close [B]"
	close_b.pressed.connect(func() -> void: close_menu(false))
	hdr_row.add_child(close_b)

	vb.add_child(UITheme.make_divider())

	# Picture Grid
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var grid_center := CenterContainer.new()
	grid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid_center)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	grid_center.add_child(_grid)

	# Footer info bar for hovered structure
	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", UITheme.make_accent_card_style(UITheme.COL_IKEA_YELLOW, Color(0.05, 0.08, 0.14, 0.94)))
	vb.add_child(info_card)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 3)
	info_card.add_child(ivb)

	_hover_title = Label.new()
	_hover_title.add_theme_font_size_override("font_size", 16)
	_hover_title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	ivb.add_child(_hover_title)

	_hover_desc = Label.new()
	_hover_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hover_desc.add_theme_font_size_override("font_size", 13)
	ivb.add_child(_hover_desc)

	_hover_cost = Label.new()
	_hover_cost.add_theme_font_size_override("font_size", 12)
	ivb.add_child(_hover_cost)
