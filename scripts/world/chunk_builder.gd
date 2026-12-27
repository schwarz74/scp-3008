class_name ChunkBuilder
extends RefCounted
## Builds rich procedural 3D geometry for a single 12m x 12m IKEA store cell:
## floors, ceilings, overhead fluorescent fixtures, display walls, doorways,
## hanging department signage, yellow floor arrows, locked Employee Only doors,
## detailed multi-part furniture props, and the Sealed Fire Exit Loading Bay.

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
	var biome := BiomeDB.get_biome(str(cell_data["biome"]))

	# 1. Floor slab with biome texture
	var floor_mat := ProceduralTextures.get_floor_material(str(biome["floor_style"]), biome["floor_color"])
	_add_static_box(root, Vector3(cs, 0.2, cs), Vector3(0.0, -0.1, 0.0), floor_mat)

	# 2. Ceiling slab
	var ceil_mat := ProceduralTextures.get_wall_material(Color(0.24, 0.25, 0.27))
	_add_static_box(root, Vector3(cs, 0.2, cs), Vector3(0.0, ch + 0.1, 0.0), ceil_mat)

	# 3. Structural corner pillar + hanging IKEA department aisle banner
	var pillar_mat := ProceduralTextures.get_wall_material(Color(0.76, 0.78, 0.80))
	_add_static_box(root, Vector3(0.55, ch, 0.55), Vector3(-cs * 0.45, ch * 0.5, -cs * 0.45), pillar_mat)
	_build_aisle_sign(root, biome, str(cell_data.get("aisle_label", "A-01")), ch)

	# 4. Overhead Fluorescent Ceiling Light Fixture (controlled by DayNightManager!)
	_build_ceiling_fixture(root, biome, bool(cell_data.get("is_exit", false)), ch, day_night)

	# 5. Yellow directional showroom floor arrow if on starter path
	var arrow_dir := int(cell_data.get("arrow_dir", -1))
	if arrow_dir >= 0:
		_build_floor_arrow(root, arrow_dir)

	# 6. Perimeter walls, wide doorways, and locked Employee Only doors
	var walls: Array = cell_data["walls"]
	var locked_doors: Array = cell_data["locked_doors"]
	var opened_doors: Dictionary = world_deltas.get("opened_doors", {})
	var wall_mat := ProceduralTextures.get_wall_material(biome["wall_color"])

	# Build North & West walls for every cell, plus South & East on outer edges (or for locked doors)
	for d in range(4):
		var is_solid: bool = bool(walls[d])
		var is_locked: bool = bool(locked_doors[d])
		# Only construct North & West partitions once per shared edge to avoid z-fighting;
		# South & East built when they are outer boundary walls.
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
			# Open partition with display header arch when changing biomes
			# (skip north edge of spawn_cell while the parking lot intro lobby connects directly)
			var is_intro_lobby_seam := bool(cell_data.get("is_spawn", false)) and d == WorldGenerator.DIR_N and world_ref.has_method("is_intro_active") and bool(world_ref.call("is_intro_active"))
			if not is_intro_lobby_seam:
				var nb_coord := coord + WorldGenerator.DIR_OFFSETS[d]
				var nb_cell: Dictionary = world_ref.world_gen.get_cell(nb_coord)
				if not nb_cell.is_empty() and str(nb_cell["biome"]) != str(cell_data["biome"]):
					_build_wall_segment(root, d, cs, ch, wall_mat, true)

	# 7. Populate Furniture & Loot Props (respecting saved harvested deltas!)
	var harvested_deltas: Dictionary = world_deltas.get("harvested_props", {})
	for prop_entry in cell_data.get("props", []):
		var uid: String = str(prop_entry["uid"])
		var saved_hp := -1.0
		if harvested_deltas.has(uid):
			saved_hp = float(harvested_deltas[uid])
			if saved_hp <= 0.0:
				continue # Already harvested!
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

	if not has_doorway:
		_add_static_box(holder, Vector3(cs, ch, WALL_THICKNESS), Vector3(0.0, ch * 0.5, 0.0), mat)
	else:
		var side_w := (cs - DOOR_WIDTH) * 0.5
		_add_static_box(holder, Vector3(side_w, ch, WALL_THICKNESS), Vector3(-(DOOR_WIDTH * 0.5 + side_w * 0.5), ch * 0.5, 0.0), mat)
		_add_static_box(holder, Vector3(side_w, ch, WALL_THICKNESS), Vector3(DOOR_WIDTH * 0.5 + side_w * 0.5, ch * 0.5, 0.0), mat)
		var top_h := ch - DOOR_HEIGHT
		_add_static_box(holder, Vector3(DOOR_WIDTH, top_h, WALL_THICKNESS), Vector3(0.0, DOOR_HEIGHT + top_h * 0.5, 0.0), mat)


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

	var door_mat := ProceduralTextures.get_colored_material(Color(0.56, 0.16, 0.16), 0.55, 0.25)
	_add_mesh_box(vis, Vector3(DOOR_WIDTH - 0.12, DOOR_HEIGHT - 0.06, 0.18), Vector3(0.0, DOOR_HEIGHT * 0.5, 0.0), door_mat)

	var bar_mat := ProceduralTextures.get_colored_material(Color(0.84, 0.86, 0.88), 0.35, 0.8)
	_add_mesh_box(vis, Vector3(1.8, 0.12, 0.26), Vector3(0.0, 1.1, 0.0), bar_mat)

	for side in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "EMPLOYEE ONLY\n[LOCKED - TIER 2 CROWBAR]"
		lbl.font_size = 28
		lbl.pixel_size = 0.005
		lbl.modulate = Color(1.0, 0.90, 0.24)
		lbl.position = Vector3(0.0, 2.05, side * 0.13)
		if side < 0.0:
			lbl.rotation.y = PI
		vis.add_child(lbl)

	parent.add_child(door)


