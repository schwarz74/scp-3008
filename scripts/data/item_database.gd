extends Node
## Central registry for all resources, tools, weapons, consumables, gear, and
## buildable structures in SCP-3008.
## Adding a new item only requires appending an entry in _register_items().

enum Category {
	CORE_MATERIAL,
	HARDWARE_UTILITY,
	SPECIALTY_LOOT,
	CONSUMABLE,
	TOOL,
	WEAPON,
	EQUIPMENT,
	UTILITY_GADGET,
}

## Tool harvest tags describe what material groups a tool handles best.
## Tags: "cardboard", "soft", "particleboard", "wood", "glass", "hardware",
##       "steel", "wiring", "heavy_metal", "locked_door", "security_door"

var items: Dictionary = {}
var structures: Dictionary = {}


func _ready() -> void:
	_register_items()
	_register_structures()


func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func has_item(item_id: String) -> bool:
	return items.has(item_id)


func get_structure(structure_id: String) -> Dictionary:
	return structures.get(structure_id, {})


func get_all_structure_ids() -> Array[String]:
	var out: Array[String] = []
	for key in structures.keys():
		out.append(str(key))
	return out


func get_category_name(cat: int) -> String:
	match cat:
		Category.CORE_MATERIAL: return "Core Building Materials"
		Category.HARDWARE_UTILITY: return "Hardware & Utility"
		Category.SPECIALTY_LOOT: return "High-Tier / Specialty Loot"
		Category.CONSUMABLE: return "Consumables & Loot"
		Category.TOOL: return "Tools"
		Category.WEAPON: return "Weapons"
		Category.EQUIPMENT: return "Armor & Gear"
		Category.UTILITY_GADGET: return "Utility & Endgame"
		_: return "Misc"


