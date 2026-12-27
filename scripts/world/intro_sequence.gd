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
	# Dusk outdoor sunlight for the parking lot with crisp real-time directional shadows!
	_outside_light = DirectionalLight3D.new()
	_outside_light.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	_outside_light.light_color = Color(0.86, 0.90, 1.0)
	_outside_light.light_energy = 1.35
	_outside_light.shadow_enabled = true
	_outside_light.shadow_blur = 1.6
	_outside_light.directional_shadow_max_distance = 75.0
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

	# Parked commuter cars across the parking lot + concrete wheel stops
	var car_specs := [
		{"pos": Vector3(-13.8, 0.0, -25.0), "col": Color(0.28, 0.30, 0.34)},
		{"pos": Vector3(-10.2, 0.0, -25.0), "col": Color(0.68, 0.18, 0.18)},
		{"pos": Vector3(-6.8, 0.0, -33.0), "col": Color(0.22, 0.36, 0.56)},
		{"pos": Vector3(-13.8, 0.0, -33.0), "col": Color(0.82, 0.66, 0.22)},
		{"pos": Vector3(6.8, 0.0, -25.0), "col": Color(0.76, 0.78, 0.80)},
		{"pos": Vector3(13.8, 0.0, -25.0), "col": Color(0.18, 0.26, 0.42)},
		{"pos": Vector3(10.2, 0.0, -33.0), "col": Color(0.24, 0.44, 0.32)},
		{"pos": Vector3(13.8, 0.0, -33.0), "col": Color(0.56, 0.20, 0.28)},
	]
	for spec in car_specs:
		_build_parked_car(spec["pos"], spec["col"])

	# Concrete parking wheel-stops & decorative entrance planters + cart corral
	var stop_mat := ProceduralTextures.get_floor_material("concrete_industrial", Color(0.66, 0.67, 0.69))
	for sx in [-13.8, -10.2, -6.8, 6.8, 10.2, 13.8]:
		_mesh_only(Vector3(1.8, 0.14, 0.22), Vector3(sx, 0.07, -22.6), stop_mat)
		_mesh_only(Vector3(1.8, 0.14, 0.22), Vector3(sx, 0.07, -30.6), stop_mat)

	# Outdoor shopping cart return shelter on the right side of the lot
	var corral_metal := ProceduralTextures.get_metal_material(Color(0.14, 0.36, 0.72), 0.35, 0.7)
	_mesh_only(Vector3(2.8, 0.10, 4.4), Vector3(10.2, 2.15, -25.0), corral_metal)
	for cx in [8.9, 11.5]:
		for cz in [-27.0, -23.0]:
			_cyl_only(0.05, 0.05, 2.15, Vector3(cx, 1.075, cz), corral_metal, Vector3.ZERO, 10)
		_mesh_only(Vector3(0.08, 0.95, 4.1), Vector3(cx, 0.55, -25.0), corral_metal)
	# Nested silver carts inside the corral
	var cart_silver := ProceduralTextures.get_metal_material(Color(0.76, 0.80, 0.84), 0.28, 0.85)
	for ci in range(3):
		_mesh_only(Vector3(0.85, 0.55, 1.05), Vector3(10.2, 0.55, -26.2 + float(ci) * 0.68), cart_silver)

	# Decorative stone entrance shrub planters flanking the storefront doors
	var bush_mat := ProceduralTextures.get_foliage_material(Color(0.18, 0.44, 0.22))
	for px in [-6.0, 6.0]:
		_box(Vector3(1.4, 0.65, 1.4), Vector3(px, 0.325, -14.8), stop_mat)
		var b_sph := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.68
		sm.height = 1.1
		b_sph.mesh = sm
		b_sph.material_override = bush_mat
		b_sph.position = Vector3(px, 0.98, -14.8)
		add_child(b_sph)

	# Parking lot streetlamps (concrete pedestal, tapered cylindrical pole, curved mast arm & cobra head)
	var pole_mat := ProceduralTextures.get_metal_material(Color(0.30, 0.33, 0.38), 0.36, 0.78)
	var ped_mat := ProceduralTextures.get_floor_material("concrete_industrial", Color(0.55, 0.56, 0.58))
	var bulb_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.92, 0.72), 0.2, 0.0, 3.0)
	for lx in [-13.5, 13.5]:
		_cyl_only(0.32, 0.36, 0.75, Vector3(lx, 0.375, -22.0), ped_mat, Vector3.ZERO, 12)
		_cyl_only(0.08, 0.14, 5.7, Vector3(lx, 3.55, -22.0), pole_mat, Vector3.ZERO, 14)
		var arm_dir: float = -1.0 if lx > 0.0 else 1.0
		_cyl_only(0.06, 0.07, 1.25, Vector3(lx + arm_dir * 0.52, 6.28, -22.0), pole_mat, Vector3(0.0, 0.0, PI * 0.5), 10)
		_mesh_only(Vector3(0.92, 0.18, 0.42), Vector3(lx + arm_dir * 1.15, 6.28, -22.0), pole_mat)
		_mesh_only(Vector3(0.76, 0.08, 0.32), Vector3(lx + arm_dir * 1.15, 6.17, -22.0), bulb_mat)
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(lx + arm_dir * 1.15, 5.95, -22.0)
		lamp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		lamp.light_color = Color(1.0, 0.90, 0.72)
		lamp.light_energy = 4.6
		lamp.spot_range = 20.0
		lamp.spot_angle = 72.0
		lamp.spot_angle_attenuation = 0.55
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.04
		lamp.shadow_blur = 1.8
		add_child(lamp)

	# Giant iconic Swedish blue-and-yellow big-box storefront facade at Z = -13.5
	# Ribbed corrugated metal blue cladding + flush non-overlapping vestibule opening!
	var ikea_blue := ProceduralTextures.get_corrugated_metal_material(Color(0.04, 0.27, 0.66))
	var ikea_yellow := ProceduralTextures.get_colored_material(Color(0.98, 0.84, 0.10), 0.45, 0.0, 0.8)
	var frame_metal := ProceduralTextures.get_metal_material(Color(0.18, 0.20, 0.24), 0.32, 0.78)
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

	# Bright welcoming lobby ceiling spotlight casting shadows onto the lobby tiles!
	var lobby_light := SpotLight3D.new()
	lobby_light.position = Vector3(0.0, 4.95, -9.5)
	lobby_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lobby_light.light_color = Color(1.0, 0.97, 0.90)
	lobby_light.light_energy = 4.0
	lobby_light.spot_range = 16.0
	lobby_light.spot_angle = 76.0
	lobby_light.spot_angle_attenuation = 0.55
	lobby_light.shadow_enabled = true
	lobby_light.shadow_bias = 0.04
	lobby_light.shadow_blur = 1.7
	add_child(lobby_light)

	# Yellow directional arrow leading into the infinite showroom
	var arrow := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	arrow.mesh = pm
	arrow.material_override = ProceduralTextures.get_arrow_material()
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow.position = Vector3(2.2, 0.02, -8.5)
	arrow.rotation.y = PI
	add_child(arrow)

	# Lobby Welcome Desk, Yellow IKEA Bag Stack, Store Map Board & Staged Entrance Displays!
	var desk_wood := ProceduralTextures.get_wood_material(Color(0.86, 0.78, 0.62))
	_box(Vector3(2.2, 1.05, 0.85), Vector3(-4.2, 0.525, -10.4), ikea_blue)
	_mesh_only(Vector3(2.3, 0.08, 0.95), Vector3(-4.2, 1.09, -10.4), desk_wood)
	# Stack of iconic yellow FRAKTA bags & store map kiosk on the right lobby wall
	_box(Vector3(0.95, 0.82, 0.95), Vector3(4.6, 0.41, -11.2), ikea_yellow)
	_mesh_only(Vector3(0.12, 2.1, 1.6), Vector3(5.6, 1.75, -9.6), ikea_blue)
	var map_lbl := Label3D.new()
	map_lbl.text = "STORE DIRECTORY\n1F SHOWROOMS  →\nBISTRO & WAREHOUSE"
	map_lbl.font_size = 24
	map_lbl.pixel_size = 0.0045
	map_lbl.modulate = Color(1.0, 0.88, 0.14)
	map_lbl.position = Vector3(5.52, 1.85, -9.6)
	map_lbl.rotation.y = -PI * 0.5
	add_child(map_lbl)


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
	var body_mat := ProceduralTextures.get_metal_material(col, 0.26, 0.52)
	var bumper_mat := ProceduralTextures.get_colored_material(Color(0.16, 0.17, 0.19), 0.65)
	var cabin_mat := ProceduralTextures.get_colored_material(Color(0.12, 0.16, 0.22), 0.10, 0.75)
	var tire_mat := ProceduralTextures.get_colored_material(Color(0.09, 0.09, 0.10), 0.92)
	var rim_mat := ProceduralTextures.get_metal_material(Color(0.78, 0.82, 0.86), 0.22, 0.88)
	var headlight_mat := ProceduralTextures.get_colored_material(Color(1.0, 0.96, 0.82), 0.1, 0.0, 1.4)
	var taillight_mat := ProceduralTextures.get_colored_material(Color(0.92, 0.12, 0.12), 0.15, 0.0, 0.9)

	# Sculpted chassis collider + lower body + tapered hood & roof greenhouse
	_box(Vector3(1.96, 0.64, 4.35), pos + Vector3(0.0, 0.56, 0.0), body_mat)
	_mesh_only(Vector3(2.02, 0.22, 4.50), pos + Vector3(0.0, 0.32, 0.0), bumper_mat)
	# Cabin roof + angled front/rear windshields
	_mesh_only(Vector3(1.70, 0.56, 1.85), pos + Vector3(0.0, 1.14, -0.18), body_mat)
	_mesh_only(Vector3(1.74, 0.44, 1.62), pos + Vector3(0.0, 1.14, -0.18), cabin_mat)
	var f_glass := MeshInstance3D.new()
	var fg_m := BoxMesh.new()
	fg_m.size = Vector3(1.62, 0.56, 0.10)
	f_glass.mesh = fg_m
	f_glass.material_override = cabin_mat
	f_glass.position = pos + Vector3(0.0, 1.12, 0.82)
	f_glass.rotation.x = -0.46
	add_child(f_glass)
	var r_glass := MeshInstance3D.new()
	var rg_m := BoxMesh.new()
	rg_m.size = Vector3(1.62, 0.56, 0.10)
	r_glass.mesh = rg_m
	r_glass.material_override = cabin_mat
	r_glass.position = pos + Vector3(0.0, 1.12, -1.16)
	r_glass.rotation.x = 0.46
	add_child(r_glass)
	# Side mirrors
	for sx in [-1.05, 1.05]:
		_mesh_only(Vector3(0.20, 0.12, 0.14), pos + Vector3(sx, 0.94, 0.58), body_mat)
	# Headlights, grille & taillights
	_mesh_only(Vector3(0.95, 0.22, 0.08), pos + Vector3(0.0, 0.56, 2.20), bumper_mat)
	for hx in [-0.70, 0.70]:
		_mesh_only(Vector3(0.36, 0.16, 0.08), pos + Vector3(hx, 0.62, 2.18), headlight_mat)
		_mesh_only(Vector3(0.38, 0.16, 0.08), pos + Vector3(hx, 0.64, -2.18), taillight_mat)
	# 4 real round cylindrical tires with metallic alloy hubcaps!
	for lx in [-0.94, 0.94]:
		for lz in [-1.36, 1.36]:
			_cyl_only(0.33, 0.33, 0.24, pos + Vector3(lx, 0.33, lz), tire_mat, Vector3(0.0, 0.0, PI * 0.5), 18)
			_cyl_only(0.18, 0.18, 0.26, pos + Vector3(lx, 0.33, lz), rim_mat, Vector3(0.0, 0.0, PI * 0.5), 14)


func _cyl_only(top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 16) -> void:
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
