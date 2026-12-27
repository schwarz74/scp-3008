class_name IntroSequence
extends Node3D
## Scripted SCP-3008 Intro Sequence:
## Player begins outside in an ordinary IKEA parking lot facing the blue-and-yellow
## big-box storefront. Automatic sliding glass doors open as they walk inside into a
## winding reception showroom. Once the player rounds the bend and the outside world
## leaves their sight, the entrance anomalously vanishes and is replaced by endless
## SCP-3008-1 furniture aisles!

signal anomaly_triggered()

var active: bool = false
var _world_ref: Node = null
var _player_ref: Node3D = null
var _left_door: Node3D = null
var _right_door: Node3D = null
var _doors_open_ratio: float = 0.0
var _stepped_inside: bool = false
var _outside_light: DirectionalLight3D = null


func setup_intro(world: Node, player: Node3D) -> void:
	_world_ref = world
	_player_ref = player
	active = true
	_build_parking_lot_and_facade()

	# Place player out in the parking lot facing South (+Z) toward the glowing storefront
	_player_ref.global_position = Vector3(0.0, 1.05, -28.0)
	_player_ref.rotation.y = PI

	GameEvents.intro_started.emit()
	GameEvents.subtitle_requested.emit(
		"",
		"Just a quick trip for a bookshelf... Walk across the parking lot into the store entrance.",
		7.0
	)
	AudioManager.play_voice("intro_parking", 1.5, false, 0.35)


func _process(delta: float) -> void:
	if not active or _player_ref == null:
		return

	var ppos := _player_ref.global_position

	# Smooth automatic sliding glass doors in recessed track near Z = -13.42
	var near_doors := absf(ppos.z - (-13.5)) < 4.8 and absf(ppos.x) < 4.5
	var target_open := 1.0 if near_doors else 0.0
	_doors_open_ratio = move_toward(_doors_open_ratio, target_open, delta * 2.4)
	if _left_door and _right_door:
		# Doors slide cleanly behind the fixed glass sidelights inside the aluminum vestibule frame
		# (closed center +/-0.785 -> open center +/-2.235, staying strictly inside +/-3.06 jambs)
		_left_door.position.x = -0.785 - _doors_open_ratio * 1.45
		_right_door.position.x = 0.785 + _doors_open_ratio * 1.45

	if not _stepped_inside and ppos.z > -12.0:
		_stepped_inside = true
		GameEvents.subtitle_requested.emit(
			"PA System",
			"Welcome to IKEA! Please follow the yellow showroom arrows.",
			5.5
		)
		AudioManager.play_sfx("pa_chime", -4.0)
		AudioManager.play_voice("pa_welcome", 2.0, true, 0.85)

	# Anomaly trigger: once the player steps past the angled entry baffle into the store (z > -1.2)
	# and is no longer looking straight back out the entrance doors!
	if _stepped_inside and ppos.z > -1.0:
		var look_dir := -_player_ref.global_transform.basis.z
		var looking_at_entrance := look_dir.z < -0.55 and absf(ppos.x) < 2.2
		if not looking_at_entrance or ppos.z > 2.0:
			_trigger_scp3008_anomaly()


func _trigger_scp3008_anomaly() -> void:
	active = false
	AudioManager.play_sfx("lights_on_hum", -2.0, 0.72)
	GameEvents.subtitle_requested.emit(
		"You",
		"Wait... I just walked through the front doors. Where did the exit and parking lot go?!",
		7.5
	)
	AudioManager.play_voice("intro_trapped", 1.5, false, 0.25)
	GameEvents.notification_requested.emit("The entrance behind you has vanished. You are trapped inside SCP-3008.", "warning")
	anomaly_triggered.emit()
	GameEvents.intro_completed.emit()
	queue_free()


