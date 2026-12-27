class_name PlayerInventory
extends Node
## Manages player resource stacks, hotbar slots, tool durability, equipment
## (armor/shield, backpack, Staff disguise), crafting, and build costs.

const BASE_SLOTS := 20
const HOTBAR_SIZE := 9

## Dictionary mapping item_id -> total quantity
var items: Dictionary = {}
## Fixed 9-slot hotbar storing item_id strings (slot 0 defaults to "bare_hands")
var hotbar: Array[String] = ["bare_hands", "", "", "", "", "", "", "", ""]
var active_slot: int = 0

var equipped_armor: String = ""
var equipped_backpack: String = ""
var equipped_disguise: String = ""

## Current durability for equipped/owned tools (item_id -> remaining uses)
var tool_durability: Dictionary = {}


func _ready() -> void:
	if not items.has("bare_hands"):
		items["bare_hands"] = 1


func get_max_slots() -> int:
	var bonus := 0
	if not equipped_backpack.is_empty():
		var def := ItemDB.get_item(equipped_backpack)
		bonus = int(def.get("bonus_slots", 0))
	return BASE_SLOTS + bonus


func get_used_slot_count() -> int:
	var slots_used := 0
	for item_id in items:
		if item_id == "bare_hands":
			continue
		var qty := int(items[item_id])
		if qty <= 0:
			continue
		var def := ItemDB.get_item(item_id)
		var max_stack := maxi(1, int(def.get("max_stack", 20)))
		slots_used += int(ceil(float(qty) / float(max_stack)))
	return slots_used


func get_count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func has_item(item_id: String, count: int = 1) -> bool:
	return get_count(item_id) >= count


func add_item(item_id: String, count: int = 1) -> int:
	if count <= 0 or not ItemDB.has_item(item_id):
		return 0

	var def := ItemDB.get_item(item_id)
	var max_stack := maxi(1, int(def.get("max_stack", 20)))
	var current := get_count(item_id)

	# Respect inventory slot limit cleanly
	var current_stacks := 0 if current <= 0 else int(ceil(float(current) / float(max_stack)))
	var available_slots := maxi(0, get_max_slots() - (get_used_slot_count() - current_stacks))
	var max_total := available_slots * max_stack
	var can_add := mini(count, maxi(0, max_total - current))

	if can_add <= 0:
		GameEvents.notification_requested.emit("Inventory full! Craft a Textile Backpack or build fortifications.", "warning")
		return 0

	items[item_id] = current + can_add

	# Initialize tool durability if applicable
	var max_dur := int(def.get("durability", -1))
	if max_dur > 0 and not tool_durability.has(item_id):
		tool_durability[item_id] = max_dur

	# Auto-assign newly obtained tools/weapons/gadgets to an empty hotbar slot
	if bool(def.get("hotbar_allowed", false)) and not hotbar.has(item_id):
		for i in range(1, HOTBAR_SIZE):
			if hotbar[i].is_empty():
				hotbar[i] = item_id
				break

	GameEvents.inventory_changed.emit()
	return can_add


func remove_item(item_id: String, count: int = 1) -> bool:
	if item_id == "bare_hands":
		return false
	if get_count(item_id) < count:
		return false
	items[item_id] = get_count(item_id) - count
	if int(items[item_id]) <= 0:
		items.erase(item_id)
		tool_durability.erase(item_id)
		for i in range(1, HOTBAR_SIZE):
			if hotbar[i] == item_id:
				hotbar[i] = ""
		if equipped_armor == item_id:
			equipped_armor = ""
			GameEvents.equipment_changed.emit()
		if equipped_backpack == item_id:
			equipped_backpack = ""
			GameEvents.equipment_changed.emit()
		if equipped_disguise == item_id:
			equipped_disguise = ""
			GameEvents.equipment_changed.emit()
	GameEvents.inventory_changed.emit()
	return true


func get_active_item_id() -> String:
	var id := hotbar[clampi(active_slot, 0, HOTBAR_SIZE - 1)]
	if id.is_empty() or not has_item(id):
		return "bare_hands"
	return id


func select_hotbar_slot(idx: int) -> void:
	active_slot = clampi(idx, 0, HOTBAR_SIZE - 1)
	GameEvents.hotbar_selection_changed.emit(active_slot)


func assign_to_hotbar(slot_idx: int, item_id: String) -> void:
	if slot_idx <= 0 or slot_idx >= HOTBAR_SIZE:
		return
	for i in range(1, HOTBAR_SIZE):
		if hotbar[i] == item_id:
			hotbar[i] = ""
	hotbar[slot_idx] = item_id
	GameEvents.inventory_changed.emit()


func use_tool_durability(tool_id: String, amount: int = 1) -> void:
	var def := ItemDB.get_item(tool_id)
	var max_dur := int(def.get("durability", -1))
	if max_dur <= 0:
		return
	var cur := int(tool_durability.get(tool_id, max_dur)) - amount
	if cur <= 0:
		# Consume one stack unit (important for disposable Allen Wrenches!)
		remove_item(tool_id, 1)
		if has_item(tool_id):
			tool_durability[tool_id] = max_dur
			GameEvents.notification_requested.emit("%s wore out — switched to spare!" % str(def.get("name", tool_id)), "info")
		else:
			GameEvents.notification_requested.emit("%s broke!" % str(def.get("name", tool_id)), "warning")
	else:
		tool_durability[tool_id] = cur
		GameEvents.inventory_changed.emit()


