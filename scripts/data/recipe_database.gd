extends Node
## Crafting recipe registry for tools, weapons, survival gear, consumables,
## and the Exit Beacon. Structure building costs live in ItemDB.structures.

var recipes: Array[Dictionary] = []


func _ready() -> void:
	_register_recipes()


func get_recipes_by_group(group_name: String) -> Array[Dictionary]:
	if group_name == "All":
		return recipes
	var filtered: Array[Dictionary] = []
	for r in recipes:
		if str(r.get("group", "")) == group_name:
			filtered.append(r)
	return filtered


func get_recipe_groups() -> Array[String]:
	return ["All", "Tools", "Weapons & Armor", "Survival & Food", "Endgame"]


func _register_recipes() -> void:
	# =========================================================================
	# TOOLS (TIER 0 -> TIER 3)
	# =========================================================================
	_add("table_leg", "Tools", 1, {"particleboard": 2, "zip_ties": 1},
		"Improvised Tier 0 club for smashing glass and loosening solid wood.")
	_add("allen_wrench", "Tools", 2, {"screws": 2, "tubular_steel": 1},
		"Craft spare disposable hex keys for whisper-quiet high-yield disassembly.")
	_add("makeshift_hammer", "Tools", 1, {"solid_wood": 2, "screws": 3, "zip_ties": 2},
		"Tier 1 fast-breaking hammer. High speed, loud impact noise.")
	_add("utility_knife", "Tools", 1, {"glass": 2, "particleboard": 1, "zip_ties": 2},
		"Tier 1 quiet blade for clean harvesting of fabric, foam, wiring, and pallets.")
	_add("scrap_crowbar", "Tools", 1, {"tubular_steel": 3, "screws": 3, "zip_ties": 2},
		"Tier 2 heavy pry bar. Opens locked Employee Only doors, racks, and the Exit.")
	_add("hacksaw", "Tools", 1, {"tubular_steel": 2, "glass": 2, "screws": 3, "zip_ties": 1},
		"Tier 2 precision saw/cutters. Cleanly cuts tubular steel and electrical wiring.")
	_add("screwdriver_set", "Tools", 1, {"tubular_steel": 2, "solid_wood": 1, "screws": 4},
		"Tier 2 durable silent disassembly kit with maximum fastener recovery.")
	_add("cordless_drill", "Tools", 1, {"power_tool_parts": 1, "batteries": 1, "wiring_led": 2, "screws": 4},
		"Tier 3 power drill. Strips furniture in seconds at high noise cost.")
	_add("angle_grinder", "Tools", 1, {"power_tool_parts": 2, "batteries": 2, "tubular_steel": 3, "wiring_led": 2, "screws": 5},
		"Tier 3 heavy cutting saw. Cuts security doors, cast iron, and the Sealed Exit!")

	# =========================================================================
	# WEAPONS & ARMOR
	# =========================================================================
	_add("wood_spear", "Weapons & Armor", 1, {"solid_wood": 2, "glass": 2, "zip_ties": 2},
		"Long-reach spear with glass shards causing bleed damage.")
	_add("cast_iron_pan", "Weapons & Armor", 1, {"ceramics_cast_iron": 3, "screws": 2},
		"Heavy skillet weapon that also unlocks cooking Bistro Feasts.")
	_add("stun_baton", "Weapons & Armor", 1, {"tubular_steel": 2, "wiring_led": 2, "batteries": 1, "zip_ties": 2},
		"Electrified melee baton that briefly stuns aggressive Staff.")
	_add("plywood_shield", "Weapons & Armor", 1, {"particleboard": 4, "fabric": 2, "zip_ties": 2},
		"Early equipable shield reducing blunt Staff damage by 20%.")
	_add("foam_armor", "Weapons & Armor", 1, {"foam": 4, "fabric": 4, "zip_ties": 3},
		"Insulated armor reducing blunt damage by 42% and dampening footsteps.")
	_add("fabric_backpack", "Weapons & Armor", 1, {"fabric": 5, "zip_ties": 3, "screws": 1},
		"Expands carrying capacity by +12 inventory slots.")
	_add("staff_disguise", "Weapons & Armor", 1, {"uniform_fabric": 2, "name_tag": 1, "fabric": 2},
		"Signature Staff polo disguise. Drastically cuts daytime Staff aggro range.")

	# =========================================================================
	# SURVIVAL & CONSUMABLES
	# =========================================================================
	_add("bandage", "Survival & Food", 2, {"fabric": 2},
		"Wrap clean showroom fabric into healing bandages.")
	_add("broken_plate", "Survival & Food", 3, {"ceramics_cast_iron": 1},
		"Break dishware into throwable distraction plates to lure Staff away.")
	_add("cooked_meal", "Survival & Food", 1, {"swedish_meatballs": 1, "grown_produce": 1},
		"Requires a Cast Iron Skillet in inventory. Restores massive hunger, thirst, and health.",
		"cast_iron_pan")

	# =========================================================================
	# ENDGAME: FIND & PRY
	# =========================================================================
	_add("exit_beacon", "Endgame", 1, {
		"wiring_led": 3,
		"batteries": 2,
		"tubular_steel": 2,
		"ceramics_cast_iron": 2,
		"glass": 2,
	}, "Step 1 of Escaping SCP-3008: Pings louder and faster as you approach the Sealed Fire Exit!")


func _add(result_id: String, group: String, result_count: int, ingredients: Dictionary, note: String, required_tool: String = "") -> void:
	recipes.append({
		"id": "craft_" + result_id,
		"result_id": result_id,
		"result_count": result_count,
		"group": group,
		"ingredients": ingredients,
		"note": note,
		"required_tool": required_tool,
	})
