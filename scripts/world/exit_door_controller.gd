class_name ExitDoorController
extends StaticBody3D
## Endgame Controller: Escaping SCP-3008 ("Find & Pry").
## Mounted inside a dark, high-density Self-Serve Warehouse Loading Bay.
##
## Stage 1 (Locate): Tracked via crafted Exit Beacon pings.
## Stage 2 (Breach): Requires Tier 3 Reciprocating Saw / Angle Grinder,
##                   Tier 2 Scrap Crowbar, and 2x Extra Batteries.
## Stage 3 (Survive Holdout): Saw cuts through the magnetic lock over 2-3 minutes
##                            with sparks & "Store Closing" alarm, summoning Staff
##                            hordes until the doors burst open into daylight!

var world_ref: Node = null
var discovered: bool = false
var breach_started: bool = false
var breach_completed: bool = false
var breach_elapsed: float = 0.0
var total_holdout_duration: float = 150.0
var saw_health: float = 100.0
var saw_jammed: bool = false

var _left_door_wing: Node3D
var _right_door_wing: Node3D
var _saw_rig: Node3D
var _spark_light: OmniLight3D
var _daylight_glow: OmniLight3D
var _status_label: Label3D
var _door_collider: CollisionShape3D

var _spark_timer: float = 0.0
var _wave_timer: float = 0.0
var _saw_sfx_timer: float = 0.0


func initialize(p_world: Node, saved_exit_state: Dictionary) -> void:
	world_ref = p_world
	total_holdout_duration = SettingsManager.holdout_duration_seconds
	discovered = bool(saved_exit_state.get("discovered", false))
	breach_started = bool(saved_exit_state.get("breach_started", false))
	breach_elapsed = float(saved_exit_state.get("breach_elapsed", 0.0))
	breach_completed = bool(saved_exit_state.get("breach_completed", false))
	add_to_group("exit_door")

	_build_exit_bay_geometry()
	if breach_completed:
		_open_exit_doors()
	elif breach_started:
		_saw_rig.visible = true


func serialize_state() -> Dictionary:
	return {
		"discovered": discovered,
		"breach_started": breach_started,
		"breach_elapsed": breach_elapsed,
		"breach_completed": breach_completed,
	}


func _process(delta: float) -> void:
	if world_ref == null:
		return

	# Check player discovery proximity
	if not discovered and world_ref.player and is_instance_valid(world_ref.player):
		if global_position.distance_to(world_ref.player.global_position) < 11.0:
			discovered = true
			GameEvents.notification_requested.emit("FOUND THE SEALED FIRE EXIT! Check required breach tools.", "success")
			GameEvents.subtitle_requested.emit("You", "A real fire exit! Rusted shut and magnetically sealed... I'll need heavy cutting tools and barricades.", 7.0)
			AudioManager.play_voice("exit_discovered", 1.5, false, 0.1)

	# Check escape victory walk-through once doors are open!
	if breach_completed and world_ref.player and is_instance_valid(world_ref.player):
		if global_position.distance_to(world_ref.player.global_position) < 2.2:
			_trigger_escape_victory()
			return

	if not breach_started or breach_completed:
		return

	# Stage 3 Holdout Loop
	if not saw_jammed:
		breach_elapsed = minf(total_holdout_duration, breach_elapsed + delta)
		_spark_timer += delta
		_saw_sfx_timer += delta
		if _spark_light:
			_spark_light.visible = true
			_spark_light.light_energy = randf_range(2.5, 6.2)
		if _saw_sfx_timer >= 0.45:
			_saw_sfx_timer = 0.0
			AudioManager.play_sfx_3d("grinder_saw", global_position + Vector3(0.0, 1.3, 0.5), 2.5, randf_range(0.92, 1.08))
			if world_ref.has_method("emit_noise"):
				world_ref.call("emit_noise", global_position, 58.0, 1.0, "holdout_saw")
	else:
		if _spark_light:
			_spark_light.visible = false

	# Check if hostile Staff reach the saw rig and damage/jam it
	var active_staff := 0
	for staff in get_tree().get_nodes_in_group("staff"):
		if staff is Node3D:
			active_staff += 1
			if global_position.distance_to(staff.global_position) < 2.6:
				saw_health = maxf(0.0, saw_health - 8.5 * delta)
				if saw_health <= 0.0 and not saw_jammed:
					saw_jammed = true
					GameEvents.notification_requested.emit("STAFF JAMMED THE CUTTING SAW! Press [E] at the Exit to restart it!", "warning")

	# Spawn escalating Staff waves during Holdout
	_wave_timer += delta
	if _wave_timer >= 17.5:
		_wave_timer = 0.0
		if world_ref.has_method("spawn_holdout_wave"):
			world_ref.call("spawn_holdout_wave", global_position)

	var pct := int(round((breach_elapsed / total_holdout_duration) * 100.0))
	if _status_label:
		_status_label.text = ("SAW JAMMED! [E] RESTART\n%d%% CUT" % pct) if saw_jammed else ("BREACHING LOCK: %d%%\nHOLD THE PERIMETER!" % pct)

	GameEvents.exit_holdout_progress.emit(breach_elapsed, total_holdout_duration, saw_health, active_staff)

	if breach_elapsed >= total_holdout_duration:
		_complete_breach()