static func _build_ceiling_fixture(parent: Node3D, biome: Dictionary, is_exit: bool, ch: float, day_night: Node) -> void:
	var fixture := Node3D.new()
	fixture.position = Vector3(0.0, ch - 0.12, 0.0)
	parent.add_child(fixture)

	var tube_mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.8, 0.10, 0.45)
	tube_mesh.mesh = bm

	var tube_mat := StandardMaterial3D.new()
	tube_mat.albedo_color = Color(0.95, 0.96, 0.98)
	tube_mat.emission_enabled = true
	tube_mat.emission = Color(1.0, 0.22, 0.18) if is_exit else biome["light_color"]
	tube_mat.emission_energy_multiplier = 2.6 if not is_exit else 1.4
	tube_mesh.material_override = tube_mat
	fixture.add_child(tube_mesh)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, -0.35, 0.0)
	light.light_color = Color(1.0, 0.42, 0.36) if is_exit else biome["light_color"]
	light.light_energy = float(biome.get("light_energy", 1.3)) * (0.65 if is_exit else 1.0)
	light.omni_range = 15.5
	light.omni_attenuation = 1.45
	light.shadow_enabled = false # Fast smooth rendering across huge multi-chunk maps!
	fixture.add_child(light)

	if day_night and day_night.has_method("register_ceiling_light"):
		day_night.call("register_ceiling_light", light, tube_mat, light.light_energy, is_exit)


static func _build_aisle_sign(parent: Node3D, biome: Dictionary, aisle_label: String, ch: float) -> void:
	var sign_root := Node3D.new()
	sign_root.position = Vector3(0.0, ch - 0.85, 0.0)
	parent.add_child(sign_root)

	var board_mat := ProceduralTextures.get_colored_material(biome["sign_color"], 0.65)
	_add_mesh_box(sign_root, Vector3(3.4, 0.58, 0.08), Vector3.ZERO, board_mat)

	for side in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "%s  |  %s" % [aisle_label, str(biome["sign_code"])]
		lbl.font_size = 24
		lbl.pixel_size = 0.0045
		lbl.modulate = Color(1.0, 0.90, 0.18)
		lbl.position = Vector3(0.0, 0.0, side * 0.06)
		if side < 0.0:
			lbl.rotation.y = PI
		sign_root.add_child(lbl)


static func _build_floor_arrow(parent: Node3D, dir: int) -> void:
	var quad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.8, 1.8)
	quad.mesh = pm
	quad.material_override = ProceduralTextures.get_arrow_material()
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
	_populate_prop_mesh(vis, shape_kind, sz, base_col, emissive)
	return node