func get_tool_durability_ratio(tool_id: String) -> float:
	var def := ItemDB.get_item(tool_id)
	var max_dur := int(def.get("durability", -1))
	if max_dur <= 0:
		return 1.0
	return clampf(float(tool_durability.get(tool_id, max_dur)) / float(max_dur), 0.0, 1.0)


func equip_item(item_id: String) -> bool:
	if not has_item(item_id):
		return false
	var def := ItemDB.get_item(item_id)
	var slot := str(def.get("equip_slot", ""))
	if slot.is_empty():
		return false
	match slot:
		"armor":
			equipped_armor = "" if equipped_armor == item_id else item_id
		"backpack":
			equipped_backpack = "" if equipped_backpack == item_id else item_id
		"disguise":
			equipped_disguise = "" if equipped_disguise == item_id else item_id
		_:
			return false
	AudioManager.play_sfx("ui_click", -3.0)
	GameEvents.equipment_changed.emit()
	GameEvents.inventory_changed.emit()
	return true


func get_damage_reduction() -> float:
	if equipped_armor.is_empty():
		return 0.0
	return float(ItemDB.get_item(equipped_armor).get("damage_reduction", 0.0))


func get_footstep_noise_multiplier() -> float:
	if equipped_armor.is_empty():
		return 1.0
	return 1.0 - float(ItemDB.get_item(equipped_armor).get("noise_reduction", 0.0))


func get_day_aggro_multiplier() -> float:
	if equipped_disguise.is_empty():
		return 1.0
	return float(ItemDB.get_item(equipped_disguise).get("day_aggro_multiplier", 1.0))


func can_craft(recipe: Dictionary) -> bool:
	var req_tool := str(recipe.get("required_tool", ""))
	if not req_tool.is_empty() and not has_item(req_tool):
		return false
	var ingredients: Dictionary = recipe.get("ingredients", {})
	for ing_id in ingredients:
		if not has_item(str(ing_id), int(ingredients[ing_id])):
			return false
	return true


func craft_recipe(recipe: Dictionary, world_ref: Node = null) -> bool:
	if not can_craft(recipe):
		return false
	var ingredients: Dictionary = recipe.get("ingredients", {})
	for ing_id in ingredients:
		remove_item(str(ing_id), int(ingredients[ing_id]))
	var res_id := str(recipe["result_id"])
	var res_count := int(recipe.get("result_count", 1))
	add_item(res_id, res_count)
	AudioManager.play_sfx("craft_done", -2.0)

	# Auto-equip freshly crafted gear if slot is open
	var def := ItemDB.get_item(res_id)
	var eq_slot := str(def.get("equip_slot", ""))
	if eq_slot == "backpack" and equipped_backpack.is_empty():
		equip_item(res_id)
	elif eq_slot == "armor" and equipped_armor.is_empty():
		equip_item(res_id)
	elif eq_slot == "disguise" and equipped_disguise.is_empty():
		equip_item(res_id)

	if world_ref and world_ref.has_method("increment_stat"):
		world_ref.call("increment_stat", "items_crafted", 1)

	GameEvents.notification_requested.emit("Crafted %dx %s" % [res_count, str(def.get("name", res_id))], "success")
	return true


func can_build(structure_id: String) -> bool:
	var st := ItemDB.get_structure(structure_id)
	if st.is_empty():
		return false
	var cost: Dictionary = st.get("cost", {})
	for item_id in cost:
		if not has_item(str(item_id), int(cost[item_id])):
			return false
	return true


func consume_for_build(structure_id: String) -> bool:
	if not can_build(structure_id):
		return false
	var st := ItemDB.get_structure(structure_id)
	var cost: Dictionary = st.get("cost", {})
	for item_id in cost:
		remove_item(str(item_id), int(cost[item_id]))
	return true


func serialize() -> Dictionary:
	var slot_list: Array = []
	for k in items:
		if k == "bare_hands":
			continue
		slot_list.append({"id": k, "count": int(items[k])})
	return {
		"slots": slot_list,
		"hotbar": hotbar.duplicate(),
		"equipped_armor": equipped_armor,
		"equipped_backpack": equipped_backpack,
		"equipped_disguise": equipped_disguise,
		"active_slot": active_slot,
		"tool_durability": tool_durability.duplicate(),
	}


func deserialize(data: Dictionary) -> void:
	items.clear()
	items["bare_hands"] = 1
	for entry in data.get("slots", []):
		var id := str(entry.get("id", ""))
		var cnt := int(entry.get("count", 0))
		if ItemDB.has_item(id) and cnt > 0:
			items[id] = cnt

	var saved_hb: Array = data.get("hotbar", [])
	hotbar = ["bare_hands", "", "", "", "", "", "", "", ""]
	for i in range(mini(saved_hb.size(), HOTBAR_SIZE)):
		hotbar[i] = str(saved_hb[i])
	if hotbar[0].is_empty():
		hotbar[0] = "bare_hands"

	equipped_armor = str(data.get("equipped_armor", ""))
	equipped_backpack = str(data.get("equipped_backpack", ""))
	equipped_disguise = str(data.get("equipped_disguise", ""))
	active_slot = clampi(int(data.get("active_slot", 0)), 0, HOTBAR_SIZE - 1)

	tool_durability.clear()
	var saved_dur: Dictionary = data.get("tool_durability", {})
	for k in saved_dur:
		tool_durability[str(k)] = int(saved_dur[k])

	GameEvents.inventory_changed.emit()
	GameEvents.equipment_changed.emit()
	GameEvents.hotbar_selection_changed.emit(active_slot)
