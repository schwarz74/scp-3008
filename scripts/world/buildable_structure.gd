class_name BuildableStructure
extends StaticBody3D
## Player-built fortifications, stealth boxes, sound-dampening foam panels,
## glass noise chimes, perimeter alarms, LED spotlights, beds, and indoor planters.

var structure_uid: String = ""
var structure_id: String = ""
var display_name: String = ""
var kind: String = "wall"
var max_hp: float = 120.0
var current_hp: float = 120.0
var world_ref: Node = null

# Special functional state
var grow_timer: float = 0.0
var grow_duration: float = 75.0
var produce_ready: bool = false
var trigger_cooldown: float = 0.0

var _plant_mesh: MeshInstance3D = null
var _alarm_light: OmniLight3D = null
var _spotlight: SpotLight3D = null
var _spot_ambient: OmniLight3D = null


func setup_structure(uid: String, p_structure_id: String, p_world: Node, saved_data: Dictionary = {}) -> void:
	structure_uid = uid
	structure_id = p_structure_id
	world_ref = p_world

	var def := ItemDB.get_structure(structure_id)
	display_name = str(def.get("name", "Structure"))
	kind = str(def.get("kind", "wall"))
	max_hp = float(def.get("max_hp", 120.0))
	current_hp = float(saved_data.get("hp", max_hp))
	grow_duration = float(def.get("grow_time", 75.0))
	grow_timer = float(saved_data.get("grow_timer", 0.0))
	produce_ready = bool(saved_data.get("produce_ready", false))

	add_to_group("fortifications")
	if kind == "sound_dampener":
		add_to_group("sound_dampeners")
	elif kind == "hiding_box":
		add_to_group("hiding_boxes")
	elif kind == "spotlight":
		add_to_group("spotlights")

	_build_visual_and_collision(def)


func _process(delta: float) -> void:
	if trigger_cooldown > 0.0:
		trigger_cooldown = maxf(0.0, trigger_cooldown - delta)

	match kind:
		"planter":
			if not produce_ready:
				grow_timer += delta
				if _plant_mesh:
					var s := clampf(grow_timer / grow_duration, 0.15, 1.0)
					_plant_mesh.scale = Vector3(s, s, s)
				if grow_timer >= grow_duration:
					produce_ready = true
					if _plant_mesh:
						_plant_mesh.scale = Vector3.ONE
		"noise_chime", "perimeter_alarm":
			if trigger_cooldown <= 0.0:
				_check_staff_trap_trigger()
		"spotlight":
			_dazzle_nearby_staff()


func _check_staff_trap_trigger() -> void:
	var def := ItemDB.get_structure(structure_id)
	var radius := float(def.get("trigger_radius", 4.5))
	for staff in get_tree().get_nodes_in_group("staff"):
		if staff is Node3D and global_position.distance_to(staff.global_position) <= radius:
			trigger_cooldown = 5.0
			if kind == "noise_chime":
				AudioManager.play_sfx_3d("chime_ring", global_position, 0.0)
				GameEvents.notification_requested.emit("Glass Noise Chime triggered — Staff nearby!", "warning")
			else:
				AudioManager.play_sfx_3d("alarm_siren", global_position, 2.0)
				GameEvents.notification_requested.emit("PERIMETER ALARM tripped by Staff!", "warning")
				if world_ref and world_ref.has_method("emit_noise"):
					world_ref.call("emit_noise", global_position, 26.0, 0.85, "alarm")
				if _alarm_light:
					_alarm_light.light_energy = 5.0
					var tw := create_tween()
					tw.tween_property(_alarm_light, "light_energy", 0.3, 2.2)
			break


func _dazzle_nearby_staff() -> void:
	var forward := -global_transform.basis.z
	for staff in get_tree().get_nodes_in_group("staff"):
		if staff is Node3D:
			var to_staff: Vector3 = staff.global_position - global_position
			var dist := to_staff.length()
			if dist < 10.5 and dist > 0.1:
				var dot := forward.dot(to_staff.normalized())
				if dot > 0.55 and staff.has_method("apply_spotlight_dazzle"):
					staff.call("apply_spotlight_dazzle", 0.3)


func take_damage(amount: float) -> void:
	current_hp = maxf(0.0, current_hp - amount)
	AudioManager.play_sfx_3d("smash_wood", global_position, -4.0, randf_range(0.85, 1.05))
	if current_hp <= 0.0:
		GameEvents.notification_requested.emit("%s was destroyed by Staff!" % display_name, "warning")
		queue_free()


func get_interaction_prompt() -> Dictionary:
	var hp_pct := int(round((current_hp / max_hp) * 100.0))
	match kind:
		"planter":
			if produce_ready:
				return {"title": display_name, "subtitle": "[E] Harvest Homegrown Greens! (HP: %d%%)" % hp_pct, "hp_ratio": current_hp / max_hp, "blocked": false}
			var pct := int(round((grow_timer / grow_duration) * 100.0))
			return {"title": display_name, "subtitle": "Growing edible greens (%d%%) — HP: %d%%" % [pct, hp_pct], "hp_ratio": current_hp / max_hp, "blocked": false}
		"bed":
			return {"title": display_name, "subtitle": "[E] Rest (Daytime: restores Stamina & Health) — HP: %d%%" % hp_pct, "hp_ratio": current_hp / max_hp, "blocked": false}
		"hiding_box":
			return {"title": display_name, "subtitle": "Crouch inside/behind to break Staff line-of-sight! (HP: %d%%)" % hp_pct, "hp_ratio": current_hp / max_hp, "blocked": false}
		_:
			if current_hp < max_hp:
				return {"title": "%s (%d%%)" % [display_name, hp_pct], "subtitle": "[E] Repair (+50 HP, costs 1 Particleboard or Wood)", "hp_ratio": current_hp / max_hp, "blocked": false}
			return {"title": "%s (100%%)" % display_name, "subtitle": "Intact fortification", "hp_ratio": 1.0, "blocked": false}


func interact(player: Node, inventory: Node) -> void:
	match kind:
		"planter":
			if produce_ready:
				produce_ready = false
				grow_timer = 0.0
				if _plant_mesh:
					_plant_mesh.scale = Vector3(0.15, 0.15, 0.15)
				inventory.call("add_item", "grown_produce", 2)
				AudioManager.play_sfx("craft_done", -3.0)
				GameEvents.notification_requested.emit("Harvested +2 Homegrown Greens!", "success")
			else:
				GameEvents.notification_requested.emit("Greens are still growing (%d%%)." % int((grow_timer / grow_duration) * 100.0), "info")
		"bed":
			if world_ref and world_ref.has_method("is_night") and bool(world_ref.call("is_night")):
				GameEvents.notification_requested.emit("Too dangerous to sleep while the store lights are off!", "warning")
			else:
				if player.has_method("rest_recover"):
					player.call("rest_recover", 22.0, 60.0)
				AudioManager.play_sfx("heal_wrap", -4.0)
				GameEvents.notification_requested.emit("Rested on Insulated Foam Bed (+Health & Stamina).", "success")
		_:
			if current_hp < max_hp:
				var paid := false
				if inventory.call("has_item", "particleboard", 1):
					inventory.call("remove_item", "particleboard", 1)
					paid = true
				elif inventory.call("has_item", "solid_wood", 1):
					inventory.call("remove_item", "solid_wood", 1)
					paid = true
				if paid:
					current_hp = minf(max_hp, current_hp + 55.0)
					AudioManager.play_sfx("build_place", -3.0)
					GameEvents.notification_requested.emit("Repaired %s (%d%%)." % [display_name, int((current_hp / max_hp) * 100.0)], "info")
				else:
					GameEvents.notification_requested.emit("Need 1 Particleboard or Solid Wood to repair.", "warning")


func serialize() -> Dictionary:
	return {
		"uid": structure_uid,
		"structure_id": structure_id,
		"pos": [global_position.x, global_position.y, global_position.z],
		"rot_y": rotation.y,
		"hp": current_hp,
		"grow_timer": grow_timer,
		"produce_ready": produce_ready,
	}


