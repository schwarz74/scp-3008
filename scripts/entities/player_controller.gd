class_name PlayerController
extends CharacterBody3D
## First-person survival horror player controller for SCP-3008.
## Handles movement, stamina, hunger/thirst, stealth/crouching, first-person
## tool viewmodel, Yield-vs-Noise-vs-Speed harvesting, melee combat, throwable
## distractions, Exit Beacon pings, and ghost-preview fortification building.

const WALK_SPEED := 5.2
const SPRINT_SPEED := 8.1
const CROUCH_SPEED := 2.8
const JUMP_VELOCITY := 5.2
const GRAVITY := 15.5
const REACH_DISTANCE := 3.5

var inventory: PlayerInventory
var world_ref: Node = null

# Survival stats
var health: float = 100.0
var max_health: float = 100.0
var hunger: float = 100.0
var thirst: float = 100.0
var stamina: float = 100.0

# State flags
var is_crouching: bool = false
var is_hidden_in_box: bool = false
var flashlight_on: bool = false
var beacon_active: bool = false
var build_mode_active: bool = false
var selected_structure_idx: int = 0
var build_rotation_y: float = 0.0
var current_noise_level: float = 0.0

# Internals
var _head: Node3D
var _camera: Camera3D
var _ray: RayCast3D
var _flashlight: SpotLight3D
var _viewmodel_root: Node3D
var _viewmodel_container: Node3D
var _shadow_body: Node3D
var _build_ghost: MeshInstance3D
var _build_ghost_mat: Material
var _collision_shape: CollisionShape3D

var _action_cooldown: float = 0.0
var _step_timer: float = 0.0
var _bob_phase: float = 0.0
var _beacon_timer: float = 0.0
var _stats_emit_timer: float = 0.0
var _last_prompt_hash: int = 0
var _viewmodel_swing: float = 0.0
var _pitch: float = 0.0
var _hit_shake_trauma: float = 0.0
var _hit_kick_pitch: float = 0.0
var _hit_kick_roll: float = 0.0
var _structure_ids: Array[String] = []


func _ready() -> void:
	add_to_group("player")
	_structure_ids = ItemDB.get_all_structure_ids()

	inventory = PlayerInventory.new()
	inventory.name = "PlayerInventory"
	add_child(inventory)

	_build_player_rig()
	_apply_settings()

	GameEvents.settings_changed.connect(func(_sec: String) -> void: _apply_settings())
	GameEvents.hotbar_selection_changed.connect(func(_idx: int) -> void: _refresh_viewmodel())
	GameEvents.inventory_changed.connect(func() -> void: _refresh_viewmodel())


func initialize_from_save(p_world: Node, player_data: Dictionary) -> void:
	world_ref = p_world
	var pos_arr: Array = player_data.get("position", [0.0, 1.05, 0.0])
	if pos_arr.size() >= 3:
		global_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	rotation.y = float(player_data.get("rotation_y", 0.0))
	health = clampf(float(player_data.get("health", 100.0)), 1.0, max_health)
	hunger = clampf(float(player_data.get("hunger", 100.0)), 0.0, 100.0)
	thirst = clampf(float(player_data.get("thirst", 100.0)), 0.0, 100.0)
	stamina = clampf(float(player_data.get("stamina", 100.0)), 0.0, 100.0)
	inventory.deserialize(player_data.get("inventory", {}))
	_refresh_viewmodel()
	_emit_stats()


func serialize_player() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"rotation_y": rotation.y,
		"health": health,
		"hunger": hunger,
		"thirst": thirst,
		"stamina": stamina,
		"has_spawned_inside": true,
		"inventory": inventory.serialize(),
	}


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var sens := SettingsManager.mouse_sensitivity * 0.012
		rotation.y -= mm.relative.x * sens
		var y_sign := 1.0 if SettingsManager.invert_y else -1.0
		_pitch = clampf(_pitch + mm.relative.y * sens * y_sign, deg_to_rad(-82.0), deg_to_rad(82.0))
		_head.rotation.x = _pitch
		return

	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if build_mode_active:
				_cycle_structure(-1)
			else:
				inventory.select_hotbar_slot((inventory.active_slot - 1 + PlayerInventory.HOTBAR_SIZE) % PlayerInventory.HOTBAR_SIZE)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if build_mode_active:
				_cycle_structure(1)
			else:
				inventory.select_hotbar_slot((inventory.active_slot + 1) % PlayerInventory.HOTBAR_SIZE)

	for i in range(1, 10):
		if event.is_action_pressed("hotbar_%d" % i):
			if build_mode_active:
				set_build_mode(false)
			inventory.select_hotbar_slot(i - 1)
			return

	if event.is_action_pressed("rotate_build") and build_mode_active:
		build_rotation_y += PI * 0.25
		AudioManager.play_sfx("ui_click", -6.0)
	elif event.is_action_pressed("toggle_beacon"):
		_toggle_flashlight_or_beacon()
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("primary_action"):
		if build_mode_active:
			_try_place_structure()
		else:
			_try_primary_action(false)
	elif event.is_action_pressed("secondary_action"):
		if build_mode_active:
			set_build_mode(false)
		else:
			_try_secondary_action()
	elif event.is_action_pressed("quick_save"):
		GameManager.save_active_game()