static func _populate_prop_mesh(vis: Node3D, kind: String, sz: Vector3, col: Color, emissive: bool) -> void:
	var main_mat := ProceduralTextures.get_colored_material(col, 0.72, 0.08 if kind in ["cart", "warehouse_rack", "locker"] else 0.0, 0.6 if emissive else 0.0)
	var dark_mat := ProceduralTextures.get_colored_material(col.darkened(0.32), 0.78)
	var light_mat := ProceduralTextures.get_colored_material(col.lightened(0.22), 0.65)
	var steel_mat := ProceduralTextures.get_colored_material(Color(0.72, 0.75, 0.78), 0.35, 0.75)

	match kind:
		"sofa":
			# Base cushion, backrest, and two armrests
			_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.45, sz.z * 0.85), Vector3(0.0, sz.y * 0.25, 0.06), main_mat)
			_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.55, sz.z * 0.25), Vector3(0.0, sz.y * 0.68, -sz.z * 0.34), dark_mat)
			_add_mesh_box(vis, Vector3(0.22, sz.y * 0.58, sz.z * 0.85), Vector3(-sz.x * 0.44, sz.y * 0.44, 0.05), dark_mat)
			_add_mesh_box(vis, Vector3(0.22, sz.y * 0.58, sz.z * 0.85), Vector3(sz.x * 0.44, sz.y * 0.44, 0.05), dark_mat)
		"bed":
			_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.32, sz.z), Vector3(0.0, sz.y * 0.22, 0.0), dark_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.92, sz.y * 0.36, sz.z * 0.92), Vector3(0.0, sz.y * 0.54, 0.02), light_mat)
			_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.92, 0.14), Vector3(0.0, sz.y * 0.48, -sz.z * 0.45), dark_mat)
			# Pillows
			var pillow_mat := ProceduralTextures.get_colored_material(Color(0.94, 0.94, 0.96), 0.9)
			_add_mesh_box(vis, Vector3(sz.x * 0.38, 0.18, 0.38), Vector3(-sz.x * 0.22, sz.y * 0.78, -sz.z * 0.28), pillow_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.38, 0.18, 0.38), Vector3(sz.x * 0.22, sz.y * 0.78, -sz.z * 0.28), pillow_mat)
		"table":
			_add_mesh_box(vis, Vector3(sz.x, 0.10, sz.z), Vector3(0.0, sz.y - 0.05, 0.0), main_mat)
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					_add_mesh_box(vis, Vector3(0.10, sz.y - 0.10, 0.10), Vector3(lx * (sz.x * 0.42), (sz.y - 0.10) * 0.5, lz * (sz.z * 0.40)), dark_mat)
		"shelf":
			_add_mesh_box(vis, Vector3(0.08, sz.y, sz.z), Vector3(-sz.x * 0.46, sz.y * 0.5, 0.0), dark_mat)
			_add_mesh_box(vis, Vector3(0.08, sz.y, sz.z), Vector3(sz.x * 0.46, sz.y * 0.5, 0.0), dark_mat)
			_add_mesh_box(vis, Vector3(sz.x, sz.y, 0.05), Vector3(0.0, sz.y * 0.5, -sz.z * 0.45), dark_mat)
			for s in range(4):
				var sy := 0.12 + float(s) * ((sz.y - 0.24) / 3.0)
				_add_mesh_box(vis, Vector3(sz.x - 0.08, 0.06, sz.z * 0.92), Vector3(0.0, sy, 0.0), main_mat)
		"warehouse_rack":
			# Towering industrial orange rack uprights + 3 pallet box levels
			for lx in [-1.0, 1.0]:
				for lz in [-1.0, 1.0]:
					_add_mesh_box(vis, Vector3(0.12, sz.y, 0.12), Vector3(lx * (sz.x * 0.45), sz.y * 0.5, lz * (sz.z * 0.42)), main_mat)
			var box_mat := ProceduralTextures.get_colored_material(Color(0.68, 0.54, 0.36), 0.88)
			for lvl in [0.45, 1.45, 2.40]:
				_add_mesh_box(vis, Vector3(sz.x, 0.08, sz.z), Vector3(0.0, lvl, 0.0), steel_mat)
				_add_mesh_box(vis, Vector3(sz.x * 0.38, 0.65, sz.z * 0.80), Vector3(-sz.x * 0.22, lvl + 0.38, 0.0), box_mat)
				_add_mesh_box(vis, Vector3(sz.x * 0.36, 0.58, sz.z * 0.78), Vector3(sz.x * 0.22, lvl + 0.34, 0.0), box_mat)
		"cart":
			_add_mesh_box(vis, Vector3(sz.x, 0.10, sz.z), Vector3(0.0, 0.24, 0.0), steel_mat)
			_add_mesh_box(vis, Vector3(0.08, sz.y * 0.82, sz.z), Vector3(-sz.x * 0.45, sz.y * 0.55, 0.0), steel_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.65, 0.32, sz.z * 0.75), Vector3(0.12, 0.46, 0.0), ProceduralTextures.get_colored_material(Color(0.68, 0.54, 0.35), 0.85))
		"mirror":
			_add_mesh_box(vis, Vector3(sz.x, sz.y, 0.10), Vector3(0.0, sz.y * 0.5, 0.0), dark_mat)
			var glass_mat := ProceduralTextures.get_colored_material(Color(0.76, 0.92, 0.98), 0.08, 0.88)
			_add_mesh_box(vis, Vector3(sz.x * 0.84, sz.y * 0.86, 0.13), Vector3(0.0, sz.y * 0.5, 0.0), glass_mat)
		"plant":
			var pot_mat := ProceduralTextures.get_colored_material(Color(0.68, 0.38, 0.24), 0.8)
			_add_mesh_box(vis, Vector3(sz.x * 0.8, sz.y * 0.45, sz.z * 0.8), Vector3(0.0, sz.y * 0.22, 0.0), pot_mat)
			var leaf_mat := ProceduralTextures.get_colored_material(Color(0.22, 0.64, 0.26), 0.78)
			_add_mesh_box(vis, Vector3(sz.x * 0.92, sz.y * 0.52, sz.z * 0.90), Vector3(0.0, sz.y * 0.72, 0.0), leaf_mat)
		"rack":
			_add_mesh_box(vis, Vector3(0.08, sz.y, 0.08), Vector3(-sz.x * 0.45, sz.y * 0.5, 0.0), steel_mat)
			_add_mesh_box(vis, Vector3(0.08, sz.y, 0.08), Vector3(sz.x * 0.45, sz.y * 0.5, 0.0), steel_mat)
			_add_mesh_box(vis, Vector3(sz.x, 0.08, 0.08), Vector3(0.0, sz.y - 0.06, 0.0), steel_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.78, sz.y * 0.78, 0.18), Vector3(0.0, sz.y * 0.50, 0.0), main_mat)
		"counter":
			_add_mesh_box(vis, Vector3(sz.x, sz.y * 0.88, sz.z), Vector3(0.0, sz.y * 0.44, 0.0), main_mat)
			_add_mesh_box(vis, Vector3(sz.x + 0.08, 0.10, sz.z + 0.08), Vector3(0.0, sz.y - 0.05, 0.0), light_mat)
		"kiosk":
			_add_mesh_box(vis, Vector3(sz.x, sz.y, sz.z), Vector3(0.0, sz.y * 0.5, 0.0), dark_mat)
			_add_mesh_box(vis, Vector3(sz.x * 0.84, sz.y * 0.72, sz.z + 0.06), Vector3(0.0, sz.y * 0.54, 0.0), main_mat)
		"locker":
			_add_mesh_box(vis, Vector3(sz.x, sz.y, sz.z), Vector3(0.0, sz.y * 0.5, 0.0), main_mat)
			_add_mesh_box(vis, Vector3(0.08, 0.25, 0.08), Vector3(sz.x * 0.30, sz.y * 0.52, sz.z * 0.52), steel_mat)
		_:
			# Crate / stack
			_add_mesh_box(vis, sz, Vector3(0.0, sz.y * 0.5, 0.0), main_mat)
			_add_mesh_box(vis, Vector3(sz.x + 0.04, 0.08, sz.z + 0.04), Vector3(0.0, sz.y * 0.5, 0.0), dark_mat)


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
