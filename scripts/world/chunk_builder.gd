class_name ChunkBuilder
extends RefCounted
## Builds high-detail procedural 3D geometry for each 12m x 12m IKEA store cell:
## PBR-textured floors/ceilings/walls, baseboards, architectural trim, dual-tube
## fluorescent ceiling troffers, pillar plinths & hazard stripes, hanging aisle
## banners, locked Employee Only doors, richly sculpted multi-part furniture
## props, and the Sealed Fire Exit Loading Bay.

const WALL_THICKNESS := 0.34
const DOOR_WIDTH := 3.6
const DOOR_HEIGHT := 3.2


static func build_cell_node(cell_data: Dictionary, world_pos: Vector3, world_ref: Node, day_night: Node, world_deltas: Dictionary) -> Node3D:
	var root := Node3D.new()
	var coord: Vector2i = cell_data["coord"]
	root.name = "Chunk_%d_%d" % [coord.x, coord.y]
	root.position = world_pos

	var cs := WorldGenerator.CELL_SIZE
	var ch := WorldGenerator.CEILING_HEIGHT
	var biome_id := str(cell_data["biome"])
	var biome := BiomeDB.get_biome(biome_id)

	# 1. Floor slab with high-detail PBR texture (albedo + normal + roughness)
	var floor_mat := ProceduralTextures.get_floor_material(str(biome["floor_style"]), biome["floor_color"])
	_add_static_box(root, Vector3(cs, 0.2, cs), Vector3(0.0, -0.1, 0.0), floor_mat)

	# 2. Suspended acoustic ceiling tile slab
	var ceil_tint := Color(0.22, 0.24, 0.26) if biome_id == "self_serve_warehouse" else Color(0.36, 0.38, 0.40)
	var ceil_mat := ProceduralTextures.get_ceiling_material(ceil_tint)
	_add_static_box(root, Vector3(cs, 0.2, cs), Vector3(0.0, ch + 0.1, 0.0), ceil_mat)

	# 3. Structural corner pillar with molded plinth & warehouse safety bumper + hanging aisle banner
	_build_corner_pillar(root, cs, ch, biome_id)
	_build_aisle_sign(root, biome, str(cell_data.get("aisle_label", "A-01")), ch)

	# 4. Overhead Dual-Tube Fluorescent Troffer Fixture (controlled by DayNightManager!)
	_build_ceiling_fixture(root, biome, bool(cell_data.get("is_exit", false)), ch, day_night)

	# 5. Yellow directional showroom floor arrow if on starter path
	var arrow_dir := int(cell_data.get("arrow_dir", -1))
	if arrow_dir >= 0:
		_build_floor_arrow(root, arrow_dir)

	# 6. Perimeter walls with baseboards, wide doorways with jamb trim, and locked Employee Only doors
	var walls: Array = cell_data["walls"]
	var locked_doors: Array = cell_data["locked_doors"]
	var opened_doors: Dictionary = world_deltas.get("opened_doors", {})
	var wall_mat := ProceduralTextures.get_wall_material(biome["wall_color"])

	for d in range(4):
		var is_solid: bool = bool(walls[d])
		var is_locked: bool = bool(locked_doors[d])
		var should_build := (d == WorldGenerator.DIR_N or d == WorldGenerator.DIR_W)
		if d == WorldGenerator.DIR_S and coord.y == world_ref.world_gen.grid_size - 1:
			should_build = true
		if d == WorldGenerator.DIR_E and coord.x == world_ref.world_gen.grid_size - 1:
			should_build = true
		if bool(cell_data.get("is_exit", false)) and d == WorldGenerator.DIR_N:
			should_build = true

		if not should_build:
			continue

		if is_solid:
			_build_wall_segment(root, d, cs, ch, wall_mat, false)
		elif is_locked:
			_build_wall_segment(root, d, cs, ch, wall_mat, true)
			var door_uid := "door_%d_%d_%d" % [coord.x, coord.y, d]
			if not bool(opened_doors.get(door_uid, false)):
				_build_locked_staff_door(root, d, cs, door_uid, world_ref)
		else:
			var is_intro_lobby_seam := bool(cell_data.get("is_spawn", false)) and d == WorldGenerator.DIR_N and world_ref.has_method("is_intro_active") and bool(world_ref.call("is_intro_active"))
			if not is_intro_lobby_seam:
				var nb_coord := coord + WorldGenerator.DIR_OFFSETS[d]
				var nb_cell: Dictionary = world_ref.world_gen.get_cell(nb_coord)
				if not nb_cell.is_empty() and str(nb_cell["biome"]) != biome_id:
					_build_wall_segment(root, d, cs, ch, wall_mat, true)

	# 7. Populate Furniture & Loot Props (respecting saved harvested deltas!)
	var harvested_deltas: Dictionary = world_deltas.get("harvested_props", {})
	for prop_entry in cell_data.get("props", []):
		var uid: String = str(prop_entry["uid"])
		var saved_hp := -1.0
		if harvested_deltas.has(uid):
			saved_hp = float(harvested_deltas[uid])
			if saved_hp <= 0.0:
				continue
		var prop_node := _build_harvestable_prop(prop_entry, world_ref, saved_hp)
		if prop_node:
			root.add_child(prop_node)

	# 8. If this is the deep Warehouse Exit cell, mount the Sealed Fire Exit Loading Bay!
	if bool(cell_data.get("is_exit", false)):
		var exit_ctrl := ExitDoorController.new()
		exit_ctrl.name = "SealedFireExit"
		exit_ctrl.position = Vector3(0.0, 0.0, -cs * 0.5 + 0.35)
		root.add_child(exit_ctrl)
		exit_ctrl.initialize(world_ref, world_deltas.get("exit_state", {}))

	return root


static func _build_corner_pillar(parent: Node3D, cs: float, ch: float, biome_id: String) -> void:
	var ppos := Vector3(-cs * 0.45, 0.0, -cs * 0.45)
	var pillar_mat := ProceduralTextures.get_wall_material(Color(0.76, 0.78, 0.80))
	var trim_mat := ProceduralTextures.get_metal_material(Color(0.28, 0.30, 0.34), 0.45, 0.65)
	_add_static_box(parent, Vector3(0.56, ch, 0.56), Vector3(ppos.x, ch * 0.5, ppos.z), pillar_mat)
	# Molded base plinth + top capital
	var base_mat := ProceduralTextures.get_hazard_stripe_material() if biome_id == "self_serve_warehouse" else trim_mat
	_add_mesh_box(parent, Vector3(0.68, 0.55 if biome_id == "self_serve_warehouse" else 0.18, 0.68), Vector3(ppos.x, 0.275 if biome_id == "self_serve_warehouse" else 0.09, ppos.z), base_mat)
	_add_mesh_box(parent, Vector3(0.68, 0.18, 0.68), Vector3(ppos.x, ch - 0.09, ppos.z), trim_mat)