func _register_items() -> void:
	# =========================================================================
	# 1. CORE BUILDING MATERIALS
	# =========================================================================
	_add("particleboard", {
		"name": "Particleboard / Plywood",
		"category": Category.CORE_MATERIAL,
		"description": "Cheap, abundant pressed wood from desks and bookshelves. Good for early barricades and shields.",
		"max_stack": 40,
		"color": Color(0.76, 0.62, 0.42),
	})
	_add("solid_wood", {
		"name": "Solid Wood / Hardwood",
		"category": Category.CORE_MATERIAL,
		"description": "Sturdy timber from bed frames and dining tables. Needed for reinforced walls, clubs, and spears.",
		"max_stack": 30,
		"color": Color(0.55, 0.36, 0.21),
	})
	_add("tubular_steel", {
		"name": "Tubular Steel / Aluminum",
		"category": Category.CORE_MATERIAL,
		"description": "Metal tubing from shopping carts, warehouse racks, and table legs. Mid-tier weapons and supports.",
		"max_stack": 25,
		"color": Color(0.72, 0.76, 0.80),
	})
	_add("fabric", {
		"name": "Fabric / Textiles",
		"category": Category.CORE_MATERIAL,
		"description": "Cloth from curtains, rugs, and bedding. Crafted into bandages, padding, rope, and backpacks.",
		"max_stack": 35,
		"color": Color(0.74, 0.68, 0.78),
	})
	_add("foam", {
		"name": "Foam & Cushioning",
		"category": Category.CORE_MATERIAL,
		"description": "Dense foam from mattresses and sofas. Used for bed insulation, blunt armor, and sound dampening.",
		"max_stack": 30,
		"color": Color(0.92, 0.87, 0.66),
	})
	_add("glass", {
		"name": "Glass & Acrylic",
		"category": Category.CORE_MATERIAL,
		"description": "Shards from mirrors and picture frames. Used for bleed weapon tips and hanging noise-trap chimes.",
		"max_stack": 30,
		"color": Color(0.68, 0.90, 0.96),
	})

	# =========================================================================
	# 2. HARDWARE & UTILITY
	# =========================================================================
	_add("screws", {
		"name": "Screws, Bolts & Brackets",
		"category": Category.HARDWARE_UTILITY,
		"description": "Fasteners recovered in small amounts from furniture or bulk in Warehouse boxes. Required for sturdy upgrades.",
		"max_stack": 60,
		"color": Color(0.55, 0.58, 0.62),
	})
	_add("zip_ties", {
		"name": "Zip Ties / Tape / Rope",
		"category": Category.HARDWARE_UTILITY,
		"description": "Packaging straps and tape from pallets. Essential for binding weapons and quick barricades.",
		"max_stack": 40,
		"color": Color(0.86, 0.80, 0.56),
	})
	_add("cardboard", {
		"name": "Cardboard",
		"category": Category.HARDWARE_UTILITY,
		"description": "Corrugated flat-pack boxes. Build hiding boxes, fire starters, and quick line-of-sight cover.",
		"max_stack": 40,
		"color": Color(0.68, 0.52, 0.34),
	})

	# =========================================================================
	# 3. HIGH-TIER / SPECIALTY LOOT (DEEP STORE DEPARTMENTS)
	# =========================================================================
	_add("wiring_led", {
		"name": "Wiring & LED Bulbs",
		"category": Category.SPECIALTY_LOOT,
		"description": "Electrical harnesses and LEDs from Lighting & Kitchens. Powers alarms, spotlights, stun batons, and the Exit Beacon.",
		"max_stack": 25,
		"color": Color(0.28, 0.82, 0.95),
	})
	_add("ceramics_cast_iron", {
		"name": "Ceramics & Cast Iron",
		"category": Category.SPECIALTY_LOOT,
		"description": "Heavy cookware and dishware from Kitchen/Dining. Craft cast iron skillets, distraction plates, and sensors.",
		"max_stack": 20,
		"color": Color(0.32, 0.34, 0.38),
	})
	_add("batteries", {
		"name": "Batteries",
		"category": Category.SPECIALTY_LOOT,
		"description": "High-capacity battery packs from Warehouse Offices. Powers Tier 3 tools, lights, alarms, and the Exit breach saw.",
		"max_stack": 20,
		"color": Color(0.95, 0.72, 0.14),
	})
	_add("power_tool_parts", {
		"name": "Power Tool Motor Parts",
		"category": Category.SPECIALTY_LOOT,
		"description": "Brushless motors and heavy blades salvaged from Warehouse Offices. Used to assemble Tier 3 power tools.",
		"max_stack": 10,
		"color": Color(0.90, 0.35, 0.16),
	})
	_add("potted_plant_soil", {
		"name": "Potted Plants & Soil",
		"category": Category.SPECIALTY_LOOT,
		"description": "Living showroom plants and potting soil from Decor. Enables sustainable indoor farming.",
		"max_stack": 15,
		"color": Color(0.30, 0.68, 0.32),
	})

	# =========================================================================
	# 4. CONSUMABLES & SIGNATURE LOOT
	# =========================================================================
	_add("swedish_meatballs", {
		"name": "Swedish Meatballs",
		"category": Category.CONSUMABLE,
		"description": "Still mysteriously warm from the Food Court buffet. Restores major hunger and a bit of health.",
		"max_stack": 10,
		"color": Color(0.62, 0.32, 0.20),
		"consumable": {"hunger": 42.0, "thirst": 2.0, "health": 10.0, "stamina": 15.0},
	})
	_add("hot_dog", {
		"name": "Bistro Hot Dog",
		"category": Category.CONSUMABLE,
		"description": "Quick bistro snack that restores hunger on the move.",
		"max_stack": 12,
		"color": Color(0.84, 0.45, 0.28),
		"consumable": {"hunger": 26.0, "thirst": -3.0, "health": 4.0, "stamina": 10.0},
	})
	_add("lingonberry_jam", {
		"name": "Lingonberry Jam",
		"category": Category.CONSUMABLE,
		"description": "Tart Swedish berry preserve. Restores hunger, thirst, and bursts stamina.",
		"max_stack": 10,
		"color": Color(0.76, 0.12, 0.24),
		"consumable": {"hunger": 18.0, "thirst": 18.0, "health": 6.0, "stamina": 35.0},
	})
	_add("bottled_water", {
		"name": "Bottled Water",
		"category": Category.CONSUMABLE,
		"description": "Clean bottled water from Bistro coolers. Restores heavy thirst.",
		"max_stack": 12,
		"color": Color(0.34, 0.72, 0.96),
		"consumable": {"hunger": 0.0, "thirst": 45.0, "health": 2.0, "stamina": 20.0},
	})
	_add("first_aid_kit", {
		"name": "First Aid Kit",
		"category": Category.CONSUMABLE,
		"description": "Sealed medical kit from Employee Only rooms. Rapidly heals severe wounds.",
		"max_stack": 5,
		"color": Color(0.92, 0.20, 0.20),
		"consumable": {"hunger": 0.0, "thirst": 0.0, "health": 65.0, "stamina": 25.0},
	})
	_add("bandage", {
		"name": "Textile Bandage",
		"category": Category.CONSUMABLE,
		"description": "Clean cloth dressing crafted from showroom curtains and bedding.",
		"max_stack": 10,
		"color": Color(0.94, 0.92, 0.88),
		"consumable": {"hunger": 0.0, "thirst": 0.0, "health": 24.0, "stamina": 5.0},
	})
	_add("grown_produce", {
		"name": "Homegrown Greens",
		"category": Category.CONSUMABLE,
		"description": "Fresh edible herbs harvested from an indoor planter box.",
		"max_stack": 15,
		"color": Color(0.42, 0.84, 0.36),
		"consumable": {"hunger": 22.0, "thirst": 15.0, "health": 8.0, "stamina": 12.0},
	})
	_add("cooked_meal", {
		"name": "Cast-Iron Bistro Feast",
		"category": Category.CONSUMABLE,
		"description": "Hearty skillet meal combining meatballs and homegrown greens. Full restoration.",
		"max_stack": 5,
		"color": Color(0.78, 0.42, 0.16),
		"consumable": {"hunger": 75.0, "thirst": 25.0, "health": 35.0, "stamina": 50.0},
	})
	_add("broken_plate", {
		"name": "Ceramic Distraction Plate",
		"category": Category.UTILITY_GADGET,
		"description": "Right-click to throw. Shatters loudly on impact, luring Staff away from your path.",
		"max_stack": 12,
		"color": Color(0.92, 0.93, 0.96),
		"throwable": true,
		"distraction_radius": 28.0,
		"hotbar_allowed": true,
	})
	_add("uniform_fabric", {
		"name": "Staff Uniform Fabric",
		"category": Category.CONSUMABLE,
		"description": "Torn yellow-and-blue polo cloth dropped by defeated SCP-3008-2 Staff.",
		"max_stack": 10,
		"color": Color(0.98, 0.84, 0.12),
	})
	_add("name_tag", {
		"name": "Staff Name Tag",
		"category": Category.CONSUMABLE,
		"description": "Blank plastic employee badge dropped by defeated Staff. Needed for a Staff Disguise.",
		"max_stack": 10,
		"color": Color(0.14, 0.38, 0.82),
	})

	# =========================================================================
	# 5. TOOL PROGRESSION (TIER 0 -> TIER 3: YIELD vs. NOISE vs. SPEED)
	# =========================================================================
	_add("bare_hands", {
		"name": "Bare Hands / Stomping",
		"category": Category.TOOL,
		"tier": 0,
		"description": "Tier 0. Smash cardboard, cushions, curtains, and cheap particleboard. Low yield, moderate noise.",
		"max_stack": 1,
		"durability": -1, # Infinite
		"color": Color(0.84, 0.68, 0.56),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 0.9,
			"damage": 12.0,
			"melee_damage": 8.0,
			"melee_range": 2.4,
			"smash_noise": 14.0,
			"smash_yield": 0.65,
			"quiet_allowed": true,
			"quiet_speed": 0.45,
			"quiet_noise": 4.0,
			"quiet_yield": 0.85,
			"can_harvest": ["cardboard", "soft", "particleboard"],
			"bonus_tags": [],
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("table_leg", {
		"name": "Broken Table Leg / Heavy Book",
		"category": Category.TOOL,
		"tier": 0,
		"description": "Tier 0 Improvised. Smashes glass and knocks loose solid wood. Moderate noise, low yield; decent club.",
		"max_stack": 1,
		"durability": 35,
		"color": Color(0.62, 0.44, 0.28),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.15,
			"damage": 20.0,
			"melee_damage": 18.0,
			"melee_range": 2.7,
			"smash_noise": 18.0,
			"smash_yield": 0.78,
			"quiet_allowed": false,
			"quiet_speed": 0.4,
			"quiet_noise": 8.0,
			"quiet_yield": 0.8,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "glass"],
			"bonus_tags": ["glass"],
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("allen_wrench", {
		"name": "Scavenged Allen Wrench",
		"category": Category.TOOL,
		"tier": 1,
		"description": "Tier 1 Disposable. Silent disassembly for intact screws and high wood yield. Slow but whisper-quiet.",
		"max_stack": 8,
		"durability": 22,
		"color": Color(0.75, 0.78, 0.84),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 0.72,
			"damage": 16.0,
			"melee_damage": 10.0,
			"melee_range": 2.3,
			"smash_noise": 5.0,
			"smash_yield": 1.25,
			"quiet_allowed": true,
			"quiet_speed": 0.75,
			"quiet_noise": 2.2,
			"quiet_yield": 1.45,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "hardware"],
			"bonus_tags": ["hardware", "wood", "particleboard"],
			"screw_bonus": 1.6,
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("makeshift_hammer", {
		"name": "Makeshift Hammer",
		"category": Category.TOOL,
		"tier": 1,
		"description": "Tier 1 Demolition. Fast solid wood and bracket breaking, but loud enough to draw Staff.",
		"max_stack": 1,
		"durability": 60,
		"color": Color(0.50, 0.46, 0.44),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.65,
			"damage": 30.0,
			"melee_damage": 24.0,
			"melee_range": 2.6,
			"smash_noise": 26.0,
			"smash_yield": 0.90,
			"quiet_allowed": false,
			"quiet_speed": 0.5,
			"quiet_noise": 14.0,
			"quiet_yield": 0.95,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "glass", "hardware"],
			"bonus_tags": ["wood", "hardware"],
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("utility_knife", {
		"name": "Glass-Shard Utility Knife",
		"category": Category.TOOL,
		"tier": 1,
		"description": "Tier 1 Precision. Clean, quiet harvesting of fabric, foam, wiring, and taped pallets. Inflicts bleed.",
		"max_stack": 1,
		"durability": 55,
		"color": Color(0.68, 0.92, 0.98),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.45,
			"damage": 22.0,
			"melee_damage": 20.0,
			"melee_range": 2.4,
			"bleed_damage": 10.0,
			"smash_noise": 6.5,
			"smash_yield": 1.15,
			"quiet_allowed": true,
			"quiet_speed": 1.25,
			"quiet_noise": 3.0,
			"quiet_yield": 1.40,
			"can_harvest": ["cardboard", "soft", "particleboard", "wiring", "glass"],
			"bonus_tags": ["soft", "wiring", "cardboard"],
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("scrap_crowbar", {
		"name": "Scrap Crowbar",
		"category": Category.TOOL,
		"tier": 2,
		"description": "Tier 2 Breach. Pries open locked Employee Only doors, crates, warehouse racks, and the Sealed Exit.",
		"max_stack": 1,
		"durability": 110,
		"color": Color(0.84, 0.24, 0.18),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.4,
			"damage": 38.0,
			"melee_damage": 32.0,
			"melee_range": 2.9,
			"smash_noise": 24.0,
			"smash_yield": 1.05,
			"quiet_allowed": true,
			"quiet_speed": 0.75,
			"quiet_noise": 10.0,
			"quiet_yield": 1.20,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "glass", "hardware", "steel", "locked_door"],
			"bonus_tags": ["locked_door", "hardware", "wood"],
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("hacksaw", {
		"name": "Improvised Hacksaw / Wire Cutters",
		"category": Category.TOOL,
		"tier": 2,
		"description": "Tier 2 Precision. Cleanly cuts tubular steel and electrical wiring with controlled noise and high yield.",
		"max_stack": 1,
		"durability": 95,
		"color": Color(0.24, 0.56, 0.84),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.25,
			"damage": 32.0,
			"melee_damage": 22.0,
			"melee_range": 2.5,
			"bleed_damage": 6.0,
			"smash_noise": 13.0,
			"smash_yield": 1.25,
			"quiet_allowed": true,
			"quiet_speed": 0.95,
			"quiet_noise": 6.5,
			"quiet_yield": 1.45,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "steel", "wiring", "hardware"],
			"bonus_tags": ["steel", "wiring"],
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("screwdriver_set", {
		"name": "Reinforced Screwdriver Set",
		"category": Category.TOOL,
		"tier": 2,
		"description": "Tier 2 Precision. Fast, high-durability silent disassembly with maximum fastener & wood yield.",
		"max_stack": 1,
		"durability": 140,
		"color": Color(0.95, 0.62, 0.14),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.35,
			"damage": 28.0,
			"melee_damage": 16.0,
			"melee_range": 2.4,
			"smash_noise": 6.0,
			"smash_yield": 1.45,
			"quiet_allowed": true,
			"quiet_speed": 1.30,
			"quiet_noise": 2.8,
			"quiet_yield": 1.70,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "hardware", "wiring", "steel"],
			"bonus_tags": ["hardware", "wood", "particleboard", "wiring"],
			"screw_bonus": 2.1,
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("cordless_drill", {
		"name": "Cordless Drill",
		"category": Category.TOOL,
		"tier": 3,
		"description": "Tier 3 Power Tool. Strips rooms in seconds with stellar yield, but its loud whine draws nearby Staff.",
		"max_stack": 1,
		"durability": 180,
		"color": Color(0.16, 0.72, 0.44),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 2.8,
			"damage": 52.0,
			"melee_damage": 26.0,
			"melee_range": 2.5,
			"smash_noise": 36.0,
			"smash_yield": 1.55,
			"quiet_allowed": true,
			"quiet_speed": 1.8,
			"quiet_noise": 20.0,
			"quiet_yield": 1.65,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "glass", "hardware", "steel", "wiring"],
			"bonus_tags": ["hardware", "wood", "steel", "particleboard"],
			"screw_bonus": 2.0,
			"sparks": false,
			"requires_battery": false,
		},
	})
	_add("angle_grinder", {
		"name": "Reciprocating Saw / Angle Grinder",
		"category": Category.TOOL,
		"tier": 3,
		"description": "Tier 3 Heavy Power Tool. Cuts cast iron, heavy steel, security doors, and the Sealed Exit. Massive noise and sparks!",
		"max_stack": 1,
		"durability": 200,
		"color": Color(0.95, 0.34, 0.12),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 3.0,
			"damage": 75.0,
			"melee_damage": 48.0,
			"melee_range": 2.7,
			"bleed_damage": 12.0,
			"smash_noise": 52.0,
			"smash_yield": 1.35,
			"quiet_allowed": false,
			"quiet_speed": 1.5,
			"quiet_noise": 38.0,
			"quiet_yield": 1.35,
			"can_harvest": ["cardboard", "soft", "particleboard", "wood", "glass", "hardware", "steel", "wiring", "heavy_metal", "locked_door", "security_door"],
			"bonus_tags": ["heavy_metal", "steel", "security_door", "locked_door"],
			"sparks": true,
			"requires_battery": false,
		},
	})

	# =========================================================================
	# 6. WEAPONS, ARMOR, UTILITY & ENDGAME GADGETS
	# =========================================================================
	_add("wood_spear", {
		"name": "Glass-Tipped Hardwood Spear",
		"category": Category.WEAPON,
		"tier": 1,
		"description": "Long-reach hardwood spear tipped with sharp mirror glass. Keeps Staff at bay and inflicts bleed.",
		"max_stack": 1,
		"durability": 75,
		"color": Color(0.64, 0.44, 0.24),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.2,
			"damage": 14.0,
			"melee_damage": 34.0,
			"melee_range": 3.7,
			"bleed_damage": 15.0,
			"smash_noise": 12.0,
			"smash_yield": 0.7,
			"quiet_allowed": false,
			"can_harvest": ["cardboard", "soft", "glass"],
			"bonus_tags": [],
			"sparks": false,
		},
	})
	_add("cast_iron_pan", {
		"name": "Cast Iron Skillet",
		"category": Category.WEAPON,
		"tier": 2,
		"description": "Heavy cast-iron frying pan. Crushing melee knockback and enables cooking Bistro Feasts in crafting.",
		"max_stack": 1,
		"durability": 140,
		"color": Color(0.20, 0.21, 0.24),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 0.95,
			"damage": 26.0,
			"melee_damage": 40.0,
			"melee_range": 2.6,
			"knockback": 7.5,
			"smash_noise": 25.0,
			"smash_yield": 0.85,
			"quiet_allowed": false,
			"can_harvest": ["cardboard", "particleboard", "glass"],
			"bonus_tags": [],
			"sparks": false,
		},
	})
	_add("stun_baton", {
		"name": "Wired Stun Baton",
		"category": Category.WEAPON,
		"tier": 3,
		"description": "Tubular steel baton wired to a high-voltage battery pack. Shocks and stuns SCP-3008-2 Staff on hit.",
		"max_stack": 1,
		"durability": 85,
		"color": Color(0.24, 0.84, 0.98),
		"hotbar_allowed": true,
		"tool_stats": {
			"speed": 1.25,
			"damage": 18.0,
			"melee_damage": 38.0,
			"melee_range": 2.8,
			"stun_duration": 2.4,
			"smash_noise": 18.0,
			"smash_yield": 0.7,
			"quiet_allowed": false,
			"can_harvest": ["cardboard", "glass"],
			"bonus_tags": [],
			"sparks": true,
		},
	})
	_add("plywood_shield", {
		"name": "Plywood Shield",
		"category": Category.EQUIPMENT,
		"equip_slot": "armor",
		"description": "Equipable improvised particleboard shield. Reduces incoming Staff melee damage by 20%.",
		"max_stack": 1,
		"color": Color(0.76, 0.60, 0.40),
		"damage_reduction": 0.20,
		"noise_reduction": 0.0,
	})
	_add("foam_armor", {
		"name": "Foam & Textile Padded Vest",
		"category": Category.EQUIPMENT,
		"equip_slot": "armor",
		"description": "Thick mattress foam bound in fabric. Reduces Staff blunt damage by 42% and dampens footsteps by 30%.",
		"max_stack": 1,
		"color": Color(0.90, 0.84, 0.62),
		"damage_reduction": 0.42,
		"noise_reduction": 0.30,
	})
	_add("fabric_backpack", {
		"name": "Stitched Textile Backpack",
		"category": Category.EQUIPMENT,
		"equip_slot": "backpack",
		"description": "Reinforced sling pack sewn from showroom rugs and straps. Adds +12 inventory slots.",
		"max_stack": 1,
		"color": Color(0.32, 0.48, 0.64),
		"bonus_slots": 12,
	})
	_add("staff_disguise", {
		"name": "Staff Uniform Disguise",
		"category": Category.EQUIPMENT,
		"equip_slot": "disguise",
		"description": "Tailored yellow Staff shirt and badge. Dramatically reduces daytime SCP-3008-2 aggro range.",
		"max_stack": 1,
		"color": Color(0.98, 0.84, 0.10),
		"day_aggro_multiplier": 0.28,
	})
	_add("exit_beacon", {
		"name": "Exit Beacon",
		"category": Category.UTILITY_GADGET,
		"description": "Endgame tracker! Hold or toggle (F) to ping louder and faster as you approach the anomalous Sealed Exit.",
		"max_stack": 1,
		"color": Color(0.18, 0.96, 0.62),
		"hotbar_allowed": true,
		"is_exit_beacon": true,
	})


func _register_structures() -> void:
	structures["barricade_plywood"] = {
		"id": "barricade_plywood",
		"name": "Plywood Barricade",
		"description": "Quick low-durability barricade to block doorways and slow Staff.",
		"max_hp": 110.0,
		"size": Vector3(2.4, 1.8, 0.28),
		"color": Color(0.75, 0.60, 0.40),
		"cost": {"particleboard": 3, "zip_ties": 1},
		"kind": "wall",
	}
	structures["wall_reinforced"] = {
		"id": "wall_reinforced",
		"name": "Reinforced Hardwood Wall",
		"description": "Sturdy solid wood wall bolted with brackets. Ideal for night fortifications and Exit holdouts.",
		"max_hp": 320.0,
		"size": Vector3(2.6, 2.4, 0.36),
		"color": Color(0.48, 0.31, 0.18),
		"cost": {"solid_wood": 4, "screws": 3, "zip_ties": 1},
		"kind": "wall",
	}
	structures["steel_scaffolding"] = {
		"id": "steel_scaffolding",
		"name": "Tubular Steel Barrier",
		"description": "Heavy metal scaffolding frame. Extremely durable defensive wall you can see over.",
		"max_hp": 450.0,
		"size": Vector3(2.6, 1.65, 0.42),
		"color": Color(0.62, 0.68, 0.74),
		"cost": {"tubular_steel": 4, "screws": 4},
		"kind": "wall",
	}
	structures["foam_sound_wall"] = {
		"id": "foam_sound_wall",
		"name": "Sound-Dampening Foam Panel",
		"description": "Reduces acoustic radius of crafting and footsteps within 6m by 45%.",
		"max_hp": 150.0,
		"size": Vector3(2.2, 2.0, 0.32),
		"color": Color(0.88, 0.83, 0.60),
		"cost": {"foam": 3, "particleboard": 2, "fabric": 1},
		"kind": "sound_dampener",
		"dampen_radius": 7.0,
		"dampen_factor": 0.55,
	}
	structures["cardboard_cover"] = {
		"id": "cardboard_cover",
		"name": "Cardboard Hiding Box",
		"description": "Disposable line-of-sight cover. Crouch near/inside it to hide from patrolling Staff.",
		"max_hp": 45.0,
		"size": Vector3(1.4, 1.5, 1.4),
		"color": Color(0.68, 0.52, 0.33),
		"cost": {"cardboard": 4, "zip_ties": 1},
		"kind": "hiding_box",
	}
	structures["noise_chime"] = {
		"id": "noise_chime",
		"name": "Hanging Glass Noise Chime",
		"description": "Early warning trap. Rattles loudly and alerts your HUD whenever Staff pass within 4m.",
		"max_hp": 40.0,
		"size": Vector3(0.6, 1.8, 0.6),
		"color": Color(0.66, 0.90, 0.96),
		"cost": {"glass": 3, "zip_ties": 2},
		"kind": "noise_chime",
		"trigger_radius": 4.2,
	}
	structures["perimeter_alarm"] = {
		"id": "perimeter_alarm",
		"name": "Wired Perimeter Alarm",
		"description": "Flashing LED strobe and siren triggered when Staff approach within 6m. Lures and warns.",
		"max_hp": 95.0,
		"size": Vector3(0.55, 1.4, 0.55),
		"color": Color(0.95, 0.25, 0.20),
		"cost": {"wiring_led": 2, "batteries": 1, "tubular_steel": 1},
		"kind": "perimeter_alarm",
		"trigger_radius": 6.5,
	}
	structures["led_spotlight"] = {
		"id": "led_spotlight",
		"name": "Battery LED Spotlight",
		"description": "Bright floodlight for dark nights and holdouts. Dazzles and slows nearby Staff.",
		"max_hp": 110.0,
		"size": Vector3(0.6, 1.9, 0.6),
		"color": Color(0.95, 0.96, 0.85),
		"cost": {"wiring_led": 2, "batteries": 1, "tubular_steel": 2},
		"kind": "spotlight",
	}
	structures["makeshift_bed"] = {
		"id": "makeshift_bed",
		"name": "Insulated Foam Bed",
		"description": "Interact during daytime to rest, restoring stamina and health.",
		"max_hp": 140.0,
		"size": Vector3(1.3, 0.65, 2.2),
		"color": Color(0.28, 0.45, 0.72),
		"cost": {"foam": 3, "fabric": 3, "solid_wood": 2},
		"kind": "bed",
	}
	structures["indoor_planter"] = {
		"id": "indoor_planter",
		"name": "Indoor Planter Box",
		"description": "Grows edible Homegrown Greens every 75 seconds for long-term store survival.",
		"max_hp": 100.0,
		"size": Vector3(1.2, 0.85, 1.2),
		"color": Color(0.32, 0.64, 0.30),
		"cost": {"potted_plant_soil": 2, "solid_wood": 2, "bottled_water": 1},
		"kind": "planter",
		"grow_time": 75.0,
	}
	structures["storage_crate"] = {
		"id": "storage_crate",
		"name": "Fortified Supply Crate",
		"description": "Reinforced storage box and waist-high barricade block.",
		"max_hp": 180.0,
		"size": Vector3(1.1, 0.95, 1.1),
		"color": Color(0.58, 0.44, 0.28),
		"cost": {"particleboard": 4, "screws": 2},
		"kind": "wall",
	}


func _add(id: String, data: Dictionary) -> void:
	var entry := data.duplicate(true)
	entry["id"] = id
	items[id] = entry
