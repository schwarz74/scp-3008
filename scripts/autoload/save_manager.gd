extends Node
## Handles saving, listing, loading, and deleting world save files.
## Save files are versioned human-readable JSON stored in user://saves/.

const SAVES_DIR := "user://saves"
const SAVE_SCHEMA_VERSION := 1

## Predefined world size presets (grid_size is measured in 12m x 12m store cells).
const WORLD_SIZE_PRESETS: Dictionary = {
	"small": {
		"label": "Small (12 x 12 — ~144m Store)",
		"grid_size": 12,
		"staff_cap": 10,
	},
	"medium": {
		"label": "Medium (20 x 20 — ~240m Store)",
		"grid_size": 20,
		"staff_cap": 18,
	},
	"large": {
		"label": "Large (30 x 30 — ~360m Store)",
		"grid_size": 30,
		"staff_cap": 28,
	},
	"huge": {
		"label": "Huge (44 x 44 — ~528m Endless)",
		"grid_size": 44,
		"staff_cap": 40,
	},
}


func _ready() -> void:
	_ensure_saves_dir()


func _ensure_saves_dir() -> void:
	if not DirAccess.dir_exists_absolute(SAVES_DIR):
		DirAccess.make_dir_recursive_absolute(SAVES_DIR)


func create_new_save_data(world_name: String, size_key: String, custom_seed: int = -1, skip_intro: bool = false, custom_grid_size: int = -1) -> Dictionary:
	var preset: Dictionary = WORLD_SIZE_PRESETS.get(size_key, WORLD_SIZE_PRESETS["medium"])
	var grid_size: int = custom_grid_size if custom_grid_size >= 10 else int(preset["grid_size"])
	var seed_val: int = custom_seed if custom_seed >= 0 else int(Time.get_unix_time_from_system()) ^ randi()
	seed_val = absi(seed_val)
	if seed_val == 0:
		seed_val = 3008

	var safe_name := world_name.strip_edges()
	if safe_name.is_empty():
		safe_name = "Store_%d" % (seed_val % 10000)

	var save_id := _slugify(safe_name) + "_" + str(Time.get_unix_time_from_system())
	var now_str := Time.get_datetime_string_from_system(false, true)

	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"save_id": save_id,
		"world_name": safe_name,
		"world_size_key": size_key,
		"grid_size": grid_size,
		"seed": seed_val,
		"created_at": now_str,
		"updated_at": now_str,
		"playtime_seconds": 0.0,
		"intro_completed": skip_intro,
		"day_number": 1,
		"cycle_time": 0.08, # Start early morning once inside store
		"is_night": false,
		"player": {
			"position": [0.0, 1.1, 0.0],
			"rotation_y": 0.0,
			"health": 100.0,
			"hunger": 100.0,
			"thirst": 100.0,
			"stamina": 100.0,
			"has_spawned_inside": skip_intro,
			"inventory": {
				"slots": [],
				"hotbar": ["bare_hands", "", "", "", "", "", "", "", ""],
				"equipped_armor": "",
				"equipped_backpack": "",
				"equipped_disguise": "",
				"active_slot": 0,
				"tool_durability": {},
			},
		},
		"world_deltas": {
			"harvested_props": {},    # prop_uid -> remaining_hp (<= 0 means removed)
			"opened_doors": {},       # door_uid -> true
			"placed_structures": [],  # Array of serialized BuildableStructure dicts
			"exit_state": {
				"discovered": false,
				"breach_started": false,
				"breach_elapsed": 0.0,
				"breach_completed": false,
			},
		},
		"stats": {
			"resources_harvested": 0,
			"structures_built": 0,
			"staff_defeated": 0,
			"items_crafted": 0,
		},
	}


func save_game(save_data: Dictionary) -> bool:
	_ensure_saves_dir()
	var save_id: String = str(save_data.get("save_id", ""))
	if save_id.is_empty():
		return false

	save_data["schema_version"] = SAVE_SCHEMA_VERSION
	save_data["updated_at"] = Time.get_datetime_string_from_system(false, true)

	var path := _get_save_path(save_id)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Failed to open save file for writing: %s" % path)
		return false

	var json_text := JSON.stringify(save_data, "\t")
	file.store_string(json_text)
	file.close()
	return true


func load_game(save_id: String) -> Dictionary:
	var path := _get_save_path(save_id)
	if not FileAccess.file_exists(path):
		push_error("SaveManager: Save file not found: %s" % path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}

	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary

	push_error("SaveManager: Corrupted save JSON in %s" % path)
	return {}


func list_saves() -> Array[Dictionary]:
	_ensure_saves_dir()
	var results: Array[Dictionary] = []
	var dir := DirAccess.open(SAVES_DIR)
	if dir == null:
		return results

	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var save_id := fname.trim_suffix(".json")
			var data := load_game(save_id)
			if not data.is_empty():
				results.append({
					"save_id": str(data.get("save_id", save_id)),
					"world_name": str(data.get("world_name", "Unnamed Store")),
					"world_size_key": str(data.get("world_size_key", "medium")),
					"grid_size": int(data.get("grid_size", 20)),
					"seed": int(data.get("seed", 0)),
					"day_number": int(data.get("day_number", 1)),
					"playtime_seconds": float(data.get("playtime_seconds", 0.0)),
					"updated_at": str(data.get("updated_at", "")),
				})
		fname = dir.get_next()
	dir.list_dir_end()

	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["updated_at"]) > str(b["updated_at"])
	)
	return results


func delete_save(save_id: String) -> bool:
	var path := _get_save_path(save_id)
	if FileAccess.file_exists(path):
		return DirAccess.remove_absolute(path) == OK
	return false


func _get_save_path(save_id: String) -> String:
	return "%s/%s.json" % [SAVES_DIR, save_id]


func _slugify(raw: String) -> String:
	var out := ""
	var lower := raw.to_lower()
	for i in range(lower.length()):
		var ch := lower[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		elif ch == " ":
			out += "_"
	if out.is_empty():
		return "store"
	return out.substr(0, mini(out.length(), 28))