func _build_visual_and_collision(def: Dictionary) -> void:
	var sz: Vector3 = def.get("size", Vector3(2.0, 1.8, 0.3))
	var col_color: Color = def.get("color", Color(0.7, 0.55, 0.35))
	var mat := ProceduralTextures.get_colored_material(col_color, 0.72, 0.45 if structure_id == "steel_scaffolding" else 0.0)

	# Hiding boxes are hollow / non-blocking inside so player can step into them!
	if kind != "hiding_box" and kind != "noise_chime":
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		col.shape = sh
		col.position = Vector3(0.0, sz.y * 0.5, 0.0)
		add_child(col)
	else:
		# Small trigger-targetable base collider so player can inspect/repair it
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(sz.x, 0.35, sz.z)
		col.shape = sh
		col.position = Vector3(0.0, 0.18, 0.0)
		add_child(col)

	match kind:
		"hiding_box":
			# 3-sided cardboard shelter box you can crouch inside
			_add_box(Vector3(sz.x, sz.y, 0.08), Vector3(0.0, sz.y * 0.5, -sz.z * 0.46), mat)
			_add_box(Vector3(0.08, sz.y, sz.z), Vector3(-sz.x * 0.46, sz.y * 0.5, 0.0), mat)
			_add_box(Vector3(0.08, sz.y, sz.z), Vector3(sz.x * 0.46, sz.y * 0.5, 0.0), mat)
			_add_box(Vector3(sz.x, 0.08, sz.z), Vector3(0.0, sz.y, 0.0), mat)
		"noise_chime":
			var pole_mat := ProceduralTextures.get_colored_material(Color(0.65, 0.68, 0.72), 0.4, 0.7)
			_add_box(Vector3(0.08, sz.y, 0.08), Vector3(0.0, sz.y * 0.5, 0.0), pole_mat)
			_add_box(Vector3(0.7, 0.06, 0.06), Vector3(0.0, sz.y - 0.1, 0.0), pole_mat)
			for cx in [-0.24, 0.0, 0.24]:
				_add_box(Vector3(0.06, 0.42, 0.06), Vector3(cx, sz.y - 0.38, 0.0), mat)
		"perimeter_alarm":
			var pole_mat := ProceduralTextures.get_colored_material(Color(0.45, 0.48, 0.52), 0.4, 0.7)
			_add_box(Vector3(0.12, sz.y, 0.12), Vector3(0.0, sz.y * 0.5, 0.0), pole_mat)
			var beacon_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.2, 0.18), 0.2, 0.0, 2.2)
			_add_box(Vector3(0.28, 0.28, 0.28), Vector3(0.0, sz.y + 0.08, 0.0), beacon_mat)
			_alarm_light = OmniLight3D.new()
			_alarm_light.light_color = Color(1.0, 0.18, 0.15)
			_alarm_light.light_energy = 0.35
			_alarm_light.omni_range = 8.0
			_alarm_light.position = Vector3(0.0, sz.y + 0.15, 0.0)
			add_child(_alarm_light)
		"spotlight":
			var pole_mat := ProceduralTextures.get_colored_material(Color(0.50, 0.54, 0.58), 0.4, 0.75)
			_add_box(Vector3(0.14, sz.y, 0.14), Vector3(0.0, sz.y * 0.5, 0.0), pole_mat)
			var lamp_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.98, 0.86), 0.15, 0.0, 3.5)
			_add_box(Vector3(0.42, 0.26, 0.26), Vector3(0.0, sz.y, 0.0), lamp_mat)
			_spotlight = SpotLight3D.new()
			_spotlight.position = Vector3(0.0, sz.y, -0.18)
			_spotlight.light_color = Color(1.0, 0.98, 0.88)
			_spotlight.light_energy = 5.5
			_spotlight.spot_range = 18.0
			_spotlight.spot_angle = 44.0
			add_child(_spotlight)
			_spot_ambient = OmniLight3D.new()
			_spot_ambient.position = Vector3(0.0, sz.y, -0.5)
			_spot_ambient.light_color = Color(1.0, 0.96, 0.84)
			_spot_ambient.light_energy = 1.4
			_spot_ambient.omni_range = 7.5
			add_child(_spot_ambient)
		"planter":
			var wood_mat := ProceduralTextures.get_colored_material(Color(0.50, 0.34, 0.20), 0.8)
			var soil_mat := ProceduralTextures.get_colored_material(Color(0.24, 0.17, 0.11), 0.95)
			_add_box(Vector3(sz.x, sz.y * 0.72, sz.z), Vector3(0.0, sz.y * 0.36, 0.0), wood_mat)
			_add_box(Vector3(sz.x * 0.88, 0.12, sz.z * 0.88), Vector3(0.0, sz.y * 0.74, 0.0), soil_mat)
			_plant_mesh = _add_box(Vector3(0.75, 0.52, 0.75), Vector3(0.0, sz.y * 0.98, 0.0), ProceduralTextures.get_colored_material(Color(0.24, 0.76, 0.28), 0.7))
			var init_s := 1.0 if produce_ready else clampf(grow_timer / grow_duration, 0.15, 1.0)
			_plant_mesh.scale = Vector3(init_s, init_s, init_s)
		_:
			_add_box(sz, Vector3(0.0, sz.y * 0.5, 0.0), mat)
			if structure_id == "wall_reinforced" or structure_id == "steel_scaffolding":
				var brace_mat := ProceduralTextures.get_colored_material(Color(0.32, 0.34, 0.38), 0.4, 0.8)
				_add_box(Vector3(sz.x + 0.04, 0.14, sz.z + 0.08), Vector3(0.0, sz.y * 0.3, 0.0), brace_mat)
				_add_box(Vector3(sz.x + 0.04, 0.14, sz.z + 0.08), Vector3(0.0, sz.y * 0.75, 0.0), brace_mat)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
