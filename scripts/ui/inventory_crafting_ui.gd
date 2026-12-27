class_name InventoryCraftingUI
extends Control
## Unified Grid-View Inventory (pictures + names below + detail inspector),
## Visual Crafting Workbench, and Picture-Grid Fortification Blueprints.
## Toggle with Tab (or bound Inventory key).

signal closed()

var world_ref: GameWorld = null
var player_ref: PlayerController = null

var _slots_lbl: Label
var _equip_lbl: Label
var _inv_grid: GridContainer
var _selected_inv_item: String = ""

# Right-side Inventory Item Inspector
var _insp_icon: TextureRect
var _insp_name: Label
var _insp_meta: Label
var _insp_desc: Label
var _insp_stats: Label
var _insp_action_btn: Button

var _craft_list: VBoxContainer
var _craft_filter_btns: Dictionary = {}
var _build_grid: GridContainer
var _active_craft_group: String = "All"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build_ui()
	visible = false
	GameEvents.inventory_changed.connect(func() -> void:
		if visible:
			refresh()
	)
	GameEvents.equipment_changed.connect(func() -> void:
		if visible:
			refresh()
	)


func bind_world(p_world: GameWorld) -> void:
	world_ref = p_world
	player_ref = p_world.player


func toggle_open() -> void:
	if visible:
		close_ui()
	else:
		visible = true
		refresh()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_ui() -> void:
	visible = false
	if GameManager.current_state == GameManager.GameState.PLAYING and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func refresh() -> void:
	if player_ref == null or player_ref.inventory == null:
		return
	var inv := player_ref.inventory
	_slots_lbl.text = "Pack Capacity: %d / %d slots" % [inv.get_used_slot_count(), inv.get_max_slots()]
	_equip_lbl.text = "Armor: %s   •   Backpack: %s   •   Disguise: %s" % [
		str(ItemDB.get_item(inv.equipped_armor).get("name", "None")) if not inv.equipped_armor.is_empty() else "None",
		str(ItemDB.get_item(inv.equipped_backpack).get("name", "None")) if not inv.equipped_backpack.is_empty() else "None",
		str(ItemDB.get_item(inv.equipped_disguise).get("name", "None")) if not inv.equipped_disguise.is_empty() else "None",
	]
	_populate_inventory(inv)
	_populate_crafting(inv)
	_populate_structures(inv)


func _populate_inventory(inv: PlayerInventory) -> void:
	for c in _inv_grid.get_children():
		c.queue_free()

	var owned_ids: Array[String] = []
	var keys := inv.items.keys()
	keys.sort()
	for k in keys:
		var item_id := str(k)
		if inv.get_count(item_id) > 0:
			owned_ids.append(item_id)

	if _selected_inv_item.is_empty() or not owned_ids.has(_selected_inv_item):
		_selected_inv_item = owned_ids[0] if not owned_ids.is_empty() else ""

	for item_id in owned_ids:
		_inv_grid.add_child(_create_inventory_tile(item_id, inv))

	_refresh_inspector(inv)