func get_interaction_prompt(inventory: Node) -> Dictionary:
	if breach_completed:
		return {
			"title": "OPEN FIRE EXIT — DAYLIGHT OUTSIDE!",
			"subtitle": "[E] or Walk Through to ESCAPE SCP-3008!",
			"hp_ratio": 1.0,
			"blocked": false,
		}

	if breach_started:
		var pct := int(round((breach_elapsed / total_holdout_duration) * 100.0))
		if saw_jammed:
			return {
				"title": "CUTTING SAW JAMMED (%d%%)" % pct,
				"subtitle": "[E] Clear & Restart Cutting Saw!",
				"hp_ratio": saw_health / 100.0,
				"blocked": false,
			}
		return {
			"title": "Breaching Magnetic Lock (%d%%)" % pct,
			"subtitle": "Hold out against Staff! Protect the cutting rig (HP: %d%%)" % int(saw_health),
			"hp_ratio": breach_elapsed / total_holdout_duration,
			"blocked": false,
		}

	var has_saw := bool(inventory.call("has_item", "angle_grinder", 1))
	var has_crowbar := bool(inventory.call("has_item", "scrap_crowbar", 1))
	var has_bats := bool(inventory.call("has_item", "batteries", 2))
	var ready := has_saw and has_crowbar and has_bats

	var req_text := "[%s] Tier 3 Angle Grinder   [%s] Tier 2 Crowbar   [%s] 2x Batteries" % [
		"OK" if has_saw else "NEED",
		"OK" if has_crowbar else "NEED",
		"OK" if has_bats else "NEED",
	]
	return {
		"title": "SEALED FIRE EXIT / LOADING BAY",
		"subtitle": ("[E] START BREACH! (Triggers %.0fs Holdout Alarm!)\n%s" % [total_holdout_duration, req_text]) if ready else ("LOCKED — Gather all breach gear & build perimeter barricades first!\n" + req_text),
		"hp_ratio": 0.0,
		"blocked": not ready,
	}


