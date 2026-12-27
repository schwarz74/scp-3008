extends Node
## Registry of all harvestable furniture, warehouse racks, food stations,
## and locked storage containers.
## Encodes material tag, minimum tool tier, HP, 3D dimensions, visual style,
## and base loot tables (scaled dynamically by Yield vs. Noise vs. Speed!).

var props: Dictionary = {}


func _ready() -> void:
	_register_props()


func get_prop(prop_id: String) -> Dictionary:
	return props.get(prop_id, {})


func _register_props() -> void:
	# =========================================================================
	# LIVING ROOM & BEDROOM SHOWROOM PROPS
	# =========================================================================
	_add("cardboard_stack", {
		"name": "Flat-Pack Cardboard Stack",
		"material_tag": "cardboard",
		"min_tier": 0,
		"hp": 24.0,
		"size": Vector3(1.3, 1.0, 1.1),
		"color": Color(0.68, 0.53, 0.34),
		"shape": "crate",
		"loot": [
			{"item": "cardboard", "min": 2, "max": 4},
			{"item": "zip_ties", "min": 0, "max": 2},
		],
	})
	_add("bookshelf", {
		"name": "BILLY-Style Bookshelf",
		"material_tag": "particleboard",
		"min_tier": 0,
		"hp": 42.0,
		"size": Vector3(1.2, 2.1, 0.45),
		"color": Color(0.80, 0.67, 0.48),
		"shape": "shelf",
		"loot": [
			{"item": "particleboard", "min": 2, "max": 4},
			{"item": "screws", "min": 1, "max": 2},
		],
	})
	_add("particle_desk", {
		"name": "Showroom Office Desk",
		"material_tag": "particleboard",
		"min_tier": 0,
		"hp": 46.0,
		"size": Vector3(1.6, 0.85, 0.85),
		"color": Color(0.86, 0.83, 0.78),
		"shape": "table",
		"loot": [
			{"item": "particleboard", "min": 2, "max": 4},
			{"item": "screws", "min": 1, "max": 2},
			{"item": "tubular_steel", "min": 0, "max": 1},
		],
	})
	_add("sofa", {
		"name": "Display Section Sofa",
		"material_tag": "soft",
		"min_tier": 0,
		"hp": 48.0,
		"size": Vector3(2.2, 0.95, 1.0),
		"color": Color(0.32, 0.42, 0.54),
		"shape": "sofa",
		"loot": [
			{"item": "foam", "min": 2, "max": 4},
			{"item": "fabric", "min": 2, "max": 3},
			{"item": "particleboard", "min": 1, "max": 2},
		],
	})
	_add("curtain_rack", {
		"name": "Curtain & Rug Display Rack",
		"material_tag": "soft",
		"min_tier": 0,
		"hp": 32.0,
		"size": Vector3(1.5, 2.0, 0.55),
		"color": Color(0.72, 0.56, 0.58),
		"shape": "rack",
		"loot": [
			{"item": "fabric", "min": 3, "max": 5},
			{"item": "tubular_steel", "min": 0, "max": 1},
		],
	})
	_add("mattress_stack", {
		"name": "Display Mattress Stack",
		"material_tag": "soft",
		"min_tier": 0,
		"hp": 40.0,
		"size": Vector3(1.6, 1.1, 2.1),
		"color": Color(0.92, 0.90, 0.84),
		"shape": "bed",
		"loot": [
			{"item": "foam", "min": 3, "max": 5},
			{"item": "fabric", "min": 2, "max": 3},
		],
	})
	_add("bed_frame", {
		"name": "Hardwood Bed Frame",
		"material_tag": "wood",
		"min_tier": 0,
		"hp": 68.0,
		"size": Vector3(1.8, 1.0, 2.2),
		"color": Color(0.56, 0.37, 0.22),
		"shape": "bed",
		"loot": [
			{"item": "solid_wood", "min": 2, "max": 4},
			{"item": "screws", "min": 1, "max": 3},
			{"item": "foam", "min": 1, "max": 2},
		],
	})
	_add("wardrobe", {
		"name": "Tall Display Wardrobe",
		"material_tag": "wood",
		"min_tier": 0,
		"hp": 72.0,
		"size": Vector3(1.4, 2.2, 0.65),
		"color": Color(0.62, 0.46, 0.30),
		"shape": "shelf",
		"loot": [
			{"item": "solid_wood", "min": 2, "max": 3},
			{"item": "particleboard", "min": 2, "max": 3},
			{"item": "screws", "min": 1, "max": 3},
		],
	})
	_add("mirror_frame", {
		"name": "Mirror & Picture Frame Display",
		"material_tag": "glass",
		"min_tier": 0,
		"hp": 34.0,
		"size": Vector3(1.2, 1.8, 0.35),
		"color": Color(0.72, 0.88, 0.94),
		"shape": "mirror",
		"loot": [
			{"item": "glass", "min": 2, "max": 4},
			{"item": "particleboard", "min": 1, "max": 2},
		],
	})
	_add("allen_drop_bin", {
		"name": "Spare Assembly Parts Bin",
		"material_tag": "cardboard",
		"min_tier": 0,
		"hp": 20.0,
		"size": Vector3(0.9, 0.85, 0.9),
		"color": Color(0.14, 0.40, 0.78),
		"shape": "crate",
		"loot": [
			{"item": "allen_wrench", "min": 1, "max": 2},
			{"item": "screws", "min": 2, "max": 4},
			{"item": "cardboard", "min": 1, "max": 2},
		],
	})

	# =========================================================================
	# KITCHENS, DINING, LIGHTING & DECOR PROPS
	# =========================================================================
	_add("dining_table", {
		"name": "Oak Dining Table",
		"material_tag": "wood",
		"min_tier": 0,
		"hp": 74.0,
		"size": Vector3(2.1, 0.88, 1.15),
		"color": Color(0.52, 0.34, 0.19),
		"shape": "table",
		"loot": [
			{"item": "solid_wood", "min": 3, "max": 5},
			{"item": "screws", "min": 1, "max": 3},
		],
	})
	_add("kitchen_counter", {
		"name": "Model Kitchen Island",
		"material_tag": "hardware",
		"min_tier": 1,
		"hp": 84.0,
		"size": Vector3(2.2, 1.0, 1.0),
		"color": Color(0.86, 0.86, 0.84),
		"shape": "counter",
		"loot": [
			{"item": "solid_wood", "min": 2, "max": 3},
			{"item": "wiring_led", "min": 1, "max": 2},
			{"item": "ceramics_cast_iron", "min": 1, "max": 2},
			{"item": "screws", "min": 2, "max": 4},
		],
	})
	_add("cookware_display", {
		"name": "Cookware & Dishware Rack",
		"material_tag": "heavy_metal",
		"min_tier": 1,
		"hp": 65.0,
		"size": Vector3(1.5, 1.8, 0.6),
		"color": Color(0.32, 0.34, 0.38),
		"shape": "shelf",
		"loot": [
			{"item": "ceramics_cast_iron", "min": 2, "max": 4},
			{"item": "tubular_steel", "min": 1, "max": 2},
		],
	})
	_add("led_display", {
		"name": "Lighting & LED Display Kiosk",
		"material_tag": "wiring",
		"min_tier": 1,
		"hp": 52.0,
		"size": Vector3(1.3, 2.0, 0.65),
		"color": Color(0.95, 0.86, 0.42),
		"shape": "kiosk",
		"emissive": true,
		"loot": [
			{"item": "wiring_led", "min": 2, "max": 4},
			{"item": "glass", "min": 1, "max": 2},
			{"item": "tubular_steel", "min": 0, "max": 1},
		],
	})
	_add("potted_plant_stand", {
		"name": "Botanical Decor Plant Stand",
		"material_tag": "soft",
		"min_tier": 0,
		"hp": 36.0,
		"size": Vector3(1.3, 1.3, 1.0),
		"color": Color(0.28, 0.62, 0.30),
		"shape": "plant",
		"loot": [
			{"item": "potted_plant_soil", "min": 2, "max": 3},
			{"item": "ceramics_cast_iron", "min": 0, "max": 1},
		],
	})

	# =========================================================================
	# FOOD COURT & BISTRO HOTSPOT PROPS
	# =========================================================================
	_add("meatball_buffet", {
		"name": "Food Court Hot Buffet Counter",
		"material_tag": "cardboard",
		"min_tier": 0,
		"hp": 25.0,
		"size": Vector3(2.2, 1.05, 0.95),
		"color": Color(0.76, 0.24, 0.20),
		"shape": "counter",
		"instant_loot": true,
		"loot": [
			{"item": "swedish_meatballs", "min": 1, "max": 2},
			{"item": "hot_dog", "min": 1, "max": 2},
			{"item": "lingonberry_jam", "min": 0, "max": 2},
		],
	})
	_add("bistro_cooler", {
		"name": "Bistro Beverage & Jam Cooler",
		"material_tag": "cardboard",
		"min_tier": 0,
		"hp": 24.0,
		"size": Vector3(1.4, 1.9, 0.8),
		"color": Color(0.26, 0.56, 0.84),
		"shape": "kiosk",
		"emissive": true,
		"instant_loot": true,
		"loot": [
			{"item": "bottled_water", "min": 2, "max": 3},
			{"item": "lingonberry_jam", "min": 1, "max": 2},
		],
	})

	# =========================================================================
	# WAREHOUSE & EMPLOYEE ONLY DEEP-STORE PROPS
	# =========================================================================
	_add("flatpack_cart", {
		"name": "Flatbed Shopping Cart",
		"material_tag": "steel",
		"min_tier": 1,
		"hp": 68.0,
		"size": Vector3(1.5, 1.0, 0.85),
		"color": Color(0.68, 0.72, 0.76),
		"shape": "cart",
		"loot": [
			{"item": "tubular_steel", "min": 2, "max": 4},
			{"item": "screws", "min": 1, "max": 2},
		],
	})
	_add("taped_pallet", {
		"name": "Wrapped Warehouse Pallet",
		"material_tag": "cardboard",
		"min_tier": 0,
		"hp": 52.0,
		"size": Vector3(1.6, 1.3, 1.4),
		"color": Color(0.76, 0.62, 0.40),
		"shape": "crate",
		"loot": [
			{"item": "zip_ties", "min": 2, "max": 5},
			{"item": "cardboard", "min": 2, "max": 4},
			{"item": "solid_wood", "min": 1, "max": 3},
		],
	})
	_add("hardware_shelf", {
		"name": "Bulk Fastener & Hardware Crate",
		"material_tag": "hardware",
		"min_tier": 1,
		"hp": 60.0,
		"size": Vector3(1.4, 1.5, 0.8),
		"color": Color(0.22, 0.36, 0.58),
		"shape": "crate",
		"loot": [
			{"item": "screws", "min": 5, "max": 9},
			{"item": "allen_wrench", "min": 1, "max": 2},
			{"item": "zip_ties", "min": 1, "max": 3},
		],
	})
	_add("warehouse_rack", {
		"name": "Heavy Warehouse Steel Rack",
		"material_tag": "steel",
		"min_tier": 2,
		"hp": 115.0,
		"size": Vector3(2.5, 3.0, 1.0),
		"color": Color(0.84, 0.46, 0.14),
		"shape": "warehouse_rack",
		"loot": [
			{"item": "tubular_steel", "min": 3, "max": 6},
			{"item": "screws", "min": 3, "max": 6},
			{"item": "particleboard", "min": 2, "max": 4},
		],
	})
	_add("warehouse_office_desk", {
		"name": "Warehouse Office Tool Cabinet",
		"material_tag": "locked_door",
		"min_tier": 2,
		"hp": 90.0,
		"size": Vector3(1.5, 1.4, 0.75),
		"color": Color(0.26, 0.34, 0.44),
		"shape": "locker",
		"loot": [
			{"item": "batteries", "min": 2, "max": 4},
			{"item": "power_tool_parts", "min": 1, "max": 2},
			{"item": "wiring_led", "min": 1, "max": 3},
		],
	})
	_add("medical_cabinet", {
		"name": "Employee First Aid Cabinet",
		"material_tag": "cardboard",
		"min_tier": 0,
		"hp": 22.0,
		"size": Vector3(0.9, 1.3, 0.45),
		"color": Color(0.92, 0.94, 0.96),
		"shape": "locker",
		"instant_loot": true,
		"loot": [
			{"item": "first_aid_kit", "min": 1, "max": 2},
			{"item": "bandage", "min": 2, "max": 3},
		],
	})
	_add("staff_locker", {
		"name": "Employee Locker",
		"material_tag": "locked_door",
		"min_tier": 2,
		"hp": 80.0,
		"size": Vector3(1.0, 2.0, 0.6),
		"color": Color(0.24, 0.40, 0.64),
		"shape": "locker",
		"loot": [
			{"item": "uniform_fabric", "min": 1, "max": 2},
			{"item": "name_tag", "min": 1, "max": 1},
			{"item": "batteries", "min": 1, "max": 2},
			{"item": "bottled_water", "min": 1, "max": 2},
		],
	})
	_add("security_crate", {
		"name": "Heavy Security Steel Crate",
		"material_tag": "security_door",
		"min_tier": 3,
		"hp": 140.0,
		"size": Vector3(1.4, 1.2, 1.1),
		"color": Color(0.32, 0.24, 0.24),
		"shape": "crate",
		"loot": [
			{"item": "batteries", "min": 3, "max": 5},
			{"item": "power_tool_parts", "min": 2, "max": 3},
			{"item": "first_aid_kit", "min": 1, "max": 2},
			{"item": "tubular_steel", "min": 3, "max": 5},
		],
	})


func _add(id: String, data: Dictionary) -> void:
	var entry := data.duplicate(true)
	entry["id"] = id
	props[id] = entry