func _physics_process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	var input_enabled := (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED) or (DisplayServer.get_name() == "headless")
	_action_cooldown = maxf(0.0, _action_cooldown - delta)
	current_noise_level = move_toward(current_noise_level, 0.0, delta * 0.85)
	GameEvents.player_noise_level_changed.emit(current_noise_level)

	# Continuous hold harvesting/attacking when holding LMB or RMB
	if input_enabled and not build_mode_active and _action_cooldown <= 0.0:
		if Input.is_action_pressed("primary_action"):
			_try_primary_action(false)
		elif Input.is_action_pressed("secondary_action") and not _active_item_is_throwable():
			_try_secondary_action()

	_process_movement(delta, input_enabled)
	_process_survival_needs(delta)
	_process_hiding_check()
	_process_exit_beacon(delta)
	_update_interaction_ray()
	_update_build_ghost()
	_update_viewmodel_anim(delta)
	_update_camera_hit_feedback(delta)

	_stats_emit_timer += delta
	if _stats_emit_timer >= 0.15:
		_stats_emit_timer = 0.0
		_emit_stats()


func _process_movement(delta: float, input_enabled: bool) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	var move_input := Vector2.ZERO
	var wants_sprint := false
	if input_enabled:
		move_input.x = Input.get_axis("move_left", "move_right")
		move_input.y = Input.get_axis("move_forward", "move_backward")
		is_crouching = Input.is_action_pressed("crouch")
		wants_sprint = Input.is_action_pressed("sprint") and not is_crouching and move_input.y < -0.1 and stamina > 4.0
		if Input.is_action_just_pressed("jump") and is_on_floor() and not is_crouching and stamina > 8.0:
			velocity.y = JUMP_VELOCITY
			stamina = maxf(0.0, stamina - 8.0)

	var dir := (transform.basis * Vector3(move_input.x, 0.0, move_input.y)).normalized()
	var target_speed := CROUCH_SPEED if is_crouching else (SPRINT_SPEED if wants_sprint else WALK_SPEED)
	if hunger <= 5.0 or thirst <= 5.0:
		target_speed *= 0.78

	if dir.length() > 0.05:
		velocity.x = lerpf(velocity.x, dir.x * target_speed, delta * 12.0)
		velocity.z = lerpf(velocity.z, dir.z * target_speed, delta * 12.0)
	else:
		velocity.x = lerpf(velocity.x, 0.0, delta * 14.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 14.0)

	# Stamina drain / recovery
	if wants_sprint and dir.length() > 0.1:
		stamina = maxf(0.0, stamina - 18.0 * delta)
	else:
		var regen := 16.0 if dir.length() < 0.1 else 8.5
		if thirst < 15.0:
			regen *= 0.5
		stamina = minf(100.0, stamina + regen * delta)

	# Smooth eye height crouch transition (and crouch-scale the player's shadow body!)
	var target_eye := 1.02 if is_crouching else 1.62
	_head.position.y = lerpf(_head.position.y, target_eye, delta * 10.0)
	if _shadow_body:
		_shadow_body.scale.y = lerpf(_shadow_body.scale.y, 0.65 if is_crouching else 1.0, delta * 10.0)

	move_and_slide()

	# Footstep SFX, head bob, and stealth noise emission
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.6:
		var step_interval := 0.34 if wants_sprint else (0.72 if is_crouching else 0.50)
		_step_timer += delta
		if SettingsManager.head_bob_enabled:
			_bob_phase += delta * horiz_speed * 1.8
			_camera.position.y = sin(_bob_phase) * (0.045 if wants_sprint else 0.025)
		if _step_timer >= step_interval:
			_step_timer = 0.0
			var noise_mult := inventory.get_footstep_noise_multiplier()
			var step_radius := (15.5 if wants_sprint else (2.5 if is_crouching else 7.5)) * noise_mult
			var step_db := -3.0 if wants_sprint else (-16.0 if is_crouching else -9.0)
			var sfx_id := "footstep_asphalt" if global_position.z < -13.0 else "footstep_concrete"
			AudioManager.play_sfx(sfx_id, step_db, randf_range(0.88, 1.12))
			if step_radius > 3.2:
				_register_player_noise(step_radius, clampf(step_radius / 35.0, 0.08, 0.55), "footstep")
	else:
		_camera.position.y = lerpf(_camera.position.y, 0.0, delta * 8.0)


func _process_survival_needs(delta: float) -> void:
	# Pause survival drain during the outdoor parking lot intro
	if world_ref and world_ref.has_method("is_intro_active") and bool(world_ref.call("is_intro_active")):
		return
	var mult := float(SettingsManager.get_difficulty_multipliers().get("needs_rate", 1.0))
	hunger = maxf(0.0, hunger - 0.14 * mult * delta)
	thirst = maxf(0.0, thirst - 0.20 * mult * delta)

	if hunger <= 0.0 or thirst <= 0.0:
		take_damage(1.8 * delta, "Starvation / Dehydration inside SCP-3008", true)


func _process_hiding_check() -> void:
	is_hidden_in_box = false
	if not is_crouching:
		return
	for box in get_tree().get_nodes_in_group("hiding_boxes"):
		if box is Node3D and global_position.distance_to(box.global_position) < 1.35:
			is_hidden_in_box = true
			break


func _process_exit_beacon(delta: float) -> void:
	var holding_beacon := inventory.get_active_item_id() == "exit_beacon"
	var active := (beacon_active or holding_beacon) and inventory.has_item("exit_beacon")
	if not active or world_ref == null or not world_ref.has_method("get_exit_world_position"):
		return

	var exit_pos: Vector3 = world_ref.call("get_exit_world_position")
	var to_exit := exit_pos - global_position
	var dist := Vector2(to_exit.x, to_exit.z).length()
	var max_range := maxf(80.0, float(world_ref.world_gen.grid_size) * WorldGenerator.CELL_SIZE * 0.75)
	var signal_strength := clampf(1.0 - (dist / max_range), 0.05, 1.0)

	# Compute relative bearing angle for HUD compass arrow
	var forward := Vector2(-global_transform.basis.z.x, -global_transform.basis.z.z).normalized()
	var target_dir := Vector2(to_exit.x, to_exit.z).normalized()
	var bearing := forward.angle_to(target_dir)

	var interval := lerpf(2.2, 0.26, signal_strength)
	_beacon_timer += delta
	if _beacon_timer >= interval:
		_beacon_timer = 0.0
		var pitch := lerpf(0.72, 1.85, signal_strength)
		var vol := lerpf(-12.0, 0.0, signal_strength)
		AudioManager.play_sfx("beacon_ping", vol, pitch)
		GameEvents.exit_beacon_ping.emit(dist, bearing, signal_strength)


func _try_primary_action(quiet_mode: bool) -> void:
	if _action_cooldown > 0.0:
		return
	var tool_id := inventory.get_active_item_id()
	var tool_def := ItemDB.get_item(tool_id)
	var stats: Dictionary = tool_def.get("tool_stats", {})
	var spd := float(stats.get("quiet_speed", 0.75)) if quiet_mode else float(stats.get("speed", 1.0))
	_action_cooldown = clampf(0.55 / maxf(spd, 0.35), 0.16, 0.85)
	_viewmodel_swing = 1.0

	if not _ray.is_colliding():
		AudioManager.play_sfx("smash_soft", -10.0, 1.25)
		return

	var collider := _ray.get_collider()
	if collider == null:
		return

	# 1. Melee attack against SCP-3008-2 Staff
	if collider is Node3D and (collider as Node3D).is_in_group("staff") and collider.has_method("take_damage"):
		var staff_node := collider as Node3D
		var dmg := float(stats.get("melee_damage", 10.0))
		var bleed := float(stats.get("bleed_damage", 0.0))
		var stun := float(stats.get("stun_duration", 0.0))
		var kb := float(stats.get("knockback", 3.5))
		var push_dir: Vector3 = (staff_node.global_position - global_position).normalized()
		staff_node.call("take_damage", dmg, bleed, stun, push_dir * kb, self)
		inventory.use_tool_durability(tool_id, 1)
		AudioManager.play_sfx("staff_hit", 0.0, randf_range(0.9, 1.1))
		_register_player_noise(16.0, 0.55, "combat")
		return

	# 2. Harvesting Furniture / Props / Locked Employee Doors
	if collider is HarvestableProp:
		var res: Dictionary = (collider as HarvestableProp).apply_harvest_hit(tool_id, quiet_mode, inventory)
		if bool(res.get("hit", false)):
			inventory.use_tool_durability(tool_id, 1)
			var noise := float(res.get("noise", 8.0))
			current_noise_level = maxf(current_noise_level, clampf(noise / 45.0, 0.1, 1.0))
		return

	# 3. Interacting with Exit Door directly using tool
	if collider.has_method("try_interact"):
		collider.call("try_interact", self, inventory)