static func _build_wall_segment(parent: Node3D, dir: int, cs: float, ch: float, mat: StandardMaterial3D, has_doorway: bool) -> void:
	var holder := Node3D.new()
	match dir:
		WorldGenerator.DIR_N:
			holder.position = Vector3(0.0, 0.0, -cs * 0.5)
		WorldGenerator.DIR_S:
			holder.position = Vector3(0.0, 0.0, cs * 0.5)
			holder.rotation.y = PI
		WorldGenerator.DIR_W:
			holder.position = Vector3(-cs * 0.5, 0.0, 0.0)
			holder.rotation.y = PI * 0.5
		WorldGenerator.DIR_E:
			holder.position = Vector3(cs * 0.5, 0.0, 0.0)
			holder.rotation.y = -PI * 0.5
	parent.add_child(holder)

	var base_trim := ProceduralTextures.get_colored_material(Color(0.22, 0.24, 0.28), 0.55, 0.25)

	if not has_doorway:
		_add_static_box(holder, Vector3(cs, ch, WALL_THICKNESS), Vector3(0.0, ch * 0.5, 0.0), mat)
		# Crisp baseboards on both sides
		_add_mesh_box(holder, Vector3(cs, 0.14, WALL_THICKNESS + 0.05), Vector3(0.0, 0.07, 0.0), base_trim)
		_add_mesh_box(holder, Vector3(cs, 0.10, WALL_THICKNESS + 0.04), Vector3(0.0, ch - 0.05, 0.0), base_trim)
	else:
		var side_w := (cs - DOOR_WIDTH) * 0.5
		var side_x := DOOR_WIDTH * 0.5 + side_w * 0.5
		_add_static_box(holder, Vector3(side_w, ch, WALL_THICKNESS), Vector3(-side_x, ch * 0.5, 0.0), mat)
		_add_static_box(holder, Vector3(side_w, ch, WALL_THICKNESS), Vector3(side_x, ch * 0.5, 0.0), mat)
		var top_h := ch - DOOR_HEIGHT
		_add_static_box(holder, Vector3(DOOR_WIDTH, top_h, WALL_THICKNESS), Vector3(0.0, DOOR_HEIGHT + top_h * 0.5, 0.0), mat)
		# Baseboards on side wall panels + crisp metal doorway frame trim
		_add_mesh_box(holder, Vector3(side_w, 0.14, WALL_THICKNESS + 0.05), Vector3(-side_x, 0.07, 0.0), base_trim)
		_add_mesh_box(holder, Vector3(side_w, 0.14, WALL_THICKNESS + 0.05), Vector3(side_x, 0.07, 0.0), base_trim)
		var frame_mat := ProceduralTextures.get_metal_material(Color(0.32, 0.35, 0.40), 0.38, 0.72)
		_add_mesh_box(holder, Vector3(0.10, DOOR_HEIGHT, WALL_THICKNESS + 0.06), Vector3(-DOOR_WIDTH * 0.5 + 0.05, DOOR_HEIGHT * 0.5, 0.0), frame_mat)
		_add_mesh_box(holder, Vector3(0.10, DOOR_HEIGHT, WALL_THICKNESS + 0.06), Vector3(DOOR_WIDTH * 0.5 - 0.05, DOOR_HEIGHT * 0.5, 0.0), frame_mat)
		_add_mesh_box(holder, Vector3(DOOR_WIDTH, 0.12, WALL_THICKNESS + 0.06), Vector3(0.0, DOOR_HEIGHT - 0.06, 0.0), frame_mat)