func _build_parking_lot_and_facade() -> void:
	# Dusk outdoor sunlight for the parking lot
	_outside_light = DirectionalLight3D.new()
	_outside_light.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	_outside_light.light_color = Color(0.86, 0.90, 1.0)
	_outside_light.light_energy = 1.25
	add_child(_outside_light)

	# Extended outer ground plane outside the parking lot fence so jumping never reveals empty void
	var outer_ground_mat := ProceduralTextures.get_floor_material("asphalt", Color(0.16, 0.18, 0.19))
	_mesh_only(Vector3(180.0, 0.2, 90.0), Vector3(0.0, -0.25, -58.8), outer_ground_mat)

	# Asphalt parking lot cleanly ending at Z = -13.8 (zero overlap with vestibule threshold or lobby floor)
	var asphalt_mat := ProceduralTextures.get_floor_material("asphalt", Color(0.24, 0.25, 0.27))
	_box(Vector3(38.0, 0.2, 26.2), Vector3(0.0, -0.1, -26.9), asphalt_mat)

	# Tall enclosed perimeter retaining walls + privacy fence around the entire parking lot
	# (3.6m concrete wall + 1.8m dark slat fencing = 5.4m total height, completely enclosed even when jumping!)
	var wall_concrete := ProceduralTextures.get_colored_material(Color(0.42, 0.43, 0.46), 0.90)
	var wall_cap := ProceduralTextures.get_colored_material(Color(0.54, 0.55, 0.58), 0.82)
	var fence_mat := ProceduralTextures.get_colored_material(Color(0.18, 0.20, 0.24), 0.72, 0.25)
	var hedge_mat := ProceduralTextures.get_colored_material(Color(0.14, 0.26, 0.16), 0.94)

	# North (rear) boundary wall at Z = -39.5 (X: -18.5..+18.5, flush inside East/West walls)
	_box(Vector3(37.0, 3.6, 0.5), Vector3(0.0, 1.8, -39.5), wall_concrete)
	_mesh_only(Vector3(37.0, 0.18, 0.64), Vector3(0.0, 3.69, -39.5), wall_cap)
	_mesh_only(Vector3(37.0, 1.8, 0.16), Vector3(0.0, 4.65, -39.5), fence_mat)
	# Distant outer hedge/berm behind rear wall
	_mesh_only(Vector3(70.0, 4.8, 3.0), Vector3(0.0, 2.4, -42.5), hedge_mat)

	# West boundary wall at X = -18.75 (Z: -39.75..-13.8, meeting storefront facade cleanly with zero gap)
	_box(Vector3(0.5, 3.6, 25.95), Vector3(-18.75, 1.8, -26.775), wall_concrete)
	_mesh_only(Vector3(0.64, 0.18, 25.95), Vector3(-18.75, 3.69, -26.775), wall_cap)
	_mesh_only(Vector3(0.16, 1.8, 25.95), Vector3(-18.75, 4.65, -26.775), fence_mat)
	_mesh_only(Vector3(3.0, 4.8, 32.0), Vector3(-21.5, 2.4, -27.5), hedge_mat)

	# East boundary wall at X = +18.75 (Z: -39.75..-13.8, meeting storefront facade cleanly with zero gap)
	_box(Vector3(0.5, 3.6, 25.95), Vector3(18.75, 1.8, -26.775), wall_concrete)
	_mesh_only(Vector3(0.64, 0.18, 25.95), Vector3(18.75, 3.69, -26.775), wall_cap)
	_mesh_only(Vector3(0.16, 1.8, 25.95), Vector3(18.75, 4.65, -26.775), fence_mat)
	_mesh_only(Vector3(3.0, 4.8, 32.0), Vector3(21.5, 2.4, -27.5), hedge_mat)

	# White parking space stripes (raised slightly above Y=0 to avoid z-fighting)
	var line_mat := ProceduralTextures.get_colored_material(Color(0.92, 0.92, 0.90), 0.7)
	for x in [-12.0, -8.5, -5.0, 5.0, 8.5, 12.0]:
		_mesh_only(Vector3(0.18, 0.02, 5.2), Vector3(x, 0.015, -25.0), line_mat)
		_mesh_only(Vector3(0.18, 0.02, 5.2), Vector3(x, 0.015, -33.0), line_mat)

	# Parked boxy commuter cars in the parking lot
	var car_specs := [
		{"pos": Vector3(-10.2, 0.0, -25.0), "col": Color(0.68, 0.18, 0.18)},
		{"pos": Vector3(-6.8, 0.0, -33.0), "col": Color(0.22, 0.36, 0.56)},
		{"pos": Vector3(6.8, 0.0, -25.0), "col": Color(0.76, 0.78, 0.80)},
		{"pos": Vector3(10.2, 0.0, -33.0), "col": Color(0.24, 0.44, 0.32)},
	]
	for spec in car_specs:
		_build_parked_car(spec["pos"], spec["col"])

	# Parking lot streetlamps
	var pole_mat := ProceduralTextures.get_colored_material(Color(0.32, 0.34, 0.38), 0.4, 0.7)
	var bulb_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.92, 0.72), 0.2, 0.0, 2.8)
	for lx in [-13.5, 13.5]:
		_mesh_only(Vector3(0.24, 6.2, 0.24), Vector3(lx, 3.1, -22.0), pole_mat)
		_mesh_only(Vector3(0.9, 0.25, 0.45), Vector3(lx, 6.2, -22.0), bulb_mat)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(lx, 5.8, -22.0)
		lamp.light_color = Color(1.0, 0.90, 0.72)
		lamp.light_energy = 2.0
		lamp.omni_range = 18.0
		add_child(lamp)

	# Giant iconic Swedish blue-and-yellow big-box storefront facade at Z = -13.5
	# Flush, non-overlapping wall segments around the 6.4m x 3.4m recessed entrance opening!
	var ikea_blue := ProceduralTextures.get_colored_material(Color(0.05, 0.27, 0.65), 0.65)
	var ikea_yellow := ProceduralTextures.get_colored_material(Color(0.98, 0.84, 0.10), 0.5, 0.0, 0.8)
	var frame_metal := ProceduralTextures.get_colored_material(Color(0.18, 0.20, 0.24), 0.35, 0.75)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.62, 0.82, 0.92, 0.38)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08

	# Left facade wall (X: -48.0..-3.2), Right facade wall (X: +3.2..+48.0), Upper header (X: -3.2..+3.2, Y: 3.4..10.5)
	_box(Vector3(44.8, 10.5, 0.6), Vector3(-25.6, 5.25, -13.5), ikea_blue)
	_box(Vector3(44.8, 10.5, 0.6), Vector3(25.6, 5.25, -13.5), ikea_blue)
	_box(Vector3(6.4, 7.1, 0.6), Vector3(0.0, 6.95, -13.5), ikea_blue)

	# Side return walls & upper roof slab so the big-box store is completely enclosed from every angle
	_mesh_only(Vector3(0.6, 10.5, 22.0), Vector3(-47.7, 5.25, -2.5), ikea_blue)
	_mesh_only(Vector3(0.6, 10.5, 22.0), Vector3(47.7, 5.25, -2.5), ikea_blue)
	_mesh_only(Vector3(96.0, 0.3, 8.2), Vector3(0.0, 10.65, -9.7), wall_concrete)
	# Temporary interior seal behind facade flanking the lobby (Z = -6.0) so adjacent chunks never leak north
	var lobby_wall := ProceduralTextures.get_wall_material(Color(0.92, 0.92, 0.90))
	_mesh_only(Vector3(42.0, WorldGenerator.CEILING_HEIGHT, 0.34), Vector3(-27.0, WorldGenerator.CEILING_HEIGHT * 0.5, -6.0), lobby_wall)
	_mesh_only(Vector3(42.0, WorldGenerator.CEILING_HEIGHT, 0.34), Vector3(27.0, WorldGenerator.CEILING_HEIGHT * 0.5, -6.0), lobby_wall)

	# Yellow architectural fascia stripe mounted cleanly proud of facade wall (Z = -13.88, zero overlap!)
	_mesh_only(Vector3(96.0, 0.52, 0.14), Vector3(0.0, 3.88, -13.88), ikea_yellow)

	# Projecting Entrance Canopy Awning with two steel columns
	_mesh_only(Vector3(8.2, 0.24, 2.0), Vector3(0.0, 3.52, -14.82), frame_metal)
	_mesh_only(Vector3(8.24, 0.08, 0.08), Vector3(0.0, 3.52, -15.84), ikea_yellow)
	_box(Vector3(0.22, 3.4, 0.22), Vector3(-3.8, 1.7, -15.6), frame_metal)
	_box(Vector3(0.22, 3.4, 0.22), Vector3(3.8, 1.7, -15.6), frame_metal)

	# Giant iconic IKEA storefront sign (blue billboard + glowing yellow oval + bold blue lettering)
	var sign_blue := ProceduralTextures.get_colored_material(Color(0.03, 0.24, 0.62), 0.55)
	_mesh_only(Vector3(11.6, 4.2, 0.10), Vector3(0.0, 7.1, -13.86), sign_blue)

	var oval_mi := MeshInstance3D.new()
	var oval_mesh := CylinderMesh.new()
	oval_mesh.top_radius = 1.0
	oval_mesh.bottom_radius = 1.0
	oval_mesh.height = 0.08
	oval_mesh.radial_segments = 48
	oval_mi.mesh = oval_mesh
	oval_mi.material_override = ProceduralTextures.get_colored_material(Color(0.99, 0.85, 0.08), 0.35, 0.0, 1.05)
	oval_mi.position = Vector3(0.0, 7.1, -13.94)
	oval_mi.rotation.x = PI * 0.5
	oval_mi.scale = Vector3(5.3, 1.0, 1.82)
	add_child(oval_mi)

	var store_title := Label3D.new()
	store_title.text = "IKEA"
	store_title.font_size = 188
	store_title.outline_size = 12
	store_title.outline_modulate = Color(0.02, 0.18, 0.50)
	store_title.pixel_size = 0.0155
	store_title.modulate = Color(0.03, 0.24, 0.62)
	store_title.position = Vector3(0.0, 7.1, -14.01)
	store_title.rotation.y = PI
	add_child(store_title)

	var entrance_sign := Label3D.new()
	entrance_sign.text = "ENTRANCE  ▼"
	entrance_sign.font_size = 38
	entrance_sign.pixel_size = 0.008
	entrance_sign.modulate = Color(1.0, 1.0, 1.0)
	entrance_sign.position = Vector3(0.0, 3.52, -15.90)
	entrance_sign.rotation.y = PI
	add_child(entrance_sign)

	# Clean Recessed Aluminum Vestibule Doorframe (zero overlap with facade walls!)
	# Outer left/right jambs (X: +/-3.13) and overhead sliding-track transom header (Y: 3.16..3.40)
	_box(Vector3(0.14, 3.4, 0.68), Vector3(-3.13, 1.7, -13.5), frame_metal)
	_box(Vector3(0.14, 3.4, 0.68), Vector3(3.13, 1.7, -13.5), frame_metal)
	_box(Vector3(6.12, 0.24, 0.72), Vector3(0.0, 3.28, -13.5), frame_metal)

	# Fixed Outer Glass Sidelight Panels at Z = -13.66 (doors slide cleanly behind these at Z = -13.42!)
	for side_sign in [-1.0, 1.0]:
		var sx: float = side_sign * 2.33
		_box(Vector3(1.46, 3.08, 0.06), Vector3(sx, 1.62, -13.66), glass_mat)
		_mesh_only(Vector3(1.46, 0.08, 0.10), Vector3(sx, 0.04, -13.66), frame_metal)
		_mesh_only(Vector3(0.08, 3.16, 0.10), Vector3(side_sign * 1.56, 1.58, -13.66), frame_metal)

	# Automatic Sliding Glass Doors with aluminum stiles & safety strip on dedicated Z = -13.42 track
	_left_door = Node3D.new()
	_left_door.position = Vector3(-0.785, 0.0, -13.42)
	add_child(_left_door)
	_build_sliding_door_leaf(_left_door, glass_mat, frame_metal, ikea_yellow)

	_right_door = Node3D.new()
	_right_door.position = Vector3(0.785, 0.0, -13.42)
	add_child(_right_door)
	_build_sliding_door_leaf(_right_door, glass_mat, frame_metal, ikea_yellow)

	# Vestibule threshold slab (Z: -13.8..-13.2) + dark welcome floor mat (raised slightly above Y=0)
	var threshold_mat := ProceduralTextures.get_colored_material(Color(0.28, 0.30, 0.34), 0.75)
	_box(Vector3(6.4, 0.2, 0.6), Vector3(0.0, -0.1, -13.5), threshold_mat)
	var mat_rubber := ProceduralTextures.get_colored_material(Color(0.14, 0.15, 0.17), 0.95)
	_mesh_only(Vector3(3.4, 0.015, 2.2), Vector3(0.0, 0.008, -13.5), mat_rubber)

	# Indoor Reception Entry Corridor cleanly spanning Z = -13.2 -> Z = -6.0 and X = -6.0 -> +6.0
	# Matches spawn_cell width (12.0m) with ZERO overlapping floors/ceilings and ZERO corner gaps!
	var lobby_floor := ProceduralTextures.get_floor_material("tile_light", Color(0.84, 0.84, 0.82))
	_box(Vector3(12.0, 0.2, 7.2), Vector3(0.0, -0.1, -9.6), lobby_floor)
	_box(Vector3(12.0, 0.2, 7.2), Vector3(0.0, WorldGenerator.CEILING_HEIGHT + 0.1, -9.6), lobby_wall)
	_box(Vector3(0.34, WorldGenerator.CEILING_HEIGHT, 7.2), Vector3(-5.83, WorldGenerator.CEILING_HEIGHT * 0.5, -9.6), lobby_wall)
	_box(Vector3(0.34, WorldGenerator.CEILING_HEIGHT, 7.2), Vector3(5.83, WorldGenerator.CEILING_HEIGHT * 0.5, -9.6), lobby_wall)

	# Angled showroom display baffle right at the transition so player curves around and loses line of sight!
	_box(Vector3(5.6, 3.4, 0.35), Vector3(-2.6, 1.7, -6.4), ikea_blue)

	# Bright welcoming lobby light
	var lobby_light := OmniLight3D.new()
	lobby_light.position = Vector3(0.0, 4.4, -9.5)
	lobby_light.light_color = Color(1.0, 0.97, 0.90)
	lobby_light.light_energy = 2.0
	lobby_light.omni_range = 14.0
	add_child(lobby_light)

	# Yellow directional arrow leading into the infinite showroom
	var arrow := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	arrow.mesh = pm
	arrow.material_override = ProceduralTextures.get_arrow_material()
	arrow.position = Vector3(2.2, 0.02, -8.5)
	arrow.rotation.y = PI
	add_child(arrow)


func _build_sliding_door_leaf(parent: Node3D, glass_mat: Material, frame_mat: Material, stripe_mat: Material) -> void:
	# Framed glass sliding door panel (width 1.56, height 3.08, zero overlap with stiles)
	_mesh_only_child(parent, Vector3(1.44, 2.92, 0.04), Vector3(0.0, 1.58, 0.0), glass_mat)
	# Aluminum perimeter frame stiles
	_mesh_only_child(parent, Vector3(1.56, 0.12, 0.07), Vector3(0.0, 0.06, 0.0), frame_mat)
	_mesh_only_child(parent, Vector3(1.56, 0.08, 0.07), Vector3(0.0, 3.08, 0.0), frame_mat)
	_mesh_only_child(parent, Vector3(0.06, 2.92, 0.07), Vector3(-0.75, 1.58, 0.0), frame_mat)
	_mesh_only_child(parent, Vector3(0.06, 2.92, 0.07), Vector3(0.75, 1.58, 0.0), frame_mat)
	# Horizontal eye-level safety glass decal band
	_mesh_only_child(parent, Vector3(1.44, 0.07, 0.05), Vector3(0.0, 1.38, 0.0), stripe_mat)


func _build_parked_car(pos: Vector3, col: Color) -> void:
	var body_mat := ProceduralTextures.get_colored_material(col, 0.35, 0.45)
	var cabin_mat := ProceduralTextures.get_colored_material(Color(0.18, 0.22, 0.28), 0.15, 0.6)
	var tire_mat := ProceduralTextures.get_colored_material(Color(0.10, 0.10, 0.11), 0.9)
	_box(Vector3(2.0, 0.72, 4.3), pos + Vector3(0.0, 0.55, 0.0), body_mat)
	_mesh_only(Vector3(1.75, 0.62, 2.2), pos + Vector3(0.0, 1.20, -0.15), cabin_mat)
	for lx in [-0.95, 0.95]:
		for lz in [-1.35, 1.35]:
			_mesh_only(Vector3(0.28, 0.48, 0.48), pos + Vector3(lx, 0.24, lz), tire_mat)


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	col.shape = sh
	body.add_child(col)
	_mesh_only_child(body, size, Vector3.ZERO, mat)
	add_child(body)


func _mesh_only(size: Vector3, pos: Vector3, mat: Material) -> void:
	_mesh_only_child(self, size, pos, mat)


static func _mesh_only_child(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