func _try_secondary_action() -> void:
	var active_id := inventory.get_active_item_id()
	var def := ItemDB.get_item(active_id)

	# Throw Ceramic Distraction Plate!
	if bool(def.get("throwable", false)):
		if _action_cooldown > 0.0:
			return
		_action_cooldown = 0.55
		inventory.remove_item(active_id, 1)
		var proj := ThrownDistraction.new()
		get_tree().current_scene.add_child(proj)
		var throw_dir := -_camera.global_transform.basis.z
		proj.launch(_camera.global_position + throw_dir * 0.7, throw_dir, 14.5, float(def.get("distraction_radius", 28.0)), world_ref)
		AudioManager.play_sfx("knife_cut", -5.0, 1.3)
		return

	# Otherwise: Quiet Disassembly mode!
	_try_primary_action(true)


func _try_interact() -> void:
	if not _ray.is_colliding():
		return
	var col := _ray.get_collider()
	if col == null:
		return

	if col.has_method("try_interact"):
		col.call("try_interact", self, inventory)
	elif col is BuildableStructure:
		(col as BuildableStructure).interact(self, inventory)
	elif col is HarvestableProp and (col as HarvestableProp).instant_loot:
		(col as HarvestableProp).apply_harvest_hit(inventory.get_active_item_id(), true, inventory)


func consume_item(item_id: String) -> bool:
	if not inventory.has_item(item_id):
		return false
	var def := ItemDB.get_item(item_id)
	var cons: Dictionary = def.get("consumable", {})
	if cons.is_empty():
		return false

	inventory.remove_item(item_id, 1)
	health = clampf(health + float(cons.get("health", 0.0)), 0.0, max_health)
	hunger = clampf(hunger + float(cons.get("hunger", 0.0)), 0.0, 100.0)
	thirst = clampf(thirst + float(cons.get("thirst", 0.0)), 0.0, 100.0)
	stamina = clampf(stamina + float(cons.get("stamina", 0.0)), 0.0, 100.0)

	if float(cons.get("health", 0.0)) >= 20.0 and float(cons.get("hunger", 0.0)) == 0.0:
		AudioManager.play_sfx("heal_wrap", -2.0)
	elif float(cons.get("thirst", 0.0)) >= 30.0:
		AudioManager.play_sfx("drink_gulp", -2.0)
	else:
		AudioManager.play_sfx("eat_crunch", -2.0)

	GameEvents.notification_requested.emit("Used %s" % str(def.get("name", item_id)), "success")
	_emit_stats()
	return true


func take_damage(amount: float, reason: String = "Overwhelmed by SCP-3008-2 Staff", silent: bool = false, source_pos: Vector3 = Vector3.INF) -> void:
	var reduction := inventory.get_damage_reduction() if not silent else 0.0
	var final_dmg := amount * (1.0 - reduction)
	health = maxf(0.0, health - final_dmg)
	if not silent:
		AudioManager.play_sfx("player_hurt", 1.5, randf_range(0.90, 1.08))
		_hit_shake_trauma = minf(1.0, _hit_shake_trauma + 0.78)
		_hit_kick_pitch = clampf(_hit_kick_pitch + 0.095, -0.22, 0.22)
		_hit_kick_roll = randf_range(-0.11, 0.11)

		var hit_angle := 0.0
		var has_dir := false
		if source_pos != Vector3.INF:
			has_dir = true
			var to_src := source_pos - global_position
			var flat_src := Vector2(to_src.x, to_src.z)
			if flat_src.length() > 0.05:
				var forward := Vector2(-global_transform.basis.z.x, -global_transform.basis.z.z).normalized()
				hit_angle = forward.angle_to(flat_src.normalized())
				# Crisp knockback shove away from the attacking Staff
				var push := Vector3(-flat_src.normalized().x, 0.0, -flat_src.normalized().y)
				velocity.x += push.x * 5.6
				velocity.z += push.z * 5.6
				if is_on_floor():
					velocity.y = maxf(velocity.y, 2.2)

		GameEvents.player_damaged.emit(final_dmg, hit_angle, has_dir)
	_emit_stats()
	if health <= 0.0:
		GameManager.trigger_game_over(reason)


func _update_camera_hit_feedback(delta: float) -> void:
	if _camera == null:
		return
	_hit_shake_trauma = maxf(0.0, _hit_shake_trauma - delta * 2.4)
	_hit_kick_pitch = lerpf(_hit_kick_pitch, 0.0, delta * 9.5)
	_hit_kick_roll = lerpf(_hit_kick_roll, 0.0, delta * 8.5)
	var shake := _hit_shake_trauma * _hit_shake_trauma
	var jitter_x := randf_range(-1.0, 1.0) * 0.055 * shake
	var jitter_y := randf_range(-1.0, 1.0) * 0.045 * shake
	_camera.rotation.x = _hit_kick_pitch + jitter_y
	_camera.rotation.z = _hit_kick_roll + jitter_x
	_camera.position.x = jitter_x * 0.8


func rest_recover(hp_gain: float, stam_gain: float) -> void:
	health = minf(max_health, health + hp_gain)
	stamina = minf(100.0, stamina + stam_gain)
	_emit_stats()


func set_build_mode(active: bool, structure_id: String = "") -> void:
	build_mode_active = active
	if not structure_id.is_empty():
		var idx := _structure_ids.find(structure_id)
		if idx >= 0:
			selected_structure_idx = idx
	if _build_ghost:
		_build_ghost.visible = build_mode_active
	var cur_id := get_selected_structure_id()
	GameEvents.build_mode_changed.emit(build_mode_active, cur_id)


func get_selected_structure_id() -> String:
	if _structure_ids.is_empty():
		return "barricade_plywood"
	return _structure_ids[clampi(selected_structure_idx, 0, _structure_ids.size() - 1)]


func _cycle_structure(delta_idx: int) -> void:
	if _structure_ids.is_empty():
		return
	selected_structure_idx = (selected_structure_idx + delta_idx + _structure_ids.size()) % _structure_ids.size()
	AudioManager.play_sfx("ui_click", -7.0)
	GameEvents.build_mode_changed.emit(true, get_selected_structure_id())


func _try_place_structure() -> void:
	var st_id := get_selected_structure_id()
	if not inventory.can_build(st_id):
		GameEvents.notification_requested.emit("Missing materials for %s!" % str(ItemDB.get_structure(st_id).get("name", st_id)), "warning")
		return
	var place_pos := _get_build_target_position()
	if place_pos == Vector3.INF:
		return

	if not inventory.consume_for_build(st_id):
		return

	if world_ref and world_ref.has_method("spawn_buildable_structure"):
		world_ref.call("spawn_buildable_structure", st_id, place_pos, build_rotation_y)
		AudioManager.play_sfx("build_place", 0.0)
		_register_player_noise(15.0, 0.45, "build")
		GameEvents.notification_requested.emit("Built %s" % str(ItemDB.get_structure(st_id).get("name", st_id)), "success")


func _get_build_target_position() -> Vector3:
	var forward := -_camera.global_transform.basis.z
	var flat_fwd := Vector3(forward.x, 0.0, forward.z).normalized()
	if flat_fwd.length() < 0.01:
		flat_fwd = -global_transform.basis.z
	var pos := global_position + flat_fwd * 3.1
	pos.y = 0.0
	# Subtle 0.5m snap for neat fortification walls
	pos.x = round(pos.x * 2.0) * 0.5
	pos.z = round(pos.z * 2.0) * 0.5
	return pos


func _update_build_ghost() -> void:
	if _build_ghost == null or not build_mode_active:
		return
	var st_id := get_selected_structure_id()
	var def := ItemDB.get_structure(st_id)
	var sz: Vector3 = def.get("size", Vector3(2.0, 1.6, 0.3))
	var bm := _build_ghost.mesh as BoxMesh
	if bm:
		bm.size = sz
	var target := _get_build_target_position()
	_build_ghost.global_position = target + Vector3(0.0, sz.y * 0.5, 0.0)
	_build_ghost.rotation.y = build_rotation_y

	var affordable := inventory.can_build(st_id)
	var ghost_col := Color(0.20, 0.92, 0.48, 0.45) if affordable else Color(0.96, 0.22, 0.22, 0.45)
	if _build_ghost_mat is ShaderMaterial:
		(_build_ghost_mat as ShaderMaterial).set_shader_parameter("tint_color", ghost_col)
	elif _build_ghost_mat is StandardMaterial3D:
		(_build_ghost_mat as StandardMaterial3D).albedo_color = ghost_col


func _update_interaction_ray() -> void:
	var prompt: Dictionary = {}
	if not build_mode_active and _ray.is_colliding():
		var col := _ray.get_collider()
		if col is HarvestableProp:
			prompt = (col as HarvestableProp).get_interaction_prompt(inventory.get_active_item_id())
		elif col is BuildableStructure:
			prompt = (col as BuildableStructure).get_interaction_prompt()
		elif col and col.has_method("get_interaction_prompt"):
			prompt = col.call("get_interaction_prompt", inventory)
		elif col and col.is_in_group("staff"):
			prompt = {
				"title": "SCP-3008-2 (Store Staff)",
				"subtitle": "[LMB] Strike with %s" % str(ItemDB.get_item(inventory.get_active_item_id()).get("name", "Hands")),
				"hp_ratio": col.get_hp_ratio() if col.has_method("get_hp_ratio") else 1.0,
				"blocked": false,
			}

	var h := hash(prompt)
	if h != _last_prompt_hash:
		_last_prompt_hash = h
		GameEvents.interaction_prompt_changed.emit(prompt)