func _create_inventory_tile(item_id: String, inv: PlayerInventory) -> Button:
	var def := ItemDB.get_item(item_id)
	var qty := inv.get_count(item_id)
	var is_sel := (item_id == _selected_inv_item)
	var is_equipped := (inv.equipped_armor == item_id or inv.equipped_backpack == item_id or inv.equipped_disguise == item_id)

	var tile := Button.new()
	tile.custom_minimum_size = Vector2(118, 134)
	tile.focus_mode = Control.FOCUS_NONE

	var border_col := UITheme.COL_IKEA_YELLOW if is_sel else (UITheme.COL_SUCCESS if is_equipped else Color(0.24, 0.35, 0.52, 0.78))
	var bg_col := Color(0.12, 0.21, 0.36, 0.96) if is_sel else Color(0.08, 0.125, 0.21, 0.94)
	var sb := UITheme.make_card_style(border_col, bg_col, 9)
	sb.set_border_width_all(2 if (is_sel or is_equipped) else 1)
	var hov_sb := UITheme.make_card_style(UITheme.COL_IKEA_YELLOW, Color(0.13, 0.23, 0.39, 0.98), 9)
	hov_sb.set_border_width_all(2)
	tile.add_theme_stylebox_override("normal", sb)
	tile.add_theme_stylebox_override("hover", hov_sb)
	tile.add_theme_stylebox_override("pressed", hov_sb)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 6)
	tile.add_child(margin)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	margin.add_child(vb)

	# Top metadata row: Tier / Equipped on left, Quantity on right
	var top_hb := HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top_hb)

	var badge_l := Label.new()
	badge_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badge_l.add_theme_font_size_override("font_size", 10)
	if is_equipped:
		badge_l.text = "EQ"
		badge_l.add_theme_color_override("font_color", UITheme.COL_SUCCESS)
	elif def.has("tier"):
		badge_l.text = "T%d" % int(def["tier"])
		badge_l.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	else:
		badge_l.text = ""
	top_hb.add_child(badge_l)

	var qty_l := Label.new()
	qty_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qty_l.text = "x%d" % qty if qty > 1 else ""
	qty_l.add_theme_font_size_override("font_size", 11)
	qty_l.add_theme_color_override("font_color", UITheme.COL_TEXT)
	top_hb.add_child(qty_l)

	# Crisp Item Picture
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = ItemIcons.get_item_icon(item_id)
	icon.custom_minimum_size = Vector2(62, 62)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(icon)

	# Optional durability micro-bar for tools
	if int(def.get("durability", -1)) > 0:
		var dur_ratio := inv.get_tool_durability_ratio(item_id)
		var bar := ProgressBar.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0, 4)
		bar.show_percentage = false
		bar.value = dur_ratio * 100.0
		var bc := UITheme.COL_SUCCESS if dur_ratio > 0.4 else (UITheme.COL_IKEA_YELLOW if dur_ratio > 0.2 else UITheme.COL_DANGER)
		bar.add_theme_stylebox_override("fill", UITheme.make_bar_style(bc))
		vb.add_child(bar)

	# Item Name clearly displayed BELOW the picture
	var name_l := Label.new()
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_l.text = str(def.get("name", item_id))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	name_l.clip_text = true
	name_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_l.add_theme_font_size_override("font_size", 11)
	name_l.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW if is_sel else UITheme.COL_TEXT)
	vb.add_child(name_l)

	var cap_id := item_id
	tile.pressed.connect(func() -> void:
		if _selected_inv_item == cap_id:
			# Clicking already-selected item triggers its quick action!
			_perform_item_action(cap_id)
		else:
			_selected_inv_item = cap_id
			AudioManager.play_sfx("ui_click", -7.0)
			_populate_inventory(inv)
	)
	return tile


func _refresh_inspector(inv: PlayerInventory) -> void:
	if _selected_inv_item.is_empty() or not inv.has_item(_selected_inv_item):
		_insp_icon.texture = null
		_insp_name.text = "Select an Item"
		_insp_meta.text = ""
		_insp_desc.text = "Click any item tile in your pack to inspect details or use/equip it."
		_insp_stats.text = ""
		_insp_action_btn.visible = false
		return

	var item_id := _selected_inv_item
	var def := ItemDB.get_item(item_id)
	var qty := inv.get_count(item_id)
	_insp_icon.texture = ItemIcons.get_item_icon(item_id)
	_insp_name.text = str(def.get("name", item_id))

	var cat_name := ItemDB.get_category_name(int(def.get("category", 0)))
	var meta_parts: Array[String] = [cat_name, "Qty: %d" % qty]
	if def.has("tier"):
		meta_parts.append("Tier %d" % int(def["tier"]))
	if int(def.get("durability", -1)) > 0:
		meta_parts.append("Durability: %d%%" % int(round(inv.get_tool_durability_ratio(item_id) * 100.0)))
	_insp_meta.text = "  •  ".join(meta_parts)
	_insp_desc.text = str(def.get("description", ""))

	# Build helpful stats summary
	var stat_lines: Array[String] = []
	if def.has("consumable"):
		var c: Dictionary = def["consumable"]
		if float(c.get("health", 0)) != 0: stat_lines.append("Health: %+.0f" % float(c["health"]))
		if float(c.get("hunger", 0)) != 0: stat_lines.append("Hunger: %+.0f" % float(c["hunger"]))
		if float(c.get("thirst", 0)) != 0: stat_lines.append("Thirst: %+.0f" % float(c["thirst"]))
		if float(c.get("stamina", 0)) != 0: stat_lines.append("Stamina: %+.0f" % float(c["stamina"]))
	elif def.has("tool_stats"):
		var ts: Dictionary = def["tool_stats"]
		stat_lines.append("Harvest Power: %.0f  |  Melee: %.0f" % [float(ts.get("damage", 10)), float(ts.get("melee_damage", 8))])
		stat_lines.append("Smash Noise: %.0fm  |  Yield: %.0f%%" % [float(ts.get("smash_noise", 14)), float(ts.get("smash_yield", 1.0)) * 100.0])
		if bool(ts.get("quiet_allowed", false)):
			stat_lines.append("Quiet Mode: %.0fm noise  |  Yield: %.0f%%" % [float(ts.get("quiet_noise", 4)), float(ts.get("quiet_yield", 1.2)) * 100.0])
	elif def.has("equip_slot"):
		if float(def.get("damage_reduction", 0)) > 0:
			stat_lines.append("Damage Reduction: -%d%%" % int(round(float(def["damage_reduction"]) * 100.0)))
		if float(def.get("noise_reduction", 0)) > 0:
			stat_lines.append("Footstep Noise: -%d%%" % int(round(float(def["noise_reduction"]) * 100.0)))
		if int(def.get("bonus_slots", 0)) > 0:
			stat_lines.append("Inventory Capacity: +%d slots" % int(def["bonus_slots"]))
		if float(def.get("day_aggro_multiplier", 1.0)) < 1.0:
			stat_lines.append("Daytime Staff Aggro: -%d%%" % int(round((1.0 - float(def["day_aggro_multiplier"])) * 100.0)))
	_insp_stats.text = "\n".join(stat_lines)

	# Configure primary action button
	if def.has("consumable"):
		_insp_action_btn.visible = true
		_insp_action_btn.text = "Use / Consume"
	elif def.has("equip_slot"):
		_insp_action_btn.visible = true
		var equipped := (inv.equipped_armor == item_id or inv.equipped_backpack == item_id or inv.equipped_disguise == item_id)
		_insp_action_btn.text = "Unequip Gear" if equipped else "Equip Gear"
	elif bool(def.get("hotbar_allowed", false)) and item_id != "bare_hands":
		_insp_action_btn.visible = true
		_insp_action_btn.text = "Equip to Hotbar"
	else:
		_insp_action_btn.visible = false


func _perform_item_action(item_id: String) -> void:
	if player_ref == null or player_ref.inventory == null or item_id.is_empty():
		return
	var inv := player_ref.inventory
	var def := ItemDB.get_item(item_id)
	if def.has("consumable"):
		player_ref.consume_item(item_id)
		refresh()
	elif def.has("equip_slot"):
		inv.equip_item(item_id)
		refresh()
	elif bool(def.get("hotbar_allowed", false)) and item_id != "bare_hands":
		var slot := maxi(1, inv.active_slot)
		for s in range(1, PlayerInventory.HOTBAR_SIZE):
			if inv.hotbar[s].is_empty() or inv.hotbar[s] == item_id:
				slot = s
				break
		inv.assign_to_hotbar(slot, item_id)
		inv.select_hotbar_slot(slot)
		AudioManager.play_sfx("ui_click", -3.0)
		GameEvents.notification_requested.emit("Assigned %s to Hotbar slot %d" % [str(def.get("name", item_id)), slot + 1], "info")


func _populate_crafting(inv: PlayerInventory) -> void:
	for grp in _craft_filter_btns:
		var b: Button = _craft_filter_btns[grp]
		if grp == _active_craft_group:
			UITheme.apply_primary_button(b)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			b.remove_theme_stylebox_override("pressed")
			b.remove_theme_stylebox_override("focus")
			b.remove_theme_color_override("font_color")
			b.remove_theme_color_override("font_hover_color")

	for c in _craft_list.get_children():
		c.queue_free()

	for recipe in RecipeDB.get_recipes_by_group(_active_craft_group):
		var res_id := str(recipe["result_id"])
		var def := ItemDB.get_item(res_id)
		var craftable := inv.can_craft(recipe)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_SUCCESS if craftable else Color(0.22, 0.30, 0.44)))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		# Result Item Picture
		var icon_frame := PanelContainer.new()
		icon_frame.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_IKEA_YELLOW if craftable else Color(0.22, 0.30, 0.44), Color(0.05, 0.08, 0.14, 0.9), 8))
		var icon := TextureRect.new()
		icon.texture = ItemIcons.get_item_icon(res_id)
		icon.custom_minimum_size = Vector2(54, 54)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_frame.add_child(icon)
		hb.add_child(icon_frame)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 3)
		hb.add_child(vb)

		var title := Label.new()
		var cnt := int(recipe.get("result_count", 1))
		title.text = "%s%s   [%s]" % [str(def.get("name", res_id)), (" x%d" % cnt) if cnt > 1 else "", str(recipe.get("group", ""))]
		title.add_theme_font_size_override("font_size", 15)
		title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW if craftable else UITheme.COL_TEXT)
		vb.add_child(title)

		var ing_parts: Array[String] = []
		var req_tool := str(recipe.get("required_tool", ""))
		if not req_tool.is_empty():
			var has_t := inv.has_item(req_tool)
			ing_parts.append("Requires %s (%s)" % [str(ItemDB.get_item(req_tool).get("name", req_tool)), "OK" if has_t else "MISSING"])
		for ing_id in recipe["ingredients"]:
			var need := int(recipe["ingredients"][ing_id])
			var have := inv.get_count(str(ing_id))
			ing_parts.append("%s %d/%d" % [str(ItemDB.get_item(str(ing_id)).get("name", ing_id)), have, need])

		var req_lbl := Label.new()
		req_lbl.text = "Ingredients: " + "  •  ".join(ing_parts)
		req_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		req_lbl.add_theme_font_size_override("font_size", 12)
		req_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS if craftable else UITheme.COL_MUTED)
		vb.add_child(req_lbl)

		var note_lbl := Label.new()
		note_lbl.text = str(recipe.get("note", ""))
		note_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		note_lbl.add_theme_font_size_override("font_size", 12)
		note_lbl.add_theme_color_override("font_color", UITheme.COL_MUTED)
		vb.add_child(note_lbl)

		var craft_b := Button.new()
		craft_b.text = "Craft"
		craft_b.disabled = not craftable
		craft_b.custom_minimum_size = Vector2(92, 38)
		craft_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if craftable:
			UITheme.apply_primary_button(craft_b)
		var rec_copy: Dictionary = recipe
		craft_b.pressed.connect(func() -> void:
			inv.craft_recipe(rec_copy, world_ref)
			refresh()
		)
		hb.add_child(craft_b)

		_craft_list.add_child(card)


func _populate_structures(inv: PlayerInventory) -> void:
	for c in _build_grid.get_children():
		c.queue_free()

	for st_id in ItemDB.get_all_structure_ids():
		var st := ItemDB.get_structure(st_id)
		var affordable := inv.can_build(st_id)
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(280, 200)
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_IKEA_YELLOW if affordable else Color(0.22, 0.30, 0.42)))

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var top_hb := HBoxContainer.new()
		top_hb.add_theme_constant_override("separation", 10)
		vb.add_child(top_hb)

		var icon := TextureRect.new()
		icon.texture = ItemIcons.get_structure_icon(st_id)
		icon.custom_minimum_size = Vector2(72, 72)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_hb.add_child(icon)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_hb.add_child(info_vb)

		var title := Label.new()
		title.text = str(st["name"])
		title.autowrap_mode = TextServer.AUTOWRAP_WORD
		title.add_theme_font_size_override("font_size", 14)
		title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW if affordable else UITheme.COL_TEXT)
		info_vb.add_child(title)

		var hp_l := Label.new()
		hp_l.text = "Durability: %.0f HP" % float(st["max_hp"])
		hp_l.add_theme_font_size_override("font_size", 11)
		hp_l.add_theme_color_override("font_color", UITheme.COL_MUTED)
		info_vb.add_child(hp_l)

		var cost_parts: Array[String] = []
		for k in st["cost"]:
			cost_parts.append("%s %d/%d" % [str(ItemDB.get_item(str(k)).get("name", k)).split(" ")[0], inv.get_count(str(k)), int(st["cost"][k])])
		var cost_lbl := Label.new()
		cost_lbl.text = "Cost: " + ", ".join(cost_parts)
		cost_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		cost_lbl.add_theme_font_size_override("font_size", 11)
		cost_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS if affordable else UITheme.COL_MUTED)
		vb.add_child(cost_lbl)

		var desc := Label.new()
		desc.text = str(st["description"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc.add_theme_font_size_override("font_size", 11)
		desc.add_theme_color_override("font_color", UITheme.COL_MUTED)
		vb.add_child(desc)

		var build_b := Button.new()
		build_b.text = "Select & Build"
		build_b.disabled = not affordable
		build_b.custom_minimum_size = Vector2(0, 32)
		if affordable:
			UITheme.apply_primary_button(build_b)
		var captured_id := st_id
		build_b.pressed.connect(func() -> void:
			close_ui()
			player_ref.set_build_mode(true, captured_id)
		)
		vb.add_child(build_b)

		_build_grid.add_child(card)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.055, 0.76)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1010, 640)
	center.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	var top_hb := HBoxContainer.new()
	root_vb.add_child(top_hb)

	var hdr := Label.new()
	hdr.text = "SURVIVAL PACK & WORKBENCH"
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(hdr)

	var close_b := Button.new()
	close_b.text = "Close [Tab]"
	close_b.pressed.connect(close_ui)
	top_hb.add_child(close_b)

	var status_hb := HBoxContainer.new()
	status_hb.add_theme_constant_override("separation", 16)
	root_vb.add_child(status_hb)

	_slots_lbl = Label.new()
	_slots_lbl.add_theme_font_size_override("font_size", 13)
	status_hb.add_child(_slots_lbl)

	_equip_lbl = Label.new()
	_equip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_equip_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	_equip_lbl.add_theme_font_size_override("font_size", 13)
	status_hb.add_child(_equip_lbl)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(tabs)

	# =========================================================================
	# Tab 1: Visual Grid-View Inventory + Right-Side Item Inspector
	# =========================================================================
	var inv_split := HBoxContainer.new()
	inv_split.name = "Inventory"
	inv_split.add_theme_constant_override("separation", 14)
	tabs.add_child(inv_split)

	var inv_scroll := ScrollContainer.new()
	inv_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_split.add_child(inv_scroll)

	_inv_grid = GridContainer.new()
	_inv_grid.columns = 5
	_inv_grid.add_theme_constant_override("h_separation", 8)
	_inv_grid.add_theme_constant_override("v_separation", 8)
	inv_scroll.add_child(_inv_grid)

	# Right-Side Inspector Panel
	var insp_panel := PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(280, 0)
	insp_panel.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_BORDER, Color(0.06, 0.095, 0.165, 0.95), 10))
	inv_split.add_child(insp_panel)

	var insp_vb := VBoxContainer.new()
	insp_vb.add_theme_constant_override("separation", 10)
	insp_panel.add_child(insp_vb)

	var insp_icon_frame := PanelContainer.new()
	insp_icon_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	insp_icon_frame.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_IKEA_YELLOW, Color(0.04, 0.07, 0.13, 0.95), 12))
	insp_vb.add_child(insp_icon_frame)

	_insp_icon = TextureRect.new()
	_insp_icon.custom_minimum_size = Vector2(96, 96)
	_insp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_insp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_icon_frame.add_child(_insp_icon)

	_insp_name = Label.new()
	_insp_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_insp_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_name.add_theme_font_size_override("font_size", 18)
	_insp_name.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	insp_vb.add_child(_insp_name)

	_insp_meta = Label.new()
	_insp_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_insp_meta.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_meta.add_theme_font_size_override("font_size", 12)
	_insp_meta.add_theme_color_override("font_color", UITheme.COL_MUTED)
	insp_vb.add_child(_insp_meta)

	insp_vb.add_child(UITheme.make_divider())

	_insp_desc = Label.new()
	_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_desc.add_theme_font_size_override("font_size", 13)
	insp_vb.add_child(_insp_desc)

	_insp_stats = Label.new()
	_insp_stats.autowrap_mode = TextServer.AUTOWRAP_WORD
	_insp_stats.add_theme_font_size_override("font_size", 12)
	_insp_stats.add_theme_color_override("font_color", UITheme.COL_SUCCESS)
	insp_vb.add_child(_insp_stats)

	var insp_spacer := Control.new()
	insp_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_vb.add_child(insp_spacer)

	_insp_action_btn = Button.new()
	_insp_action_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.apply_primary_button(_insp_action_btn)
	_insp_action_btn.pressed.connect(func() -> void: _perform_item_action(_selected_inv_item))
	insp_vb.add_child(_insp_action_btn)

	# =========================================================================
	# Tab 2: Visual Crafting Workbench
	# =========================================================================
	var craft_tab := VBoxContainer.new()
	craft_tab.name = "Crafting"
	craft_tab.add_theme_constant_override("separation", 8)
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 6)
	for grp in RecipeDB.get_recipe_groups():
		var fb := Button.new()
		fb.text = grp
		var g_cap := grp
		fb.pressed.connect(func() -> void:
			_active_craft_group = g_cap
			refresh()
		)
		filter_row.add_child(fb)
		_craft_filter_btns[grp] = fb
	craft_tab.add_child(filter_row)

	var craft_scroll := ScrollContainer.new()
	craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_craft_list = VBoxContainer.new()
	_craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_list.add_theme_constant_override("separation", 8)
	craft_scroll.add_child(_craft_list)
	craft_tab.add_child(craft_scroll)
	tabs.add_child(craft_tab)

	# =========================================================================
	# Tab 3: Picture-Grid Fortifications & Building
	# =========================================================================
	var build_scroll := ScrollContainer.new()
	build_scroll.name = "Fortifications & Building"
	_build_grid = GridContainer.new()
	_build_grid.columns = 3
	_build_grid.add_theme_constant_override("h_separation", 10)
	_build_grid.add_theme_constant_override("v_separation", 10)
	build_scroll.add_child(_build_grid)
	tabs.add_child(build_scroll)
