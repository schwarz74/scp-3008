class_name InventoryCraftingUI
extends Control
## Unified Inventory, Equipment, Crafting Workbench, and Fortification Blueprint UI.
## Toggle with Tab (or bound Inventory key).

signal closed()

var world_ref: GameWorld = null
var player_ref: PlayerController = null

var _slots_lbl: Label
var _equip_lbl: Label
var _inv_list: VBoxContainer
var _craft_list: VBoxContainer
var _build_list: VBoxContainer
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
	_slots_lbl.text = "Inventory Capacity: %d / %d slots" % [inv.get_used_slot_count(), inv.get_max_slots()]
	_equip_lbl.text = "Armor: %s   |   Backpack: %s   |   Disguise: %s" % [
		str(ItemDB.get_item(inv.equipped_armor).get("name", "None")) if not inv.equipped_armor.is_empty() else "None",
		str(ItemDB.get_item(inv.equipped_backpack).get("name", "None")) if not inv.equipped_backpack.is_empty() else "None",
		str(ItemDB.get_item(inv.equipped_disguise).get("name", "None")) if not inv.equipped_disguise.is_empty() else "None",
	]
	_populate_inventory(inv)
	_populate_crafting(inv)
	_populate_structures(inv)


func _populate_inventory(inv: PlayerInventory) -> void:
	for c in _inv_list.get_children():
		c.queue_free()

	var keys := inv.items.keys()
	keys.sort()
	for k in keys:
		var item_id := str(k)
		var qty := inv.get_count(item_id)
		if qty <= 0:
			continue
		var def := ItemDB.get_item(item_id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_card_style())
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)

		var title := Label.new()
		var tier_txt := " [Tier %d]" % int(def["tier"]) if def.has("tier") else ""
		title.text = "%s%s  x%d" % [str(def.get("name", item_id)), tier_txt, qty]
		title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
		vb.add_child(title)

		var desc := Label.new()
		desc.text = str(def.get("description", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UITheme.COL_MUTED)
		vb.add_child(desc)

		# Action buttons based on item type
		if def.has("consumable"):
			var use_b := Button.new()
			use_b.text = "Use / Eat"
			use_b.custom_minimum_size = Vector2(92, 32)
			use_b.pressed.connect(func() -> void:
				player_ref.consume_item(item_id)
				refresh()
			)
			hb.add_child(use_b)
		elif def.has("equip_slot"):
			var eq_b := Button.new()
			var equipped := (inv.equipped_armor == item_id or inv.equipped_backpack == item_id or inv.equipped_disguise == item_id)
			eq_b.text = "Unequip" if equipped else "Equip"
			eq_b.custom_minimum_size = Vector2(92, 32)
			eq_b.pressed.connect(func() -> void:
				inv.equip_item(item_id)
				refresh()
			)
			hb.add_child(eq_b)
		elif bool(def.get("hotbar_allowed", false)) and item_id != "bare_hands":
			var hb_b := Button.new()
			hb_b.text = "To Hotbar"
			hb_b.custom_minimum_size = Vector2(92, 32)
			hb_b.pressed.connect(func() -> void:
				# Place in next open slot or currently active non-0 slot
				var slot := maxi(1, inv.active_slot)
				for s in range(1, PlayerInventory.HOTBAR_SIZE):
					if inv.hotbar[s].is_empty() or inv.hotbar[s] == item_id:
						slot = s
						break
				inv.assign_to_hotbar(slot, item_id)
				inv.select_hotbar_slot(slot)
				AudioManager.play_sfx("ui_click", -3.0)
			)
			hb.add_child(hb_b)

		_inv_list.add_child(card)


func _populate_crafting(inv: PlayerInventory) -> void:
	for c in _craft_list.get_children():
		c.queue_free()

	for recipe in RecipeDB.get_recipes_by_group(_active_craft_group):
		var res_id := str(recipe["result_id"])
		var def := ItemDB.get_item(res_id)
		var craftable := inv.can_craft(recipe)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_SUCCESS if craftable else Color(0.24, 0.30, 0.42)))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)

		var title := Label.new()
		var cnt := int(recipe.get("result_count", 1))
		title.text = "%s%s  [%s]" % [str(def.get("name", res_id)), (" x%d" % cnt) if cnt > 1 else "", str(recipe.get("group", ""))]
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
		req_lbl.text = "Ingredients: " + ", ".join(ing_parts)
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
		craft_b.custom_minimum_size = Vector2(86, 36)
		var rec_copy: Dictionary = recipe
		craft_b.pressed.connect(func() -> void:
			inv.craft_recipe(rec_copy, world_ref)
			refresh()
		)
		hb.add_child(craft_b)

		_craft_list.add_child(card)


func _populate_structures(inv: PlayerInventory) -> void:
	for c in _build_list.get_children():
		c.queue_free()

	for st_id in ItemDB.get_all_structure_ids():
		var st := ItemDB.get_structure(st_id)
		var affordable := inv.can_build(st_id)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.make_card_style(UITheme.COL_IKEA_YELLOW if affordable else Color(0.24, 0.30, 0.42)))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)

		var title := Label.new()
		title.text = "%s  (HP: %.0f)" % [str(st["name"]), float(st["max_hp"])]
		title.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
		vb.add_child(title)

		var cost_parts: Array[String] = []
		for k in st["cost"]:
			cost_parts.append("%s %d/%d" % [str(ItemDB.get_item(str(k)).get("name", k)), inv.get_count(str(k)), int(st["cost"][k])])
		var cost_lbl := Label.new()
		cost_lbl.text = "Cost: " + ", ".join(cost_parts)
		cost_lbl.add_theme_font_size_override("font_size", 12)
		cost_lbl.add_theme_color_override("font_color", UITheme.COL_SUCCESS if affordable else UITheme.COL_MUTED)
		vb.add_child(cost_lbl)

		var desc := Label.new()
		desc.text = str(st["description"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", UITheme.COL_MUTED)
		vb.add_child(desc)

		var build_b := Button.new()
		build_b.text = "Build"
		build_b.disabled = not affordable
		build_b.custom_minimum_size = Vector2(86, 36)
		var captured_id := st_id
		build_b.pressed.connect(func() -> void:
			close_ui()
			player_ref.set_build_mode(true, captured_id)
		)
		hb.add_child(build_b)

		_build_list.add_child(card)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(960, 620)
	center.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	var top_hb := HBoxContainer.new()
	root_vb.add_child(top_hb)

	var hdr := Label.new()
	hdr.text = "SURVIVAL PACK & WORKBENCH"
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(hdr)

	var close_b := Button.new()
	close_b.text = "Close [Tab]"
	close_b.pressed.connect(close_ui)
	top_hb.add_child(close_b)

	_slots_lbl = Label.new()
	root_vb.add_child(_slots_lbl)
	_equip_lbl = Label.new()
	_equip_lbl.add_theme_color_override("font_color", UITheme.COL_IKEA_YELLOW)
	_equip_lbl.add_theme_font_size_override("font_size", 13)
	root_vb.add_child(_equip_lbl)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(tabs)

	# Tab 1: Inventory
	var inv_scroll := ScrollContainer.new()
	inv_scroll.name = "Inventory"
	_inv_list = VBoxContainer.new()
	_inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inv_list.add_theme_constant_override("separation", 6)
	inv_scroll.add_child(_inv_list)
	tabs.add_child(inv_scroll)

	# Tab 2: Crafting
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
	craft_tab.add_child(filter_row)

	var craft_scroll := ScrollContainer.new()
	craft_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_craft_list = VBoxContainer.new()
	_craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_list.add_theme_constant_override("separation", 6)
	craft_scroll.add_child(_craft_list)
	craft_tab.add_child(craft_scroll)
	tabs.add_child(craft_tab)

	# Tab 3: Fortifications & Structures
	var build_scroll := ScrollContainer.new()
	build_scroll.name = "Fortifications & Building"
	_build_list = VBoxContainer.new()
	_build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_list.add_theme_constant_override("separation", 6)
	build_scroll.add_child(_build_list)
	tabs.add_child(build_scroll)
