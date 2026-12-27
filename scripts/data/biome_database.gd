extends Node
## IKEA section ("biome") registry for procedural world generation.
## Each biome defines architectural palette, signage code, danger/depth bias,
## ceiling light mood, and weighted prop spawn tables.

var biomes: Dictionary = {}


func _ready() -> void:
	_register_biomes()


func get_biome(biome_id: String) -> Dictionary:
	return biomes.get(biome_id, biomes["showroom_living"])


func get_all_biome_ids() -> Array[String]:
	var out: Array[String] = []
	for key in biomes.keys():
		out.append(str(key))
	return out


func _register_biomes() -> void:
	biomes["showroom_living"] = {
		"id": "showroom_living",
		"name": "Living Rooms",
		"sign_code": "A1 — LIVING ROOMS",
		"sign_color": Color(0.08, 0.30, 0.68),
		"floor_style": "laminate_warm",
		"floor_color": Color(0.68, 0.56, 0.42),
		"wall_color": Color(0.88, 0.87, 0.84),
		"light_color": Color(1.0, 0.96, 0.88),
		"light_energy": 1.35,
		"depth_min": 0.0,
		"depth_max": 0.72,
		"weight": 2.4,
		"staff_density": 0.75,
		"props": [
			{"id": "sofa", "weight": 2.2},
			{"id": "bookshelf", "weight": 2.4},
			{"id": "particle_desk", "weight": 2.0},
			{"id": "curtain_rack", "weight": 1.5},
			{"id": "mirror_frame", "weight": 1.3},
			{"id": "cardboard_stack", "weight": 1.8},
			{"id": "flatpack_cart", "weight": 0.9},
			{"id": "allen_drop_bin", "weight": 0.8},
		],
	}

	biomes["showroom_bedroom"] = {
		"id": "showroom_bedroom",
		"name": "Bedrooms",
		"sign_code": "B2 — BEDROOMS",
		"sign_color": Color(0.10, 0.34, 0.64),
		"floor_style": "carpet_soft",
		"floor_color": Color(0.54, 0.52, 0.56),
		"wall_color": Color(0.84, 0.86, 0.90),
		"light_color": Color(0.98, 0.95, 0.90),
		"light_energy": 1.25,
		"depth_min": 0.0,
		"depth_max": 0.78,
		"weight": 2.1,
		"staff_density": 0.8,
		"props": [
			{"id": "bed_frame", "weight": 2.5},
			{"id": "mattress_stack", "weight": 2.2},
			{"id": "wardrobe", "weight": 1.8},
			{"id": "curtain_rack", "weight": 1.6},
			{"id": "mirror_frame", "weight": 1.5},
			{"id": "bookshelf", "weight": 1.2},
			{"id": "allen_drop_bin", "weight": 0.9},
		],
	}

	biomes["showroom_kitchen"] = {
		"id": "showroom_kitchen",
		"name": "Kitchens & Dining",
		"sign_code": "C3 — KITCHENS & DINING",
		"sign_color": Color(0.12, 0.38, 0.62),
		"floor_style": "tile_light",
		"floor_color": Color(0.76, 0.75, 0.72),
		"wall_color": Color(0.92, 0.92, 0.90),
		"light_color": Color(0.96, 0.98, 1.0),
		"light_energy": 1.45,
		"depth_min": 0.16,
		"depth_max": 0.88,
		"weight": 1.9,
		"staff_density": 1.0,
		"props": [
			{"id": "dining_table", "weight": 2.4},
			{"id": "kitchen_counter", "weight": 2.0},
			{"id": "cookware_display", "weight": 2.2},
			{"id": "led_display", "weight": 1.4},
			{"id": "flatpack_cart", "weight": 1.1},
			{"id": "hardware_shelf", "weight": 1.0},
		],
	}

	biomes["lighting_decor"] = {
		"id": "lighting_decor",
		"name": "Lighting & Home Decor",
		"sign_code": "D4 — LIGHTING & DECOR",
		"sign_color": Color(0.24, 0.30, 0.58),
		"floor_style": "concrete_clean",
		"floor_color": Color(0.46, 0.47, 0.50),
		"wall_color": Color(0.32, 0.33, 0.36),
		"light_color": Color(1.0, 0.92, 0.75),
		"light_energy": 1.15,
		"depth_min": 0.22,
		"depth_max": 0.92,
		"weight": 1.6,
		"staff_density": 1.05,
		"props": [
			{"id": "led_display", "weight": 2.6},
			{"id": "potted_plant_stand", "weight": 2.4},
			{"id": "mirror_frame", "weight": 1.9},
			{"id": "curtain_rack", "weight": 1.2},
			{"id": "flatpack_cart", "weight": 1.0},
			{"id": "cookware_display", "weight": 0.8},
		],
	}

	biomes["food_court"] = {
		"id": "food_court",
		"name": "Food Court & Bistro",
		"sign_code": "E5 — SWEDISH BISTRO & FOOD COURT",
		"sign_color": Color(0.76, 0.18, 0.16),
		"floor_style": "tile_bistro",
		"floor_color": Color(0.74, 0.70, 0.62),
		"wall_color": Color(0.90, 0.85, 0.76),
		"light_color": Color(1.0, 0.94, 0.80),
		"light_energy": 1.5,
		"depth_min": 0.10,
		"depth_max": 0.85,
		"weight": 1.1,
		"staff_density": 1.15,
		"props": [
			{"id": "meatball_buffet", "weight": 2.8},
			{"id": "bistro_cooler", "weight": 2.6},
			{"id": "dining_table", "weight": 1.8},
			{"id": "flatpack_cart", "weight": 1.2},
			{"id": "cookware_display", "weight": 1.1},
		],
	}

	biomes["self_serve_warehouse"] = {
		"id": "self_serve_warehouse",
		"name": "Self-Serve Warehouse",
		"sign_code": "W9 — SELF-SERVE WAREHOUSE",
		"sign_color": Color(0.86, 0.62, 0.08),
		"floor_style": "concrete_industrial",
		"floor_color": Color(0.38, 0.39, 0.41),
		"wall_color": Color(0.42, 0.43, 0.45),
		"light_color": Color(0.84, 0.90, 0.96),
		"light_energy": 0.82, # Darker industrial high-density warehouse!
		"depth_min": 0.42,
		"depth_max": 1.0,
		"weight": 2.2,
		"staff_density": 1.45,
		"props": [
			{"id": "warehouse_rack", "weight": 2.8},
			{"id": "taped_pallet", "weight": 2.2},
			{"id": "hardware_shelf", "weight": 2.0},
			{"id": "cardboard_stack", "weight": 1.8},
			{"id": "flatpack_cart", "weight": 1.5},
			{"id": "warehouse_office_desk", "weight": 1.35},
		],
	}

	biomes["employee_only"] = {
		"id": "employee_only",
		"name": "Employee Only Backroom",
		"sign_code": "STAFF ONLY — AUTHORIZED PERSONNEL",
		"sign_color": Color(0.78, 0.14, 0.14),
		"floor_style": "concrete_industrial",
		"floor_color": Color(0.34, 0.36, 0.38),
		"wall_color": Color(0.62, 0.64, 0.66),
		"light_color": Color(0.88, 0.95, 0.90),
		"light_energy": 0.95,
		"depth_min": 0.25,
		"depth_max": 0.95,
		"weight": 0.75,
		"staff_density": 1.25,
		"requires_locked_door": true,
		"props": [
			{"id": "medical_cabinet", "weight": 2.6},
			{"id": "warehouse_office_desk", "weight": 2.4},
			{"id": "staff_locker", "weight": 2.2},
			{"id": "hardware_shelf", "weight": 1.8},
			{"id": "security_crate", "weight": 1.4},
		],
	}