static func _build_locked_staff_door(parent: Node3D, dir: int, cs: float, door_uid: String, world_ref: Node) -> void:
	var door := HarvestableProp.new()
	door.setup_locked_door(door_uid, world_ref)
	match dir:
		WorldGenerator.DIR_N:
			door.position = Vector3(0.0, 0.0, -cs * 0.5)
		WorldGenerator.DIR_S:
			door.position = Vector3(0.0, 0.0, cs * 0.5)
			door.rotation.y = PI
		WorldGenerator.DIR_W:
			door.position = Vector3(-cs * 0.5, 0.0, 0.0)
			door.rotation.y = PI * 0.5
		WorldGenerator.DIR_E:
			door.position = Vector3(cs * 0.5, 0.0, 0.0)
			door.rotation.y = -PI * 0.5

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(DOOR_WIDTH, DOOR_HEIGHT, 0.24)
	col.shape = box
	col.position = Vector3(0.0, DOOR_HEIGHT * 0.5, 0.0)
	door.add_child(col)

	var vis := Node3D.new()
	door.add_child(vis)
	door.set_visual_root(vis)

	var door_mat := ProceduralTextures.get_metal_material(Color(0.56, 0.16, 0.16), 0.48, 0.35)
	var trim_mat := ProceduralTextures.get_metal_material(Color(0.32, 0.10, 0.10), 0.55, 0.45)
	var bar_mat := ProceduralTextures.get_metal_material(Color(0.84, 0.86, 0.88), 0.25, 0.85)
	# Double-leaf heavy industrial doors with center mullion + kickplate + vision slits + panic push-bars
	_add_mesh_box(vis, Vector3(DOOR_WIDTH - 0.16, DOOR_HEIGHT - 0.08, 0.16), Vector3(0.0, DOOR_HEIGHT * 0.5, 0.0), door_mat)
	_add_mesh_box(vis, Vector3(0.08, DOOR_HEIGHT - 0.08, 0.20), Vector3(0.0, DOOR_HEIGHT * 0.5, 0.0), trim_mat)
	_add_mesh_box(vis, Vector3(DOOR_WIDTH - 0.20, 0.42, 0.20), Vector3(0.0, 0.22, 0.0), bar_mat)
	# Cylindrical panic push bars on both sides
	for side in [-1.0, 1.0]:
		_add_cyl(vis, 0.04, 0.04, 1.9, Vector3(0.0, 1.08, side * 0.15), bar_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
		_add_mesh_box(vis, Vector3(0.10, 0.14, 0.14), Vector3(-0.88, 1.08, side * 0.11), trim_mat)
		_add_mesh_box(vis, Vector3(0.10, 0.14, 0.14), Vector3(0.88, 1.08, side * 0.11), trim_mat)

	for side in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "EMPLOYEE ONLY\n[LOCKED - TIER 2 CROWBAR]"
		lbl.font_size = 28
		lbl.pixel_size = 0.005
		lbl.modulate = Color(1.0, 0.90, 0.24)
		lbl.position = Vector3(0.0, 2.08, side * 0.12)
		if side < 0.0:
			lbl.rotation.y = PI
		vis.add_child(lbl)

	parent.add_child(door)


static func _build_ceiling_fixture(parent: Node3D, biome: Dictionary, is_exit: bool, ch: float, day_night: Node) -> void:
	var fixture := Node3D.new()
	fixture.position = Vector3(0.0, ch - 0.08, 0.0)
	parent.add_child(fixture)

	# Metallic recessed industrial troffer housing + side reflectors
	var housing_mat := ProceduralTextures.get_metal_material(Color(0.76, 0.78, 0.82), 0.35, 0.72)
	var troffer_box := _add_mesh_box(fixture, Vector3(3.1, 0.10, 0.68), Vector3(0.0, 0.02, 0.0), housing_mat)
	troffer_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Twin cylindrical fluorescent light tubes powered by custom fluorescent_light.gdshader!
	var tube_col: Color = Color(1.0, 0.22, 0.18) if is_exit else biome["light_color"]
	var tube_mat: Material
	var fluor_shader := load("res://assets/shaders/fluorescent_light.gdshader") as Shader
	if fluor_shader:
		var sm := ShaderMaterial.new()
		sm.shader = fluor_shader
		sm.set_shader_parameter("tube_color", tube_col)
		sm.set_shader_parameter("emission_energy", 1.5 if is_exit else 2.8)
		sm.set_shader_parameter("flicker_strength", 0.0)
		sm.set_shader_parameter("phase_offset", randf_range(0.0, TAU))
		tube_mat = sm
	else:
		var std := StandardMaterial3D.new()
		std.albedo_color = Color(0.96, 0.97, 1.0)
		std.emission_enabled = true
		std.emission = tube_col
		std.emission_energy_multiplier = 2.6 if not is_exit else 1.4
		tube_mat = std

	for tz in [-0.15, 0.15]:
		var tube_mi := _add_cyl(fixture, 0.042, 0.042, 2.86, Vector3(0.0, -0.06, tz), tube_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
		tube_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lx in [-1.0, 0.0, 1.0]:
		var louver := _add_mesh_box(fixture, Vector3(0.04, 0.09, 0.62), Vector3(lx, -0.05, 0.0), housing_mat)
		louver.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Downward-facing wide SpotLight3D: 6x faster shadow maps than OmniLight cubemaps
	# while casting natural crisp overhead shadows from furniture, Staff, and the player onto the floor!
	var light := SpotLight3D.new()
	light.position = Vector3(0.0, -0.22, 0.0)
	light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	light.light_color = Color(1.0, 0.42, 0.36) if is_exit else biome["light_color"]
	light.light_energy = float(biome.get("light_energy", 1.3)) * (1.45 if is_exit else 2.35)
	light.spot_range = 16.0
	light.spot_attenuation = 1.25
	light.spot_angle = 74.0
	light.spot_angle_attenuation = 0.55
	light.shadow_enabled = true
	light.shadow_bias = 0.045
	light.shadow_normal_bias = 1.4
	light.shadow_blur = 1.75
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28.0
	light.distance_fade_length = 12.0
	fixture.add_child(light)

	if day_night and day_night.has_method("register_ceiling_light"):
		day_night.call("register_ceiling_light", light, tube_mat, light.light_energy, is_exit, tube_col)


static func _build_aisle_sign(parent: Node3D, biome: Dictionary, aisle_label: String, ch: float) -> void:
	var sign_root := Node3D.new()
	sign_root.position = Vector3(0.0, ch - 0.85, 0.0)
	parent.add_child(sign_root)

	var wire_mat := ProceduralTextures.get_metal_material(Color(0.56, 0.58, 0.62), 0.3, 0.8)
	# Twin steel suspension rods to the ceiling
	for sx in [-1.35, 1.35]:
		_add_cyl(sign_root, 0.016, 0.016, 0.82, Vector3(sx, 0.46, 0.0), wire_mat, Vector3.ZERO, 8)

	var board_mat := ProceduralTextures.get_colored_material(biome["sign_color"], 0.48)
	var trim_mat := ProceduralTextures.get_colored_material(Color(0.98, 0.84, 0.10), 0.45)
	_add_mesh_box(sign_root, Vector3(3.5, 0.62, 0.08), Vector3.ZERO, board_mat)
	_add_mesh_box(sign_root, Vector3(3.54, 0.06, 0.10), Vector3(0.0, -0.31, 0.0), trim_mat)

	for side in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "%s  |  %s" % [aisle_label, str(biome["sign_code"])]
		lbl.font_size = 24
		lbl.pixel_size = 0.0045
		lbl.modulate = Color(1.0, 0.90, 0.18)
		lbl.position = Vector3(0.0, 0.02, side * 0.06)
		if side < 0.0:
			lbl.rotation.y = PI
		sign_root.add_child(lbl)


static func _build_floor_arrow(parent: Node3D, dir: int) -> void:
	var quad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 1.9)
	quad.mesh = pm
	quad.material_override = ProceduralTextures.get_arrow_material()
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = Vector3(0.0, 0.015, 0.0)
	match dir:
		WorldGenerator.DIR_N: quad.rotation.y = 0.0
		WorldGenerator.DIR_E: quad.rotation.y = -PI * 0.5
		WorldGenerator.DIR_S: quad.rotation.y = PI
		WorldGenerator.DIR_W: quad.rotation.y = PI * 0.5
	parent.add_child(quad)


static func _build_harvestable_prop(prop_entry: Dictionary, world_ref: Node, saved_hp: float) -> HarvestableProp:
	var pid: String = str(prop_entry["prop_id"])
	var def := PropDB.get_prop(pid)
	if def.is_empty():
		return null

	var node := HarvestableProp.new()
	node.setup_prop(str(prop_entry["uid"]), pid, world_ref, saved_hp)
	node.position = prop_entry["local_pos"]
	node.rotation.y = float(prop_entry["rot_y"])

	var sz: Vector3 = def.get("size", Vector3(1.2, 1.0, 1.0))
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	col.position = Vector3(0.0, sz.y * 0.5, 0.0)
	node.add_child(col)

	var vis := Node3D.new()
	node.add_child(vis)
	node.set_visual_root(vis)

	var base_col: Color = def.get("color", Color(0.7, 0.6, 0.5))
	var shape_kind: String = str(def.get("shape", "crate"))
	var emissive := bool(def.get("emissive", false))
	_populate_prop_mesh(vis, pid, shape_kind, sz, base_col, emissive)
	return node


static func _populate_prop_mesh(vis: Node3D, pid: String, kind: String, sz: Vector3, col: Color, emissive: bool) -> void:
	var wood_mat := ProceduralTextures.get_wood_material(col)
	var wood_dark := ProceduralTextures.get_wood_material(col.darkened(0.28))
	var fabric_mat := ProceduralTextures.get_fabric_material(col)
	var fabric_dark := ProceduralTextures.get_fabric_material(col.darkened(0.22))
	var fabric_light := ProceduralTextures.get_fabric_material(col.lightened(0.18))
	var steel_mat := ProceduralTextures.get_metal_material(Color(0.74, 0.78, 0.82), 0.28, 0.82)
	var dark_metal := ProceduralTextures.get_metal_material(Color(0.22, 0.24, 0.28), 0.42, 0.72)
	var cardboard_mat := ProceduralTextures.get_cardboard_material(Color(0.74, 0.58, 0.38))

	match kind:
		"sofa":
			# Tapered oak feet, upholstered plinth, 3 plush rounded seat cushions,
			# tufted backrest cushions, rolled cylindrical armrests, and throw pillows!
			var leg_mat := ProceduralTextures.get_wood_material(Color(0.46, 0.30, 0.18))
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					_add_cyl(vis, 0.032, 0.020, 0.14, Vector3(lx * (sz.x * 0.44), 0.07, lz * (sz.z * 0.38)), leg_mat, Vector3.ZERO, 10)
			# Base underframe
			_add_mesh_box(vis, Vector3(sz.x - 0.06, 0.16, sz.z * 0.84), Vector3(0.0, 0.21, 0.04), fabric_dark)
			# 3 plush rounded seat cushions
			var cw := (sz.x - 0.48) / 3.0
			for i in range(3):
				var cx := -cw + float(i) * cw
				_add_mesh_box(vis, Vector3(cw - 0.03, 0.17, sz.z * 0.64), Vector3(cx, 0.37, 0.08), fabric_mat)
				_add_cyl(vis, 0.085, 0.085, cw - 0.04, Vector3(cx, 0.37, sz.z * 0.40), fabric_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
				# Contoured backrest cushion
				var bk := _add_mesh_box(vis, Vector3(cw - 0.04, sz.y * 0.48, 0.18), Vector3(cx, sz.y * 0.67, -sz.z * 0.26), fabric_light)
				bk.rotation.x = -0.14
			# Solid rear shell
			_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.72, 0.16), Vector3(0.0, sz.y * 0.54, -sz.z * 0.40), fabric_dark)
			# Rolled upholstered armrests
			for side in [-1.0, 1.0]:
				_add_mesh_box(vis, Vector3(0.22, sz.y * 0.42, sz.z * 0.84), Vector3(side * (sz.x * 0.44), 0.40, 0.04), fabric_dark)
				_add_cyl(vis, 0.115, 0.115, sz.z * 0.84, Vector3(side * (sz.x * 0.44), 0.60, 0.04), fabric_mat, Vector3(PI * 0.5, 0.0, 0.0), 14)
			# Two tilted Scandinavian accent throw pillows
			var accent_p := ProceduralTextures.get_fabric_material(Color(0.94, 0.78, 0.22))
			var p1 := _add_sphere(vis, 0.19, 0.32, Vector3(-sz.x * 0.32, 0.56, -0.08), accent_p, Vector3(1.0, 1.1, 0.45))
			p1.rotation = Vector3(-0.2, 0.35, 0.18)
			var p2 := _add_sphere(vis, 0.19, 0.32, Vector3(sz.x * 0.32, 0.56, -0.08), ProceduralTextures.get_fabric_material(Color(0.86, 0.42, 0.32)), Vector3(1.0, 1.1, 0.45))
			p2.rotation = Vector3(-0.2, -0.35, -0.18)

		"bed":
			# Carved hardwood bedframe with posts & finials, thick rounded mattress, folded duvet & plush pillows
			var mattress_mat := ProceduralTextures.get_fabric_material(Color(0.94, 0.92, 0.88))
			var duvet_mat := ProceduralTextures.get_fabric_material(Color(0.24, 0.40, 0.58) if pid == "bed_frame" else Color(0.84, 0.82, 0.76))
			var pillow_mat := ProceduralTextures.get_fabric_material(Color(0.97, 0.97, 0.99))
			if pid == "bed_frame":
				# Four corner legs + headboard posts with rounded finials
				for lx in [-1.0, 1.0]:
					for lz in [-1.0, 1.0]:
						var post_h := sz.y * 1.12 if lz < 0.0 else sz.y * 0.54
						_add_cyl(vis, 0.045, 0.045, post_h, Vector3(lx * (sz.x * 0.46), post_h * 0.5, lz * (sz.z * 0.46)), wood_dark, Vector3.ZERO, 12)
						_add_sphere(vis, 0.058, 0.11, Vector3(lx * (sz.x * 0.46), post_h + 0.03, lz * (sz.z * 0.46)), wood_mat)
				# Slatted headboard panel
				_add_mesh_box(vis, Vector3(sz.x * 0.92, sz.y * 0.74, 0.08), Vector3(0.0, sz.y * 0.64, -sz.z * 0.46), wood_mat)
				_add_mesh_box(vis, Vector3(sz.x * 0.96, 0.08, 0.12), Vector3(0.0, sz.y * 1.02, -sz.z * 0.46), wood_dark)
				# Side rails
				_add_mesh_box(vis, Vector3(sz.x * 0.96, 0.20, sz.z * 0.94), Vector3(0.0, 0.28, 0.0), wood_dark)
			else:
				# Stacked showroom mattresses (3 rounded layers!)
				for layer in range(3):
					var ly := 0.18 + float(layer) * 0.30
					_add_mesh_box(vis, Vector3(sz.x * 0.94, 0.24, sz.z * 0.94), Vector3(0.0, ly, 0.0), mattress_mat if layer != 1 else duvet_mat)
					_add_cyl(vis, 0.12, 0.12, sz.x * 0.94, Vector3(0.0, ly, sz.z * 0.47), mattress_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
				return
			# Thick plush mattress + folded duvet blanket over lower 2/3
			_add_mesh_box(vis, Vector3(sz.x * 0.90, 0.26, sz.z * 0.88), Vector3(0.0, 0.49, 0.0), mattress_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.93, 0.20, sz.z * 0.58), Vector3(0.0, 0.54, sz.z * 0.16), duvet_mat)
			_add_cyl(vis, 0.09, 0.09, sz.x * 0.93, Vector3(0.0, 0.62, -sz.z * 0.12), pillow_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
			# Two plump oval pillows
			for px in [-sz.x * 0.22, sz.x * 0.22]:
				_add_sphere(vis, 0.30, 0.22, Vector3(px, 0.68, -sz.z * 0.28), pillow_mat, Vector3(1.15, 0.55, 0.72))

		"table":
			# Beveled tabletop, apron skirt, tapered cylindrical legs with metal ferrules + tabletop styling
			_add_mesh_box(vis, Vector3(sz.x, 0.06, sz.z), Vector3(0.0, sz.y - 0.03, 0.0), wood_mat)
			_add_mesh_box(vis, Vector3(sz.x - 0.10, 0.07, sz.z - 0.10), Vector3(0.0, sz.y - 0.09, 0.0), wood_dark)
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					var leg_x: float = lx * (sz.x * 0.43)
					var leg_z: float = lz * (sz.z * 0.40)
					_add_cyl(vis, 0.042, 0.028, sz.y - 0.10, Vector3(leg_x, (sz.y - 0.10) * 0.5, leg_z), wood_dark, Vector3.ZERO, 12)
					_add_cyl(vis, 0.030, 0.030, 0.06, Vector3(leg_x, 0.03, leg_z), steel_mat, Vector3.ZERO, 10)
			if pid == "particle_desk":
				# Side drawer pedestal with brushed steel handles + small showroom desk lamp
				_add_mesh_box(vis, Vector3(0.42, sz.y - 0.16, sz.z * 0.84), Vector3(sz.x * 0.28, (sz.y - 0.16) * 0.5, 0.0), wood_mat)
				for dy in [0.22, 0.44, 0.64]:
					_add_mesh_box(vis, Vector3(0.16, 0.025, 0.04), Vector3(sz.x * 0.28, dy, sz.z * 0.43), steel_mat)
				# Ceramic coffee mug on desk
				_add_cyl(vis, 0.045, 0.042, 0.10, Vector3(-sz.x * 0.25, sz.y + 0.05, 0.12), ProceduralTextures.get_colored_material(Color(0.95, 0.84, 0.18), 0.25), Vector3.ZERO, 12)
			else:
				# Woven table runner & ceramic centerpiece bowl
				_add_mesh_box(vis, Vector3(sz.x * 0.82, 0.015, 0.28), Vector3(0.0, sz.y + 0.008, 0.0), ProceduralTextures.get_fabric_material(Color(0.84, 0.82, 0.76)))
				_add_cyl(vis, 0.18, 0.10, 0.10, Vector3(0.0, sz.y + 0.055, 0.0), ProceduralTextures.get_colored_material(Color(0.92, 0.94, 0.96), 0.18), Vector3.ZERO, 16)

		"shelf":
			# Detailed BILLY Bookshelf / Tall Wardrobe / Cookware Display Rack!
			if pid == "wardrobe":
				# Tall double-door wardrobe with crown molding & brushed handles
				_add_mesh_box(vis, Vector3(sz.x, sz.y - 0.12, sz.z), Vector3(0.0, sz.y * 0.5, 0.0), wood_mat)
				_add_mesh_box(vis, Vector3(sz.x + 0.08, 0.08, sz.z + 0.06), Vector3(0.0, sz.y - 0.04, 0.0), wood_dark)
				_add_mesh_box(vis, Vector3(sz.x + 0.04, 0.12, sz.z + 0.02), Vector3(0.0, 0.06, 0.0), wood_dark)
				for sx in [-1.0, 1.0]:
					_add_mesh_box(vis, Vector3(sz.x * 0.45, sz.y - 0.26, 0.04), Vector3(sx * (sz.x * 0.24), sz.y * 0.5, sz.z * 0.51), wood_dark)
					_add_cyl(vis, 0.014, 0.014, 0.42, Vector3(sx * 0.08, sz.y * 0.54, sz.z * 0.55), steel_mat, Vector3.ZERO, 8)
			else:
				# Multi-shelf unit with crown/plinth + colorful books, bowls, skillets & vases!
				var frame_m := dark_metal if pid == "cookware_display" else wood_dark
				var board_m := steel_mat if pid == "cookware_display" else wood_mat
				_add_mesh_box(vis, Vector3(0.06, sz.y, sz.z), Vector3(-sz.x * 0.47, sz.y * 0.5, 0.0), frame_m)
				_add_mesh_box(vis, Vector3(0.06, sz.y, sz.z), Vector3(sz.x * 0.47, sz.y * 0.5, 0.0), frame_m)
				_add_mesh_box(vis, Vector3(sz.x, sz.y, 0.04), Vector3(0.0, sz.y * 0.5, -sz.z * 0.47), frame_m)
				_add_mesh_box(vis, Vector3(sz.x + 0.06, 0.07, sz.z + 0.05), Vector3(0.0, sz.y - 0.035, 0.0), frame_m)
				var book_cols := [Color(0.78, 0.22, 0.20), Color(0.14, 0.36, 0.68), Color(0.92, 0.78, 0.18), Color(0.22, 0.56, 0.36), Color(0.88, 0.86, 0.82)]
				for s in range(5):
					var sy := 0.10 + float(s) * ((sz.y - 0.22) / 4.0)
					_add_mesh_box(vis, Vector3(sz.x - 0.08, 0.045, sz.z * 0.92), Vector3(0.0, sy, 0.0), board_m)
					if s < 4:
						if pid == "cookware_display":
							# Cast iron pots & ceramic plate stacks on every shelf!
							_add_cyl(vis, 0.14, 0.13, 0.13, Vector3(-sz.x * 0.24, sy + 0.09, 0.0), dark_metal, Vector3.ZERO, 14)
							_add_cyl(vis, 0.12, 0.11, 0.16, Vector3(sz.x * 0.20, sy + 0.10, 0.0), ProceduralTextures.get_colored_material(Color(0.92, 0.94, 0.96), 0.18), Vector3.ZERO, 14)
						else:
							# Row of colorful hardcover books + decorative vase
							for b in range(5):
								var bx := -sz.x * 0.34 + float(b) * 0.095
								var bh := 0.20 + float((s * 3 + b * 5) % 4) * 0.03
								_add_mesh_box(vis, Vector3(0.055, bh, sz.z * 0.62), Vector3(bx, sy + 0.025 + bh * 0.5, 0.02), ProceduralTextures.get_colored_material(book_cols[(s + b) % book_cols.size()], 0.65))
							_add_cyl(vis, 0.06, 0.08, 0.18, Vector3(sz.x * 0.28, sy + 0.11, 0.0), ProceduralTextures.get_colored_material(book_cols[(s + 2) % book_cols.size()], 0.25), Vector3.ZERO, 12)

		"warehouse_rack":
			# Towering heavy industrial orange/blue rack with cross-bracing, slatted pallets & flat-pack boxes!
			var rack_orange := ProceduralTextures.get_metal_material(col, 0.42, 0.65)
			var rack_blue := ProceduralTextures.get_metal_material(Color(0.08, 0.30, 0.64), 0.45, 0.62)
			var pallet_wood := ProceduralTextures.get_wood_material(Color(0.62, 0.46, 0.28), 0.85)
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					_add_mesh_box(vis, Vector3(0.11, sz.y, 0.11), Vector3(lx * (sz.x * 0.46), sz.y * 0.5, lz * (sz.z * 0.44)), rack_blue)
				# Side diagonal cross braces between front/rear uprights
				for by in [0.65, 1.65, 2.55]:
					var brace := _add_mesh_box(vis, Vector3(0.05, 0.05, sz.z * 0.96), Vector3(lx * (sz.x * 0.46), by, 0.0), rack_blue)
					brace.rotation.x = 0.42 if int(by) % 2 == 0 else -0.42
			for lvl in [0.18, 1.18, 2.18]:
				# Safety orange front & back load beams
				_add_mesh_box(vis, Vector3(sz.x, 0.11, 0.07), Vector3(0.0, lvl, sz.z * 0.44), rack_orange)
				_add_mesh_box(vis, Vector3(sz.x, 0.11, 0.07), Vector3(0.0, lvl, -sz.z * 0.44), rack_orange)
				# Wooden slatted pallet + varied corrugated IKEA flat-pack cartons!
				_add_mesh_box(vis, Vector3(sz.x * 0.88, 0.06, sz.z * 0.86), Vector3(0.0, lvl + 0.08, 0.0), pallet_wood)
				_add_mesh_box(vis, Vector3(sz.x * 0.38, 0.62, sz.z * 0.78), Vector3(-sz.x * 0.22, lvl + 0.42, 0.0), cardboard_mat)
				_add_mesh_box(vis, Vector3(sz.x * 0.34, 0.48, sz.z * 0.74), Vector3(sz.x * 0.21, lvl + 0.35, 0.02), ProceduralTextures.get_cardboard_material(Color(0.68, 0.52, 0.34)))
				_add_mesh_box(vis, Vector3(sz.x * 0.30, 0.24, sz.z * 0.68), Vector3(sz.x * 0.21, lvl + 0.71, 0.0), cardboard_mat)

		"cart":
			# Tubular steel flatbed IKEA shopping trolley with 4 rolling caster wheels & stacked flat-packs!
			var grip_mat := ProceduralTextures.get_colored_material(Color(0.05, 0.30, 0.68), 0.45)
			var rubber_mat := ProceduralTextures.get_colored_material(Color(0.10, 0.11, 0.12), 0.88)
			# 4 cylindrical caster wheels
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					_add_cyl(vis, 0.085, 0.085, 0.05, Vector3(lx * (sz.x * 0.40), 0.085, lz * (sz.z * 0.38)), rubber_mat, Vector3(PI * 0.5, 0.0, 0.0), 14)
					_add_cyl(vis, 0.032, 0.032, 0.07, Vector3(lx * (sz.x * 0.40), 0.085, lz * (sz.z * 0.38)), steel_mat, Vector3(PI * 0.5, 0.0, 0.0), 10)
			# Tubular perimeter deck & wire slats
			_add_mesh_box(vis, Vector3(sz.x, 0.06, sz.z), Vector3(0.0, 0.22, 0.0), steel_mat)
			for lz in [-sz.z * 0.44, sz.z * 0.44]:
				_add_cyl(vis, 0.025, 0.025, sz.y * 0.86, Vector3(-sz.x * 0.46, 0.22 + sz.y * 0.43, lz), steel_mat, Vector3.ZERO, 10)
			# Horizontal push handle with blue IKEA handgrip
			_add_cyl(vis, 0.030, 0.030, sz.z * 0.92, Vector3(-sz.x * 0.46, sz.y * 1.02, 0.0), grip_mat, Vector3(PI * 0.5, 0.0, 0.0), 12)
			# Flat-pack packages loaded onto cart
			_add_mesh_box(vis, Vector3(sz.x * 0.72, 0.22, sz.z * 0.78), Vector3(0.10, 0.36, 0.0), cardboard_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.54, 0.24, sz.z * 0.62), Vector3(0.14, 0.59, 0.0), ProceduralTextures.get_cardboard_material(Color(0.68, 0.52, 0.34)))

		"mirror":
			# Mitered 4-piece beveled wooden frame + gleaming specular mirror + rear A-frame easel leg
			var fw := 0.11
			_add_mesh_box(vis, Vector3(fw, sz.y, 0.09), Vector3(-sz.x * 0.5 + fw * 0.5, sz.y * 0.5, 0.0), wood_dark)
			_add_mesh_box(vis, Vector3(fw, sz.y, 0.09), Vector3(sz.x * 0.5 - fw * 0.5, sz.y * 0.5, 0.0), wood_dark)
			_add_mesh_box(vis, Vector3(sz.x - fw * 2.0, fw, 0.09), Vector3(0.0, sz.y - fw * 0.5, 0.0), wood_dark)
			_add_mesh_box(vis, Vector3(sz.x - fw * 2.0, fw, 0.09), Vector3(0.0, fw * 0.5, 0.0), wood_dark)
			var mirror_glass := ProceduralTextures.get_colored_material(Color(0.80, 0.92, 0.98), 0.05, 0.94)
			_add_mesh_box(vis, Vector3(sz.x - fw * 2.0, sz.y - fw * 2.0, 0.03), Vector3(0.0, sz.y * 0.5, 0.01), mirror_glass)
			var strut := _add_mesh_box(vis, Vector3(0.07, sz.y * 0.78, 0.06), Vector3(0.0, sz.y * 0.38, -0.26), wood_mat)
			strut.rotation.x = 0.28

		"plant":
			# Sculpted tapered terracotta cylindrical planter + rim + soil dome + woody stems + 12 fanned foliage blades!
			var pot_mat := ProceduralTextures.get_colored_material(Color(0.72, 0.40, 0.25), 0.78)
			var soil_mat := ProceduralTextures.get_colored_material(Color(0.22, 0.15, 0.10), 0.96)
			var stem_mat := ProceduralTextures.get_wood_material(Color(0.36, 0.28, 0.18))
			var leaf_a := ProceduralTextures.get_foliage_material(Color(0.20, 0.60, 0.24))
			var leaf_b := ProceduralTextures.get_foliage_material(Color(0.28, 0.70, 0.30))
			var pot_h := sz.y * 0.42
			var pot_r := minf(sz.x, sz.z) * 0.34
			_add_cyl(vis, pot_r, pot_r * 0.74, pot_h, Vector3(0.0, pot_h * 0.5, 0.0), pot_mat, Vector3.ZERO, 20)
			_add_cyl(vis, pot_r * 1.08, pot_r * 1.06, 0.07, Vector3(0.0, pot_h - 0.02, 0.0), pot_mat, Vector3.ZERO, 20)
			_add_sphere(vis, pot_r * 0.90, 0.16, Vector3(0.0, pot_h, 0.0), soil_mat, Vector3(1.0, 0.45, 1.0))
			# Central branching stalks + fanned leafy fronds
			for i in range(10):
				var ang := float(i) * TAU / 10.0 + (0.25 if i % 2 == 0 else 0.0)
				var tilt := 0.42 + (0.26 if i % 2 == 0 else 0.0)
				var frond_h := sz.y * (0.48 if i % 2 == 0 else 0.38)
				var stem := _add_cyl(vis, 0.016, 0.024, frond_h, Vector3(cos(ang) * 0.10, pot_h + frond_h * 0.38, sin(ang) * 0.10), stem_mat, Vector3.ZERO, 8)
				stem.rotation = Vector3(sin(ang) * tilt, 0.0, -cos(ang) * tilt)
				var leaf := _add_sphere(vis, 0.18, 0.44, Vector3(cos(ang) * (0.26 + (0.12 if i % 2 == 0 else 0.0)), pot_h + frond_h * 0.72, sin(ang) * (0.26 + (0.12 if i % 2 == 0 else 0.0))), leaf_a if i % 2 == 0 else leaf_b, Vector3(0.95, 1.25, 0.24))
				leaf.rotation = Vector3(tilt * 0.8, -ang + PI * 0.5, 0.0)

		"rack":
			# Chrome curtain display stand with cylindrical rail, pleated draped fabric folds & rolled rugs!
			for sx in [-1.0, 1.0]:
				_add_cyl(vis, 0.032, 0.032, sz.y, Vector3(sx * (sz.x * 0.46), sz.y * 0.5, 0.0), steel_mat, Vector3.ZERO, 12)
				_add_mesh_box(vis, Vector3(0.10, 0.05, sz.z * 0.92), Vector3(sx * (sz.x * 0.46), 0.025, 0.0), dark_metal)
			_add_cyl(vis, 0.026, 0.026, sz.x + 0.14, Vector3(0.0, sz.y - 0.08, 0.0), steel_mat, Vector3(0.0, 0.0, PI * 0.5), 12)
			# 8 undulating pleated cylindrical curtain folds
			var pleat_count := 8
			for i in range(pleat_count):
				var px := lerpf(-sz.x * 0.38, sz.x * 0.38, float(i) / float(pleat_count - 1))
				var pz := 0.035 if (i % 2 == 0) else -0.035
				_add_cyl(vis, 0.068, 0.078, sz.y * 0.78, Vector3(px, sz.y * 0.50, pz), fabric_mat if i < 4 else fabric_light, Vector3.ZERO, 12)
			# 2 rolled carpets resting across the base
			_add_cyl(vis, 0.095, 0.095, sz.x * 0.84, Vector3(0.0, 0.12, 0.14), ProceduralTextures.get_fabric_material(Color(0.28, 0.44, 0.62)), Vector3(0.0, 0.0, PI * 0.5), 14)

		"counter":
			# Model Kitchen Island OR Food Court Hot Meatball Buffet!
			var top_mat := ProceduralTextures.get_colored_material(Color(0.88, 0.88, 0.86), 0.25, 0.08)
			_add_mesh_box(vis, Vector3(sz.x - 0.06, 0.12, sz.z - 0.12), Vector3(0.0, 0.06, 0.0), dark_metal)
			_add_mesh_box(vis, Vector3(sz.x, sz.y - 0.20, sz.z - 0.06), Vector3(0.0, 0.12 + (sz.y - 0.20) * 0.5, 0.0), wood_mat)
			# 3 recessed cabinet doors + brushed steel bar handles
			var door_w := (sz.x - 0.20) / 3.0
			for i in range(3):
				var dx := -door_w + float(i) * door_w
				_add_mesh_box(vis, Vector3(door_w - 0.04, sz.y - 0.30, 0.04), Vector3(dx, sz.y * 0.50, sz.z * 0.48), wood_dark)
				_add_cyl(vis, 0.012, 0.012, 0.22, Vector3(dx, sz.y * 0.72, sz.z * 0.52), steel_mat, Vector3(0.0, 0.0, PI * 0.5), 8)
			# Overhanging granite countertop
			_add_mesh_box(vis, Vector3(sz.x + 0.10, 0.08, sz.z + 0.10), Vector3(0.0, sz.y - 0.04, 0.0), top_mat)
			if pid == "meatball_buffet":
				# Stainless steel buffet steam pans + glass sneeze guard!
				var glass_guard := StandardMaterial3D.new()
				glass_guard.albedo_color = Color(0.75, 0.90, 0.96, 0.35)
				glass_guard.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass_guard.roughness = 0.08
				for px in [-0.56, 0.0, 0.56]:
					_add_mesh_box(vis, Vector3(0.46, 0.08, 0.54), Vector3(px, sz.y + 0.02, 0.0), steel_mat)
					_add_mesh_box(vis, Vector3(0.38, 0.05, 0.46), Vector3(px, sz.y + 0.05, 0.0), ProceduralTextures.get_colored_material(Color(0.56, 0.28, 0.16) if px <= 0.0 else Color(0.78, 0.14, 0.24), 0.5))
				for sx in [-sz.x * 0.44, sz.x * 0.44]:
					_add_cyl(vis, 0.02, 0.02, 0.50, Vector3(sx, sz.y + 0.25, -0.15), steel_mat, Vector3.ZERO, 8)
				var sg := _add_mesh_box(vis, Vector3(sz.x * 0.94, 0.03, 0.56), Vector3(0.0, sz.y + 0.48, 0.04), glass_guard)
				sg.rotation.x = 0.28
			else:
				# Stainless steel kitchen sink + arched gooseneck faucet
				_add_mesh_box(vis, Vector3(0.62, 0.04, 0.48), Vector3(-0.35, sz.y + 0.01, 0.0), steel_mat)
				_add_cyl(vis, 0.022, 0.026, 0.30, Vector3(-0.35, sz.y + 0.15, -0.26), steel_mat, Vector3.ZERO, 10)
				_add_cyl(vis, 0.018, 0.018, 0.18, Vector3(-0.35, sz.y + 0.29, -0.18), steel_mat, Vector3(PI * 0.5, 0.0, 0.0), 10)

		"kiosk":
			# Glowing LED Lamp Display Kiosk OR Illuminated Bistro Beverage Cooler!
			if pid == "bistro_cooler":
				var cooler_body := ProceduralTextures.get_metal_material(Color(0.18, 0.38, 0.64), 0.35, 0.55)
				var glow_in := ProceduralTextures.get_colored_material(Color(0.74, 0.92, 1.0), 0.15, 0.0, 1.1)
				_add_mesh_box(vis, Vector3(sz.x, sz.y, sz.z), Vector3(0.0, sz.y * 0.5, 0.0), cooler_body)
				_add_mesh_box(vis, Vector3(sz.x * 0.84, sz.y * 0.72, 0.06), Vector3(0.0, sz.y * 0.55, sz.z * 0.48), glow_in)
				# Rows of visible blue water bottles & red jam jars behind glass!
				for row_y in [0.58, 0.96, 1.34]:
					for bx in [-0.34, -0.12, 0.12, 0.34]:
						var bcol := Color(0.22, 0.68, 0.96) if row_y > 0.8 else Color(0.80, 0.14, 0.26)
						_add_cyl(vis, 0.045, 0.048, 0.22, Vector3(bx, row_y, sz.z * 0.52), ProceduralTextures.get_colored_material(bcol, 0.2), Vector3.ZERO, 10)
			else:
				# Lighting Kiosk with warm glowing pendant lamp domes + table lamp shades!
				var kiosk_wood := ProceduralTextures.get_wood_material(Color(0.24, 0.22, 0.24))
				var warm_bulb := ProceduralTextures.get_colored_material(Color(1.0, 0.90, 0.55), 0.15, 0.0, 2.2)
				var shade_w := ProceduralTextures.get_colored_material(Color(0.96, 0.93, 0.84), 0.45, 0.0, 0.75)
				_add_mesh_box(vis, Vector3(sz.x, sz.y, sz.z * 0.45), Vector3(0.0, sz.y * 0.5, -sz.z * 0.24), kiosk_wood)
				_add_mesh_box(vis, Vector3(sz.x, 0.12, sz.z), Vector3(0.0, sz.y - 0.06, 0.0), kiosk_wood)
				_add_mesh_box(vis, Vector3(sz.x, 0.84, sz.z * 0.92), Vector3(0.0, 0.42, 0.0), kiosk_wood)
				# 3 suspended pendant shades hanging from upper valance
				for lx in [-0.38, 0.0, 0.38]:
					_add_cyl(vis, 0.010, 0.010, 0.34, Vector3(lx, sz.y - 0.26, 0.12), dark_metal, Vector3.ZERO, 8)
					_add_cyl(vis, 0.06, 0.16, 0.18, Vector3(lx, sz.y - 0.48, 0.12), shade_w, Vector3.ZERO, 16)
					_add_sphere(vis, 0.065, 0.13, Vector3(lx, sz.y - 0.56, 0.12), warm_bulb)
				# 2 shaded table lamps on counter deck + warm local display lamp glow
				for lx in [-0.30, 0.30]:
					_add_cyl(vis, 0.04, 0.07, 0.22, Vector3(lx, 0.95, 0.12), steel_mat, Vector3.ZERO, 12)
					_add_cyl(vis, 0.11, 0.15, 0.20, Vector3(lx, 1.15, 0.12), shade_w, Vector3.ZERO, 16)
				var kiosk_lamp := SpotLight3D.new()
				kiosk_lamp.position = Vector3(0.0, sz.y - 0.52, 0.20)
				kiosk_lamp.rotation_degrees = Vector3(-72.0, 0.0, 0.0)
				kiosk_lamp.light_color = Color(1.0, 0.88, 0.58)
				kiosk_lamp.light_energy = 1.8
				kiosk_lamp.spot_range = 6.5
				kiosk_lamp.spot_angle = 65.0
				kiosk_lamp.shadow_enabled = true
				kiosk_lamp.shadow_blur = 1.6
				kiosk_lamp.distance_fade_enabled = true
				kiosk_lamp.distance_fade_begin = 14.0
				kiosk_lamp.distance_fade_length = 6.0
				vis.add_child(kiosk_lamp)

		"locker":
			# Louvered industrial Employee Locker / Red-Cross Medical Cabinet / Warehouse Tool Chest!
			var body_m := ProceduralTextures.get_metal_material(col, 0.40, 0.55)
			_add_mesh_box(vis, Vector3(sz.x, sz.y, sz.z), Vector3(0.0, sz.y * 0.5, 0.0), body_m)
			_add_mesh_box(vis, Vector3(sz.x - 0.10, sz.y - 0.12, 0.04), Vector3(0.0, sz.y * 0.5, sz.z * 0.50), ProceduralTextures.get_metal_material(col.darkened(0.12), 0.45, 0.55))
			_add_cyl(vis, 0.018, 0.018, 0.24, Vector3(sz.x * 0.32, sz.y * 0.52, sz.z * 0.55), steel_mat, Vector3.ZERO, 10)
			if pid == "medical_cabinet":
				# Bold raised red medical cross emblem on front!
				var cross_red := ProceduralTextures.get_colored_material(Color(0.90, 0.14, 0.14), 0.35)
				_add_mesh_box(vis, Vector3(0.12, 0.38, 0.04), Vector3(0.0, sz.y * 0.58, sz.z * 0.54), cross_red)
				_add_mesh_box(vis, Vector3(0.38, 0.12, 0.04), Vector3(0.0, sz.y * 0.58, sz.z * 0.54), cross_red)
			else:
				# Louver ventilation vents near top
				for vy in range(4):
					_add_mesh_box(vis, Vector3(sz.x * 0.52, 0.025, 0.05), Vector3(0.0, sz.y * 0.82 - float(vy) * 0.055, sz.z * 0.52), dark_metal)

		_:
			# Detailed Flat-pack Cardboard Stacks / Wooden Pallets / Parts Bins / Security Crates!
			if pid == "allen_drop_bin" or pid == "hardware_shelf":
				var bin_mat := ProceduralTextures.get_metal_material(col, 0.45, 0.40)
				_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.84, sz.z), Vector3(0.0, sz.y * 0.42, 0.0), bin_mat)
				_add_mesh_box(vis, Vector3(sz.x + 0.08, 0.08, sz.z + 0.08), Vector3(0.0, sz.y * 0.86, 0.0), ProceduralTextures.get_colored_material(Color(0.98, 0.84, 0.12), 0.45))
				# Visible small boxes & silver wrench parts resting on top
				for bx in [-0.22, 0.22]:
					_add_mesh_box(vis, Vector3(0.30, 0.16, 0.32), Vector3(bx, sz.y * 0.94, 0.0), cardboard_mat)
			elif pid == "security_crate":
				var heavy_m := ProceduralTextures.get_metal_material(col, 0.48, 0.72)
				_add_mesh_box(vis, sz, Vector3(0.0, sz.y * 0.5, 0.0), heavy_m)
				for rx in [-sz.x * 0.44, 0.0, sz.x * 0.44]:
					_add_mesh_box(vis, Vector3(0.10, sz.y + 0.05, sz.z + 0.06), Vector3(rx, sz.y * 0.5, 0.0), dark_metal)
				_add_mesh_box(vis, Vector3(0.28, 0.14, 0.08), Vector3(0.0, sz.y * 0.65, sz.z * 0.52), ProceduralTextures.get_colored_material(Color(0.96, 0.74, 0.12), 0.35, 0.6))
			else:
				# Multi-box realistic stacked corrugated flat-pack pallet
				var pallet_w := ProceduralTextures.get_wood_material(Color(0.58, 0.42, 0.25), 0.86)
				_add_mesh_box(vis, Vector3(sz.x, 0.12, sz.z), Vector3(0.0, 0.06, 0.0), pallet_w)
				_add_mesh_box(vis, Vector3(sz.x * 0.92, sz.y * 0.44, sz.z * 0.88), Vector3(0.0, 0.12 + sz.y * 0.22, 0.0), cardboard_mat)
				var top_box := _add_mesh_box(vis, Vector3(sz.x * 0.76, sz.y * 0.38, sz.z * 0.74), Vector3(0.05, 0.12 + sz.y * 0.63, -0.04), ProceduralTextures.get_cardboard_material(col.lightened(0.08)))
				top_box.rotation.y = 0.14
				# White barcode shipping sticker
				_add_mesh_box(vis, Vector3(0.28, 0.18, 0.02), Vector3(-0.18, 0.12 + sz.y * 0.26, sz.z * 0.45), ProceduralTextures.get_colored_material(Color(0.96, 0.96, 0.94), 0.6))


static func _add_static_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	parent.add_child(body)
	return body


static func _add_mesh_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 14) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 16
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi
