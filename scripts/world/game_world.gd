class_name GameWorld
extends Node3D
## Master 3D game world coordinator for SCP-3008.
## Owns procedural map generation, dynamic chunk streaming, scripted parking-lot
## intro transition, Day/Night ceiling lights, Staff population & combat detection,
## acoustic noise propagation with foam dampening, persistent fortifications, and
## full save serialization.

const CHUNK_VIEW_RADIUS := 3 # Streams a 7x7 cell window (84m x 84m) around player

var world_gen: WorldGenerator
var day_night: DayNightManager
var player: PlayerController
var world_env: WorldEnvironment
var intro_node: IntroSequence = null

var _chunks_root: Node3D
var _structures_root: Node3D
var _staff_root: Node3D

var _loaded_chunks: Dictionary = {} # Vector2i -> Node3D
var _last_player_cell: Vector2i = Vector2i(-999, -999)
var _save_data: Dictionary = {}
var _world_deltas: Dictionary = {}
var _stats: Dictionary = {}
var _intro_completed: bool = false
var _playtime_seconds: float = 0.0

var _staff_check_timer: float = 0.0
var _staff_spawn_timer: float = 0.0
var _max_staff_nearby: int = 8
var _current_biome_name: String = "Parking Lot"


func initialize_world(save_data: Dictionary) -> void:
	_save_data = save_data.duplicate(true)
	_world_deltas = _save_data.get("world_deltas", {
		"harvested_props": {},
		"opened_doors": {},
		"placed_structures": [],
		"exit_state": {},
	})
	_stats = _save_data.get("stats", {
		"resources_harvested": 0,
		"structures_built": 0,
		"staff_defeated": 0,
		"items_crafted": 0,
	})
	_intro_completed = bool(_save_data.get("intro_completed", false))
	_playtime_seconds = float(_save_data.get("playtime_seconds", 0.0))

	var seed_val := int(_save_data.get("seed", 3008))
	var grid_size := int(_save_data.get("grid_size", 20))
	var preset: Dictionary = SaveManager.WORLD_SIZE_PRESETS.get(str(_save_data.get("world_size_key", "medium")), SaveManager.WORLD_SIZE_PRESETS["medium"])
	_max_staff_nearby = clampi(int(preset.get("staff_cap", 14)) / 2, 5, 14)

	_setup_scene_containers()

	# Generate complete procedural IKEA world map
	world_gen = WorldGenerator.new()
	world_gen.generate(seed_val, grid_size)

	# During scripted intro, keep North entrance of spawn cell open so player walks straight in!
	if not _intro_completed:
		world_gen.cells[world_gen.spawn_cell]["walls"][WorldGenerator.DIR_N] = false

	# Initialize Day/Night ceiling light cycle
	day_night = DayNightManager.new()
	day_night.name = "DayNightManager"
	add_child(day_night)
	day_night.initialize(
		world_env,
		int(_save_data.get("day_number", 1)),
		float(_save_data.get("cycle_time", 0.08)),
		bool(_save_data.get("is_night", false)),
		not _intro_completed
	)

	# Spawn First-Person Player
	player = PlayerController.new()
	player.name = "Player"
	add_child(player)
	player.initialize_from_save(self, _save_data.get("player", {}))
	day_night.set_player_ref(player)

	# Restore saved fortifications & base structures
	for st_data in _world_deltas.get("placed_structures", []):
		_instantiate_saved_structure(st_data)

	# Stream initial chunks around player / spawn
	_update_streamed_chunks(world_gen.spawn_cell if not _intro_completed else world_gen.world_to_cell(player.global_position))

	# Launch scripted Parking Lot -> Infinite IKEA intro on fresh worlds!
	if not _intro_completed:
		intro_node = IntroSequence.new()
		intro_node.name = "IntroSequence"
		add_child(intro_node)
		intro_node.anomaly_triggered.connect(_on_intro_anomaly_triggered)
		intro_node.setup_intro(self, player)
	else:
		_spawn_initial_staff_near_player()

	GameManager.active_world = self
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING or player == null:
		return

	_playtime_seconds += delta

	# Keep streaming chunks centered around player's current cell
	var p_cell := world_gen.world_to_cell(player.global_position)
	if p_cell != _last_player_cell:
		_last_player_cell = p_cell
		_update_streamed_chunks(p_cell)
		_refresh_current_biome_label(p_cell)

	# Monitor Staff combat state & dynamic spawning (once inside the infinite store)
	if _intro_completed:
		_staff_check_timer += delta
		if _staff_check_timer >= 0.35:
			_staff_check_timer = 0.0
			_update_staff_alert_telemetry()

		_staff_spawn_timer += delta
		if _staff_spawn_timer >= 9.0:
			_staff_spawn_timer = 0.0
			_maintain_nearby_staff_population()


func _on_intro_anomaly_triggered() -> void:
	_intro_completed = true
	intro_node = null
	# Seal the north wall of spawn_cell behind the player so the entrance is GONE!
	world_gen.cells[world_gen.spawn_cell]["walls"][WorldGenerator.DIR_N] = true
	# Rebuild spawn cell immediately so the seamless interior wall replaces the lobby!
	if _loaded_chunks.has(world_gen.spawn_cell):
		var old_chunk: Node3D = _loaded_chunks[world_gen.spawn_cell]
		old_chunk.queue_free()
		_loaded_chunks.erase(world_gen.spawn_cell)
	_update_streamed_chunks(world_gen.world_to_cell(player.global_position))
	day_night.set_intro_active(false)
	_refresh_current_biome_label(world_gen.world_to_cell(player.global_position))
	_spawn_initial_staff_near_player()


func is_intro_active() -> bool:
	return not _intro_completed


func is_night() -> bool:
	return day_night != null and day_night.is_night


func get_exit_world_position() -> Vector3:
	return world_gen.get_exit_world_position()


func get_current_biome_name() -> String:
	return _current_biome_name


func emit_noise(world_pos: Vector3, radius: float, loudness: float, source_tag: String) -> void:
	# Check nearby Foam Sound-Dampening Panels built by the player
	var effective_radius := radius
	if source_tag != "holdout_saw" and source_tag != "alarm" and source_tag != "distraction":
		for node in get_tree().get_nodes_in_group("sound_dampeners"):
			if node is Node3D and world_pos.distance_to(node.global_position) <= 7.0:
				effective_radius *= 0.55
				break

	GameEvents.noise_emitted.emit(world_pos, effective_radius, loudness, source_tag)

	for staff in _staff_root.get_children():
		if staff is StaffEntity:
			(staff as StaffEntity).hear_noise(world_pos, effective_radius, loudness, source_tag)


func spawn_buildable_structure(structure_id: String, world_pos: Vector3, rot_y: float) -> BuildableStructure:
	var uid := "st_%d_%d" % [Time.get_ticks_msec(), randi() % 9999]
	var st := BuildableStructure.new()
	st.position = world_pos
	st.rotation.y = rot_y
	_structures_root.add_child(st)
	st.setup_structure(uid, structure_id, self)
	increment_stat("structures_built", 1)
	return st


func _instantiate_saved_structure(st_data: Dictionary) -> void:
	var st_id := str(st_data.get("structure_id", ""))
	if ItemDB.get_structure(st_id).is_empty():
		return
	var pos_arr: Array = st_data.get("pos", [0.0, 0.0, 0.0])
	var st := BuildableStructure.new()
	st.position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	st.rotation.y = float(st_data.get("rot_y", 0.0))
	_structures_root.add_child(st)
	st.setup_structure(str(st_data.get("uid", "st_saved")), st_id, self, st_data)


func record_prop_delta(prop_uid: String, remaining_hp: float) -> void:
	var map: Dictionary = _world_deltas.get("harvested_props", {})
	map[prop_uid] = remaining_hp
	_world_deltas["harvested_props"] = map


func record_door_opened(door_uid: String) -> void:
	var map: Dictionary = _world_deltas.get("opened_doors", {})
	map[door_uid] = true
	_world_deltas["opened_doors"] = map


func increment_stat(key: String, delta_val: int = 1) -> void:
	_stats[key] = int(_stats.get(key, 0)) + delta_val


func start_holdout_event(exit_pos: Vector3) -> void:
	day_night.set_holdout_alarm(true)
	spawn_holdout_wave(exit_pos)


func end_holdout_event() -> void:
	day_night.set_holdout_alarm(false)


func spawn_holdout_wave(exit_pos: Vector3) -> void:
	var current_count := _staff_root.get_child_count()
	var to_spawn := mini(3, maxi(0, 14 - current_count))
	for i in range(to_spawn):
		var angle := randf_range(0.15, PI - 0.15) # Approach from south/east/west aisles
		var dist := randf_range(16.0, 24.0)
		var spawn_pos := exit_pos + Vector3(cos(angle) * dist, 0.1, sin(angle) * dist)
		var cell := world_gen.world_to_cell(spawn_pos)
		if world_gen.is_in_bounds(cell):
			var staff := StaffEntity.new()
			_staff_root.add_child(staff)
			staff.setup_staff(self, spawn_pos, true)


func collect_save_data(base_data: Dictionary) -> Dictionary:
	var out := base_data.duplicate(true)
	out["playtime_seconds"] = _playtime_seconds
	out["intro_completed"] = _intro_completed
	out["day_number"] = day_night.day_number
	out["cycle_time"] = day_night.cycle_time
	out["is_night"] = day_night.is_night
	out["player"] = player.serialize_player()
	out["stats"] = _stats.duplicate(true)

	# Serialize all live fortifications
	var struct_list: Array = []
	for child in _structures_root.get_children():
		if child is BuildableStructure:
			struct_list.append((child as BuildableStructure).serialize())
	_world_deltas["placed_structures"] = struct_list

	# Serialize live Exit state if loaded
	for exit_node in get_tree().get_nodes_in_group("exit_door"):
		if exit_node is ExitDoorController:
			_world_deltas["exit_state"] = (exit_node as ExitDoorController).serialize_state()

	out["world_deltas"] = _world_deltas.duplicate(true)
	return out


