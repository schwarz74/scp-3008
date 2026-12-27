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
	var wood_mat := ProceduralTextures.get_wood_material(col_color)
	var metal_mat := ProceduralTextures.get_metal_material(Color(0.64, 0.68, 0.74), 0.32, 0.80)
	var dark_metal := ProceduralTextures.get_metal_material(Color(0.24, 0.26, 0.30), 0.42, 0.75)

	# Hiding boxes are hollow / non-blocking inside so player can step into them!
	if kind != "hiding_box" and kind != "noise_chime":
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		col.shape = sh
		col.position = Vector3(0.0, sz.y * 0.5, 0.0)
		add_child(col)
	else:
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(sz.x, 0.35, sz.z)
		col.shape = sh
		col.position = Vector3(0.0, 0.18, 0.0)
		add_child(col)

	match kind:
		"hiding_box":
			var cb_mat := ProceduralTextures.get_cardboard_material(col_color)
			_add_box(Vector3(sz.x, sz.y, 0.08), Vector3(0.0, sz.y * 0.5, -sz.z * 0.46), cb_mat)
			_add_box(Vector3(0.08, sz.y, sz.z), Vector3(-sz.x * 0.46, sz.y * 0.5, 0.0), cb_mat)
			_add_box(Vector3(0.08, sz.y, sz.z), Vector3(sz.x * 0.46, sz.y * 0.5, 0.0), cb_mat)
			_add_box(Vector3(sz.x + 0.04, 0.08, sz.z + 0.04), Vector3(0.0, sz.y, 0.0), cb_mat)
			# Folded top flaps
			var flap := _add_box(Vector3(sz.x * 0.92, 0.05, 0.38), Vector3(0.0, sz.y + 0.04, sz.z * 0.56), cb_mat)
			flap.rotation.x = 0.25
		"noise_chime":
			var glass_mat := ProceduralTextures.get_colored_material(Color(0.68, 0.92, 0.98), 0.10, 0.25)
			_add_cyl(0.20, 0.24, 0.06, Vector3(0.0, 0.03, 0.0), dark_metal, Vector3.ZERO, 14)
			_add_cyl(0.035, 0.04, sz.y, Vector3(0.0, sz.y * 0.5, 0.0), metal_mat, Vector3.ZERO, 12)
			_add_cyl(0.025, 0.025, 0.82, Vector3(0.0, sz.y - 0.10, 0.0), metal_mat, Vector3(0.0, 0.0, PI * 0.5), 10)
			for cx in [-0.30, -0.10, 0.10, 0.30]:
				_add_cyl(0.026, 0.018, 0.44, Vector3(cx, sz.y - 0.38, 0.0), glass_mat, Vector3.ZERO, 10)
		"perimeter_alarm":
			_add_cyl(0.22, 0.26, 0.08, Vector3(0.0, 0.04, 0.0), dark_metal, Vector3.ZERO, 14)
			_add_cyl(0.055, 0.065, sz.y, Vector3(0.0, sz.y * 0.5, 0.0), dark_metal, Vector3.ZERO, 14)
			_add_cyl(0.16, 0.18, 0.10, Vector3(0.0, sz.y, 0.0), dark_metal, Vector3.ZERO, 16)
			var beacon_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.18, 0.16), 0.15, 0.0, 2.6)
			_add_sphere(0.14, 0.28, Vector3(0.0, sz.y + 0.14, 0.0), beacon_mat)
			_alarm_light = OmniLight3D.new()
			_alarm_light.light_color = Color(1.0, 0.18, 0.15)
			_alarm_light.light_energy = 0.45
			_alarm_light.omni_range = 9.0
			_alarm_light.position = Vector3(0.0, sz.y + 0.22, 0.0)
			add_child(_alarm_light)
		"spotlight":
			# Detailed folding steel tripod stand + tilted floodlight housing + bright lens!
			for a in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
				var leg := _add_cyl(0.024, 0.024, 1.15, Vector3(cos(a) * 0.26, 0.48, sin(a) * 0.26), dark_metal, Vector3.ZERO, 10)
				leg.rotation = Vector3(-sin(a) * 0.42, 0.0, cos(a) * 0.42)
			_add_cyl(0.04, 0.045, sz.y * 0.92, Vector3(0.0, sz.y * 0.54, 0.0), metal_mat, Vector3.ZERO, 12)
			_add_box(Vector3(0.48, 0.32, 0.24), Vector3(0.0, sz.y, 0.0), dark_metal)
			var lamp_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.98, 0.86), 0.12, 0.0, 3.8)
			_add_box(Vector3(0.40, 0.24, 0.06), Vector3(0.0, sz.y, -0.12), lamp_mat)
			_spotlight = SpotLight3D.new()
			_spotlight.position = Vector3(0.0, sz.y, -0.22)
			_spotlight.light_color = Color(1.0, 0.98, 0.88)
			_spotlight.light_energy = 6.2
			_spotlight.spot_range = 20.0
			_spotlight.spot_angle = 46.0
			_spotlight.shadow_enabled = true
			_spotlight.shadow_bias = 0.035
			_spotlight.shadow_blur = 1.6
			add_child(_spotlight)
			_spot_ambient = OmniLight3D.new()
			_spot_ambient.position = Vector3(0.0, sz.y, -0.5)
			_spot_ambient.light_color = Color(1.0, 0.96, 0.84)
			_spot_ambient.light_energy = 1.4
			_spot_ambient.omni_range = 7.5
			add_child(_spot_ambient)
		"planter":
			var p_wood := ProceduralTextures.get_wood_material(Color(0.52, 0.35, 0.20))
			var soil_mat := ProceduralTextures.get_colored_material(Color(0.22, 0.15, 0.10), 0.96)
			var leaf_mat := ProceduralTextures.get_foliage_material(Color(0.24, 0.72, 0.28))
			_add_box(Vector3(sz.x, sz.y * 0.72, sz.z), Vector3(0.0, sz.y * 0.36, 0.0), p_wood)
			_add_box(Vector3(sz.x + 0.08, 0.08, sz.z + 0.08), Vector3(0.0, sz.y * 0.74, 0.0), ProceduralTextures.get_wood_material(Color(0.40, 0.26, 0.14)))
			_add_box(Vector3(sz.x * 0.88, 0.10, sz.z * 0.88), Vector3(0.0, sz.y * 0.74, 0.0), soil_mat)
			# Lush sprouting herb cluster
			_plant_mesh = _add_sphere(0.42, 0.48, Vector3(0.0, sz.y * 0.94, 0.0), leaf_mat)
			var init_s := 1.0 if produce_ready else clampf(grow_timer / grow_duration, 0.15, 1.0)
			_plant_mesh.scale = Vector3(init_s, init_s, init_s)
		"bed":
			var frame_w := ProceduralTextures.get_wood_material(Color(0.48, 0.31, 0.18))
			var quilt_m := ProceduralTextures.get_fabric_material(col_color)
			var pil_m := ProceduralTextures.get_fabric_material(Color(0.95, 0.95, 0.97))
			_add_box(Vector3(sz.x, sz.y * 0.36, sz.z), Vector3(0.0, sz.y * 0.18, 0.0), frame_w)
			_add_box(Vector3(sz.x * 0.94, sz.y * 0.44, sz.z * 0.94), Vector3(0.0, sz.y * 0.54, 0.0), quilt_m)
			_add_box(Vector3(sz.x, sz.y * 1.15, 0.10), Vector3(0.0, sz.y * 0.58, -sz.z * 0.47), frame_w)
			_add_sphere(0.30, 0.22, Vector3(0.0, sz.y * 0.82, -sz.z * 0.28), pil_m)
		"sound_dampener":
			# Acoustic pyramid-ribbed yellow-cream foam panel in wood frame!
			var foam_m := ProceduralTextures.get_fabric_material(col_color)
			_add_box(Vector3(sz.x, sz.y, sz.z * 0.65), Vector3(0.0, sz.y * 0.5, 0.0), ProceduralTextures.get_wood_material(Color(0.58, 0.44, 0.28)))
			_add_box(Vector3(sz.x - 0.12, sz.y - 0.12, sz.z), Vector3(0.0, sz.y * 0.5, 0.0), foam_m)
			for ry in range(5):
				var y_pos := 0.28 + float(ry) * ((sz.y - 0.56) / 4.0)
				_add_box(Vector3(sz.x - 0.22, 0.14, sz.z + 0.07), Vector3(0.0, y_pos, 0.0), foam_m)
		_:
			if structure_id == "steel_scaffolding":
				# Real tubular cylinder scaffolding frame with diagonal X-braces!
				for sx in [-sz.x * 0.46, sz.x * 0.46]:
					for sz_off in [-0.14, 0.14]:
						_add_cyl(0.042, 0.042, sz.y, Vector3(sx, sz.y * 0.5, sz_off), metal_mat, Vector3.ZERO, 12)
				for ry in [0.18, sz.y * 0.52, sz.y - 0.10]:
					_add_cyl(0.036, 0.036, sz.x, Vector3(0.0, ry, 0.0), metal_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
				var diag1 := _add_cyl(0.026, 0.026, sz.x * 0.96, Vector3(0.0, sz.y * 0.52, 0.0), dark_metal, Vector3(0.0, 0.0, PI * 0.5 + 0.42), 10)
				var diag2 := _add_cyl(0.026, 0.026, sz.x * 0.96, Vector3(0.0, sz.y * 0.52, 0.0), dark_metal, Vector3(0.0, 0.0, PI * 0.5 - 0.42), 10)
				diag1.position.z = 0.04
				diag2.position.z = -0.04
			else:
				# Multi-plank wooden barricade / bolted reinforced hardwood wall / slatted crate
				_add_box(sz, Vector3(0.0, sz.y * 0.5, 0.0), wood_mat)
				if structure_id == "barricade_plywood":
					var brace := _add_box(Vector3(sz.x * 0.92, 0.14, sz.z + 0.08), Vector3(0.0, sz.y * 0.5, 0.0), ProceduralTextures.get_wood_material(col_color.darkened(0.22)))
					brace.rotation.z = 0.44
				elif structure_id == "wall_reinforced":
					_add_box(Vector3(sz.x + 0.05, 0.15, sz.z + 0.08), Vector3(0.0, sz.y * 0.28, 0.0), dark_metal)
					_add_box(Vector3(sz.x + 0.05, 0.15, sz.z + 0.08), Vector3(0.0, sz.y * 0.74, 0.0), dark_metal)
					for bx in [-sz.x * 0.42, 0.0, sz.x * 0.42]:
						_add_cyl(0.032, 0.032, sz.z + 0.12, Vector3(bx, sz.y * 0.28, 0.0), metal_mat, Vector3(PI * 0.5, 0.0, 0.0), 8)
						_add_cyl(0.032, 0.032, sz.z + 0.12, Vector3(bx, sz.y * 0.74, 0.0), metal_mat, Vector3(PI * 0.5, 0.0, 0.0), 8)
				elif structure_id == "storage_crate":
					var slat_m := ProceduralTextures.get_wood_material(col_color.darkened(0.22))
					_add_box(Vector3(sz.x + 0.06, 0.12, sz.z + 0.06), Vector3(0.0, sz.y - 0.06, 0.0), slat_m)
					_add_box(Vector3(sz.x + 0.06, 0.12, sz.z + 0.06), Vector3(0.0, 0.06, 0.0), slat_m)


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _add_cyl(top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


func _add_sphere(r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 16
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