func try_interact(_player: Node, inventory: Node) -> void:
	if breach_completed:
		_trigger_escape_victory()
		return

	if breach_started:
		if saw_jammed or saw_health < 100.0:
			saw_jammed = false
			saw_health = 100.0
			AudioManager.play_sfx("door_pry", 0.0)
			GameEvents.notification_requested.emit("Cutting saw restarted and repaired!", "success")
		return

	# Check Stage 2 Breach requirements
	var has_saw := bool(inventory.call("has_item", "angle_grinder", 1))
	var has_crowbar := bool(inventory.call("has_item", "scrap_crowbar", 1))
	var has_bats := bool(inventory.call("has_item", "batteries", 2))
	if not (has_saw and has_crowbar and has_bats):
		AudioManager.play_sfx("smash_metal", -4.0, 0.6)
		GameEvents.notification_requested.emit("Need Angle Grinder (Tier 3), Scrap Crowbar (Tier 2), and 2x Batteries to breach!", "warning")
		return

	# Consume 2 extra Batteries and ignite Stage 3 Holdout!
	inventory.call("remove_item", "batteries", 2)
	breach_started = true
	saw_health = 100.0
	saw_jammed = false
	_saw_rig.visible = true
	_wave_timer = 14.0 # First wave arrives fast!

	AudioManager.play_sfx("alarm_siren", 3.0)
	GameEvents.exit_holdout_started.emit(total_holdout_duration)
	GameEvents.subtitle_requested.emit(
		"PA ALARM",
		"WARNING — UNAUTHORIZED LOADING BAY BREACH. THE STORE IS NOW CLOSED. ALL STAFF RESPOND.",
		8.0
	)
	AudioManager.play_voice("pa_breach_alarm", 2.5, true, 0.65)
	GameEvents.notification_requested.emit("BREACH STARTED! Hold out for %.0f seconds until the lock breaks!" % total_holdout_duration, "warning")

	if world_ref and world_ref.has_method("start_holdout_event"):
		world_ref.call("start_holdout_event", global_position)


func _complete_breach() -> void:
	breach_completed = true
	if _spark_light:
		_spark_light.visible = false
	_saw_rig.visible = false
	_open_exit_doors()
	AudioManager.play_sfx("door_pry", 3.0, 0.7)
	GameEvents.exit_holdout_completed.emit()
	GameEvents.subtitle_requested.emit("You", "THE LOCK BROKE! Daylight!! Run through the doorway!", 8.0)
	AudioManager.play_voice("exit_opened", 2.0, false, 0.2)
	GameEvents.notification_requested.emit("EXIT BREACHED! Step through the open doors to ESCAPE SCP-3008!", "success")
	if world_ref and world_ref.has_method("end_holdout_event"):
		world_ref.call("end_holdout_event")


func _open_exit_doors() -> void:
	if _left_door_wing and _right_door_wing:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_left_door_wing, "rotation:y", deg_to_rad(-105.0), 1.2)
		tw.tween_property(_right_door_wing, "rotation:y", deg_to_rad(105.0), 1.2)
	if _daylight_glow:
		_daylight_glow.visible = true
	if _door_collider:
		_door_collider.disabled = true
	if _status_label:
		_status_label.text = "EXIT OPEN — ESCAPE!"
		_status_label.modulate = Color(0.25, 1.0, 0.45)


func _trigger_escape_victory() -> void:
	if world_ref and world_ref.has_method("build_victory_stats"):
		GameManager.trigger_victory(world_ref.call("build_victory_stats"))
	else:
		GameManager.trigger_victory({})