func build_victory_stats() -> Dictionary:
	return {
		"world_name": str(_save_data.get("world_name", "SCP-3008")),
		"days_survived": day_night.day_number,
		"playtime_seconds": _playtime_seconds,
		"resources_harvested": int(_stats.get("resources_harvested", 0)),
		"structures_built": int(_stats.get("structures_built", 0)),
		"staff_defeated": int(_stats.get("staff_defeated", 0)),
		"items_crafted": int(_stats.get("items_crafted", 0)),
	}


func _update_streamed_chunks(center_cell: Vector2i) -> void:
	var wanted: Dictionary = {}
	for dy in range(-CHUNK_VIEW_RADIUS, CHUNK_VIEW_RADIUS + 1):
		for dx in range(-CHUNK_VIEW_RADIUS, CHUNK_VIEW_RADIUS + 1):
			var c := Vector2i(center_cell.x + dx, center_cell.y + dy)
			if not world_gen.is_in_bounds(c):
				continue
			# During intro, don't build cells north of spawn_cell so the parking lot is completely unobstructed!
			if not _intro_completed and c.y < world_gen.spawn_cell.y:
				continue
			wanted[c] = true

	# Unload distant chunks
	var to_unload: Array[Vector2i] = []
	for coord in _loaded_chunks:
		if not wanted.has(coord):
			to_unload.append(coord)
	for coord in to_unload:
		var node: Node3D = _loaded_chunks[coord]
		if is_instance_valid(node):
			node.queue_free()
		_loaded_chunks.erase(coord)

	# Build newly entered chunks
	for coord in wanted:
		if _loaded_chunks.has(coord):
			continue
		var cell_data := world_gen.get_cell(coord)
		if cell_data.is_empty():
			continue
		var chunk_node := ChunkBuilder.build_cell_node(
			cell_data,
			world_gen.cell_to_world(coord),
			self,
			day_night,
			_world_deltas
		)
		_chunks_root.add_child(chunk_node)
		_loaded_chunks[coord] = chunk_node


func _spawn_initial_staff_near_player() -> void:
	for _i in range(4):
		_try_spawn_single_staff(18.0, 32.0)


func _maintain_nearby_staff_population() -> void:
	# Despawn staff too far away from player so AI stays concentrated in active aisles
	for child in _staff_root.get_children():
		if child is StaffEntity and not (child as StaffEntity).force_hostile:
			if child.global_position.distance_to(player.global_position) > 54.0:
				child.queue_free()

	var target_pop := _max_staff_nearby if is_night() else maxi(4, _max_staff_nearby - 2)
	if _staff_root.get_child_count() < target_pop:
		_try_spawn_single_staff(20.0, 34.0)


func _try_spawn_single_staff(min_dist: float, max_dist: float) -> void:
	if player == null:
		return
	var angle := randf() * TAU
	var dist := randf_range(min_dist, max_dist)
	var pos := player.global_position + Vector3(cos(angle) * dist, 0.1, sin(angle) * dist)
	var cell := world_gen.world_to_cell(pos)
	if not world_gen.is_in_bounds(cell):
		return
	var cell_data := world_gen.get_cell(cell)
	if str(cell_data.get("biome", "")) == "employee_only":
		return
	var staff := StaffEntity.new()
	_staff_root.add_child(staff)
	staff.setup_staff(self, world_gen.cell_to_world(cell) + Vector3(randf_range(-2.5, 2.5), 0.1, randf_range(-2.5, 2.5)), false)


func _update_staff_alert_telemetry() -> void:
	var hostile_count := 0
	for child in _staff_root.get_children():
		if child is StaffEntity and (child as StaffEntity).is_actively_hostile():
			if child.global_position.distance_to(player.global_position) < 28.0:
				hostile_count += 1
	GameEvents.staff_alert_state_changed.emit(hostile_count, hostile_count > 0)


func _refresh_current_biome_label(cell: Vector2i) -> void:
	if not _intro_completed:
		_current_biome_name = "Parking Lot / Store Entrance"
		return
	var data := world_gen.get_cell(cell)
	if data.is_empty():
		return
	var biome := BiomeDB.get_biome(str(data["biome"]))
	_current_biome_name = "%s  (%s)" % [str(biome["name"]), str(data["aisle_label"])]


func _setup_scene_containers() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.15
	world_env.environment = env
	add_child(world_env)

	_chunks_root = Node3D.new()
	_chunks_root.name = "StreamedChunks"
	add_child(_chunks_root)

	_structures_root = Node3D.new()
	_structures_root.name = "PlayerStructures"
	add_child(_structures_root)

	_staff_root = Node3D.new()
	_staff_root.name = "StaffEntities"
	add_child(_staff_root)