func _toggle_flashlight_or_beacon() -> void:
	if inventory.get_active_item_id() == "exit_beacon" or (inventory.has_item("exit_beacon") and Input.is_key_pressed(KEY_SHIFT)):
		beacon_active = not beacon_active
		AudioManager.play_sfx("beacon_ping" if beacon_active else "ui_click", -3.0)
		GameEvents.notification_requested.emit("Exit Beacon %s" % ("ACTIVE — Follow stronger pings!" if beacon_active else "OFF"), "info")
	else:
		flashlight_on = not flashlight_on
		_flashlight.visible = flashlight_on
		AudioManager.play_sfx("ui_click", -3.0)


func _active_item_is_throwable() -> bool:
	return bool(ItemDB.get_item(inventory.get_active_item_id()).get("throwable", false))


func _register_player_noise(radius: float, loudness: float, tag: String) -> void:
	current_noise_level = maxf(current_noise_level, loudness)
	if world_ref and world_ref.has_method("emit_noise"):
		world_ref.call("emit_noise", global_position, radius, loudness, tag)
	else:
		GameEvents.noise_emitted.emit(global_position, radius, loudness, tag)


func _emit_stats() -> void:
	GameEvents.player_stats_changed.emit({
		"health": health,
		"max_health": max_health,
		"hunger": hunger,
		"thirst": thirst,
		"stamina": stamina,
		"is_crouching": is_crouching,
		"is_hidden": is_hidden_in_box,
		"disguise_active": not inventory.equipped_disguise.is_empty(),
		"flashlight_on": flashlight_on,
		"beacon_active": beacon_active or (inventory.get_active_item_id() == "exit_beacon"),
	})


func _apply_settings() -> void:
	if _camera:
		_camera.fov = SettingsManager.fov