func _build_exit_bay_geometry() -> void:
	_door_collider = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.6, 3.6, 0.65)
	_door_collider.shape = sh
	_door_collider.position = Vector3(0.0, 1.8, 0.0)
	add_child(_door_collider)

	var frame_mat := ProceduralTextures.get_metal_material(Color(0.24, 0.26, 0.30), 0.42, 0.78)
	var steel_door_mat := ProceduralTextures.get_metal_material(Color(0.38, 0.32, 0.30), 0.52, 0.68)
	var rust_bar_mat := ProceduralTextures.get_metal_material(Color(0.58, 0.26, 0.14), 0.68, 0.55)
	var exit_sign_mat := ProceduralTextures.get_colored_material(Color(0.95, 0.16, 0.14), 0.2, 0.0, 3.2)
	var hazard_mat := ProceduralTextures.get_hazard_stripe_material()

	# Heavy steel loading bay frame + hazard floor apron
	_add_box(self, Vector3(0.45, 3.8, 0.75), Vector3(-2.35, 1.9, 0.0), frame_mat)
	_add_box(self, Vector3(0.45, 3.8, 0.75), Vector3(2.35, 1.9, 0.0), frame_mat)
	_add_box(self, Vector3(5.2, 0.55, 0.75), Vector3(0.0, 3.9, 0.0), frame_mat)
	_add_box(self, Vector3(5.4, 0.02, 1.6), Vector3(0.0, 0.015, 0.95), hazard_mat)

	# Glowing red EXIT sign box above doors
	_add_box(self, Vector3(2.5, 0.56, 0.26), Vector3(0.0, 4.45, 0.25), exit_sign_mat)
	_status_label = Label3D.new()
	_status_label.text = "FIRE EXIT — SEALED"
	_status_label.font_size = 34
	_status_label.pixel_size = 0.0055
	_status_label.modulate = Color(1.0, 0.96, 0.90)
	_status_label.position = Vector3(0.0, 4.45, 0.42)
	add_child(_status_label)

	# Hinged left & right heavy ribbed steel double doors + magnetic lock plates
	_left_door_wing = Node3D.new()
	_left_door_wing.position = Vector3(-2.1, 0.0, 0.0)
	add_child(_left_door_wing)
	_add_box(_left_door_wing, Vector3(2.05, 3.55, 0.22), Vector3(1.05, 1.78, 0.0), steel_door_mat)
	_add_box(_left_door_wing, Vector3(1.82, 0.16, 0.30), Vector3(1.05, 1.45, 0.08), rust_bar_mat)
	_add_box(_left_door_wing, Vector3(1.75, 0.65, 0.26), Vector3(1.05, 2.75, 0.02), frame_mat)

	_right_door_wing = Node3D.new()
	_right_door_wing.position = Vector3(2.1, 0.0, 0.0)
	add_child(_right_door_wing)
	_add_box(_right_door_wing, Vector3(2.05, 3.55, 0.22), Vector3(-1.05, 1.78, 0.0), steel_door_mat)
	_add_box(_right_door_wing, Vector3(1.82, 0.16, 0.30), Vector3(-1.05, 1.45, 0.08), rust_bar_mat)
	_add_box(_right_door_wing, Vector3(1.75, 0.65, 0.26), Vector3(-1.05, 2.75, 0.02), frame_mat)

	# Mounted Angle Grinder cutting rig with circular cutting blade disc (shown during Holdout)
	_saw_rig = Node3D.new()
	_saw_rig.position = Vector3(0.0, 1.45, 0.35)
	_saw_rig.visible = false
	add_child(_saw_rig)
	_add_box(_saw_rig, Vector3(0.48, 0.24, 0.28), Vector3(0.0, 0.0, 0.05), ProceduralTextures.get_metal_material(Color(0.95, 0.34, 0.12), 0.32, 0.55))
	var blade_mi := MeshInstance3D.new()
	var blade_cm := CylinderMesh.new()
	blade_cm.top_radius = 0.22
	blade_cm.bottom_radius = 0.22
	blade_cm.height = 0.03
	blade_cm.radial_segments = 24
	blade_mi.mesh = blade_cm
	blade_mi.material_override = ProceduralTextures.get_metal_material(Color(0.84, 0.88, 0.92), 0.2, 0.9)
	blade_mi.position = Vector3(0.0, 0.0, -0.14)
	blade_mi.rotation.z = PI * 0.5
	_saw_rig.add_child(blade_mi)

	_spark_light = OmniLight3D.new()
	_spark_light.light_color = Color(1.0, 0.74, 0.22)
	_spark_light.light_energy = 4.5
	_spark_light.omni_range = 10.0
	_spark_light.position = Vector3(0.0, 1.45, 0.55)
	_spark_light.visible = false
	add_child(_spark_light)

	# Blinding real-world daylight plane behind the Exit doors
	var sky_plane := MeshInstance3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(4.2, 3.6, 0.1)
	sky_plane.mesh = qm
	sky_plane.material_override = ProceduralTextures.get_colored_material(Color(0.95, 0.98, 1.0), 0.1, 0.0, 6.0)
	sky_plane.position = Vector3(0.0, 1.8, -0.35)
	add_child(sky_plane)

	_daylight_glow = OmniLight3D.new()
	_daylight_glow.light_color = Color(1.0, 0.98, 0.92)
	_daylight_glow.light_energy = 7.5
	_daylight_glow.omni_range = 20.0
	_daylight_glow.position = Vector3(0.0, 2.2, 0.5)
	_daylight_glow.visible = false
	add_child(_daylight_glow)


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