func _refresh_viewmodel() -> void:
	if _viewmodel_container == null:
		return
	for c in _viewmodel_container.get_children():
		c.queue_free()

	var id := inventory.get_active_item_id()
	var def := ItemDB.get_item(id)
	var col: Color = def.get("color", Color(0.8, 0.7, 0.6))
	var wood_m := ProceduralTextures.get_wood_material(Color(0.58, 0.39, 0.22))
	var steel_m := ProceduralTextures.get_metal_material(Color(0.78, 0.82, 0.86), 0.26, 0.85)
	var dark_m := ProceduralTextures.get_metal_material(Color(0.20, 0.22, 0.26), 0.42, 0.72)

	match id:
		"bare_hands":
			# Rounded forearm + hand
			var skin_m := ProceduralTextures.get_colored_material(Color(0.85, 0.69, 0.58), 0.75)
			_vm_capsule(0.048, 0.26, Vector3(0.0, -0.02, 0.08), skin_m, Vector3(PI * 0.5, 0.0, 0.0))
			_vm_box(Vector3(0.095, 0.085, 0.11), Vector3(0.0, 0.0, -0.07), skin_m)
		"allen_wrench":
			# Iconic L-shaped silver hex key!
			_vm_cyl(0.014, 0.014, 0.34, Vector3(0.0, 0.0, -0.08), steel_m, Vector3(PI * 0.5, 0.0, 0.0), 6)
			_vm_cyl(0.014, 0.014, 0.14, Vector3(-0.06, 0.0, -0.24), steel_m, Vector3(0.0, 0.0, PI * 0.5), 6)
		"makeshift_hammer":
			_vm_cyl(0.020, 0.024, 0.44, Vector3(0.0, -0.04, -0.06), wood_m, Vector3(0.35, 0.0, 0.0), 10)
			_vm_box(Vector3(0.065, 0.065, 0.18), Vector3(0.0, 0.16, -0.15), dark_m)
			_vm_cyl(0.032, 0.032, 0.06, Vector3(0.0, 0.16, -0.24), steel_m, Vector3(PI * 0.5, 0.0, 0.0), 12)
		"utility_knife":
			_vm_box(Vector3(0.038, 0.042, 0.18), Vector3(0.0, -0.02, 0.02), wood_m)
			_vm_box(Vector3(0.012, 0.052, 0.20), Vector3(0.0, 0.0, -0.16), ProceduralTextures.get_colored_material(Color(0.68, 0.94, 1.0), 0.08, 0.4))
		"scrap_crowbar":
			var red_m := ProceduralTextures.get_metal_material(Color(0.84, 0.22, 0.16), 0.38, 0.65)
			_vm_cyl(0.018, 0.018, 0.56, Vector3(0.0, 0.0, -0.12), red_m, Vector3(PI * 0.44, 0.0, 0.0), 8)
			_vm_box(Vector3(0.045, 0.022, 0.11), Vector3(0.0, 0.06, -0.40), steel_m)
		"hacksaw":
			var blue_m := ProceduralTextures.get_metal_material(Color(0.18, 0.52, 0.84), 0.35, 0.65)
			_vm_box(Vector3(0.04, 0.12, 0.10), Vector3(0.0, -0.04, 0.06), ProceduralTextures.get_colored_material(Color(0.95, 0.66, 0.16), 0.5))
			_vm_box(Vector3(0.024, 0.024, 0.44), Vector3(0.0, 0.09, -0.16), blue_m)
			_vm_box(Vector3(0.010, 0.026, 0.42), Vector3(0.0, -0.02, -0.16), steel_m)
		"cordless_drill":
			var grn_m := ProceduralTextures.get_metal_material(Color(0.14, 0.72, 0.42), 0.36, 0.4)
			_vm_box(Vector3(0.08, 0.11, 0.22), Vector3(0.0, 0.04, -0.06), grn_m)
			_vm_box(Vector3(0.06, 0.15, 0.07), Vector3(0.0, -0.08, 0.01), grn_m)
			_vm_box(Vector3(0.09, 0.06, 0.12), Vector3(0.0, -0.17, 0.01), dark_m)
			_vm_cyl(0.032, 0.022, 0.08, Vector3(0.0, 0.04, -0.20), dark_m, Vector3(PI * 0.5, 0.0, 0.0), 12)
			_vm_cyl(0.008, 0.008, 0.14, Vector3(0.0, 0.04, -0.29), steel_m, Vector3(PI * 0.5, 0.0, 0.0), 8)
		"angle_grinder":
			var org_m := ProceduralTextures.get_metal_material(Color(0.95, 0.34, 0.12), 0.32, 0.5)
			_vm_cyl(0.046, 0.048, 0.28, Vector3(0.0, 0.0, -0.02), org_m, Vector3(PI * 0.5, 0.0, 0.0), 14)
			_vm_cyl(0.12, 0.12, 0.015, Vector3(0.0, -0.02, -0.22), steel_m, Vector3(0.0, 0.0, PI * 0.5), 20)
			_vm_box(Vector3(0.07, 0.12, 0.16), Vector3(0.0, 0.04, -0.21), dark_m)
		"wood_spear":
			_vm_cyl(0.018, 0.020, 0.88, Vector3(0.0, -0.02, -0.20), wood_m, Vector3(PI * 0.46, 0.0, 0.0), 10)
			_vm_cyl(0.002, 0.036, 0.20, Vector3(0.0, 0.05, -0.72), ProceduralTextures.get_colored_material(Color(0.68, 0.94, 1.0), 0.08, 0.45), Vector3(-PI * 0.5, 0.0, 0.0), 6)
		"cast_iron_pan":
			_vm_cyl(0.018, 0.020, 0.22, Vector3(0.0, 0.0, 0.02), dark_m, Vector3(PI * 0.5, 0.0, 0.0), 10)
			_vm_cyl(0.15, 0.13, 0.045, Vector3(0.0, 0.0, -0.20), dark_m, Vector3.ZERO, 20)
		"stun_baton":
			var spark_m := ProceduralTextures.get_colored_material(Color(0.24, 0.88, 1.0), 0.15, 0.0, 2.4)
			_vm_cyl(0.022, 0.024, 0.50, Vector3(0.0, 0.0, -0.14), dark_m, Vector3(PI * 0.45, 0.0, 0.0), 12)
			_vm_cyl(0.028, 0.028, 0.08, Vector3(0.0, 0.05, -0.39), spark_m, Vector3(PI * 0.45, 0.0, 0.0), 12)
		"exit_beacon":
			var screen_m := ProceduralTextures.get_colored_material(Color(0.16, 0.96, 0.58), 0.15, 0.0, 2.2)
			_vm_box(Vector3(0.14, 0.19, 0.055), Vector3(0.0, 0.0, -0.06), dark_m)
			_vm_box(Vector3(0.10, 0.09, 0.015), Vector3(0.0, 0.03, -0.03), screen_m)
			_vm_cyl(0.008, 0.010, 0.16, Vector3(0.05, 0.16, -0.06), steel_m, Vector3.ZERO, 8)
		"broken_plate":
			_vm_cyl(0.14, 0.12, 0.022, Vector3(0.0, -0.02, -0.10), ProceduralTextures.get_colored_material(Color(0.95, 0.96, 0.98), 0.22), Vector3(0.25, 0.0, 0.0), 18)
		_:
			var m := ProceduralTextures.get_metal_material(col, 0.42, 0.35)
			_vm_cyl(0.026, 0.028, 0.46, Vector3(0.0, 0.0, -0.12), m, Vector3(PI * 0.46, 0.0, 0.0), 12)


func _vm_box(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewmodel_container.add_child(mi)


func _vm_cyl(tr: float, br: float, h: float, pos: Vector3, mat: Material, rot: Vector3, segs: int = 12) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = tr
	cm.bottom_radius = br
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewmodel_container.add_child(mi)


func _vm_capsule(r: float, h: float, pos: Vector3, mat: Material, rot: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewmodel_container.add_child(mi)


func _update_viewmodel_anim(delta: float) -> void:
	if _viewmodel_root == null:
		return
	_viewmodel_swing = maxf(0.0, _viewmodel_swing - delta * 4.5)
	var swing_rot := sin(_viewmodel_swing * PI) * -0.75
	_viewmodel_root.rotation.x = swing_rot
	_viewmodel_root.position = Vector3(0.32, -0.26 - _viewmodel_swing * 0.04, -0.48 - _viewmodel_swing * 0.08)


func _build_player_rig() -> void:
	_collision_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.75
	_collision_shape.shape = cap
	_collision_shape.position = Vector3(0.0, 0.9, 0.0)
	add_child(_collision_shape)

	_head = Node3D.new()
	_head.position = Vector3(0.0, 1.62, 0.0)
	add_child(_head)

	_camera = Camera3D.new()
	_camera.current = true
	_camera.near = 0.08
	_camera.far = 140.0
	_head.add_child(_camera)

	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0.0, 0.0, -REACH_DISTANCE)
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_camera.add_child(_ray)

	_flashlight = SpotLight3D.new()
	_flashlight.position = Vector3(0.16, -0.10, -0.15)
	_flashlight.light_color = Color(1.0, 0.96, 0.88)
	_flashlight.light_energy = 4.6
	_flashlight.spot_range = 26.0
	_flashlight.spot_angle = 38.0
	_flashlight.shadow_enabled = true
	_flashlight.shadow_bias = 0.03
	_flashlight.shadow_blur = 1.4
	_flashlight.visible = false
	_camera.add_child(_flashlight)

	# Shadow-only third-person player humanoid silhouette so the player casts a real shadow
	# onto the floor from overhead ceiling lights, streetlamps, and LED spotlights without obstructing FPS view!
	_shadow_body = Node3D.new()
	_shadow_body.name = "PlayerShadowBody"
	add_child(_shadow_body)
	var s_torso := MeshInstance3D.new()
	var t_cap := CapsuleMesh.new()
	t_cap.radius = 0.22
	t_cap.height = 0.92
	s_torso.mesh = t_cap
	s_torso.position = Vector3(0.0, 1.18, 0.04)
	s_torso.scale = Vector3(1.15, 1.0, 0.72)
	s_torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_body.add_child(s_torso)

	var s_head := MeshInstance3D.new()
	var h_sph := SphereMesh.new()
	h_sph.radius = 0.14
	h_sph.height = 0.30
	s_head.mesh = h_sph
	s_head.position = Vector3(0.0, 1.66, 0.04)
	s_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_body.add_child(s_head)

	for sx in [-0.12, 0.12]:
		var s_leg := MeshInstance3D.new()
		var l_cyl := CylinderMesh.new()
		l_cyl.top_radius = 0.085
		l_cyl.bottom_radius = 0.068
		l_cyl.height = 0.82
		s_leg.mesh = l_cyl
		s_leg.position = Vector3(sx, 0.41, 0.04)
		s_leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_shadow_body.add_child(s_leg)
	for ax in [-0.30, 0.30]:
		var s_arm := MeshInstance3D.new()
		var a_cyl := CylinderMesh.new()
		a_cyl.top_radius = 0.06
		a_cyl.bottom_radius = 0.05
		a_cyl.height = 0.68
		s_arm.mesh = a_cyl
		s_arm.position = Vector3(ax, 1.15, 0.04)
		s_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_shadow_body.add_child(s_arm)

	_viewmodel_root = Node3D.new()
	_viewmodel_root.position = Vector3(0.32, -0.26, -0.48)
	_camera.add_child(_viewmodel_root)

	_viewmodel_container = Node3D.new()
	_viewmodel_root.add_child(_viewmodel_container)

	# Build-mode 3D ghost preview mesh powered by animated hologram_ghost.gdshader
	_build_ghost = MeshInstance3D.new()
	_build_ghost.top_level = true
	_build_ghost.visible = false
	_build_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gm := BoxMesh.new()
	gm.size = Vector3(2.4, 1.8, 0.28)
	_build_ghost.mesh = gm
	var holo_shader := load("res://assets/shaders/hologram_ghost.gdshader") as Shader
	if holo_shader:
		var sm := ShaderMaterial.new()
		sm.shader = holo_shader
		sm.set_shader_parameter("tint_color", Color(0.20, 0.92, 0.48, 0.45))
		_build_ghost_mat = sm
	else:
		var std := StandardMaterial3D.new()
		std.albedo_color = Color(0.2, 0.9, 0.45, 0.42)
		std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		std.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_build_ghost_mat = std
	_build_ghost.material_override = _build_ghost_mat
	add_child(_build_ghost)
