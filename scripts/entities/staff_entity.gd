class_name StaffEntity
extends CharacterBody3D
## SCP-3008-2 ("Staff") Entity.
## Tall, disproportionate, faceless humanoid in yellow-and-blue IKEA employee uniform.
## - Daytime: Passive patrol unless provoked or player crowds them without Staff Disguise.
## - Nighttime / Holdout: Relentlessly hostile! Hunts via sight & acoustic noise,
##   bashes player fortifications, and chants "The store is now closed, please exit the building."
## - Drops Uniform Fabric & Name Tags when defeated.

enum State {
	PATROL,
	INVESTIGATE,
	CHASE,
	ATTACK_BARRICADE,
	STUNNED,
}

const GRAVITY := 15.0
const WALK_SPEED := 2.4
const CHASE_SPEED := 5.6
const SIGHT_RANGE_NIGHT := 24.0
const SIGHT_RANGE_DAY_PROVOKED := 16.0

const CHANT_LINES: Array[String] = [
	"The store is now closed, please exit the building.",
	"Excuse me. The store is now closed, please exit the building.",
	"Please exit the building immediately.",
	"Store hours have ended. Please exit the building.",
]

var state: int = State.PATROL
var max_hp: float = 95.0
var hp: float = 95.0
var world_ref: Node = null
var force_hostile: bool = false # True for Exit Holdout horde waves!
var provoked_daytime: bool = false

var _patrol_target: Vector3 = Vector3.ZERO
var _investigate_pos: Vector3 = Vector3.ZERO
var _target_barricade: BuildableStructure = null
var _attack_cooldown: float = 0.0
var _attack_anim_timer: float = 0.0
var _chant_cooldown: float = 3.0
var _stun_timer: float = 0.0
var _bleed_timer: float = 0.0
var _bleed_dps: float = 0.0
var _dazzle_timer: float = 0.0
var _stuck_timer: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _anim_phase: float = 0.0

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _head_mesh: Node3D


func setup_staff(p_world: Node, spawn_pos: Vector3, is_holdout_wave: bool = false) -> void:
	world_ref = p_world
	force_hostile = is_holdout_wave
	global_position = spawn_pos
	_patrol_target = spawn_pos
	_last_pos = spawn_pos
	add_to_group("staff")
	_build_uncanny_staff_model()
	_pick_new_patrol_point()


func _physics_process(delta: float) -> void:
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return

	if not is_on_floor():
		velocity.y -= GRAVITY * delta

	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_chant_cooldown = maxf(0.0, _chant_cooldown - delta)
	_dazzle_timer = maxf(0.0, _dazzle_timer - delta)

	# Bleed DoT from glass weapons / angle grinder
	if _bleed_timer > 0.0:
		_bleed_timer = maxf(0.0, _bleed_timer - delta)
		hp -= _bleed_dps * delta
		if hp <= 0.0:
			_die(world_ref.player if world_ref else null)
			return

	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		state = State.STUNNED
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		move_and_slide()
		_animate_limbs(delta, 0.0, true)
		return
	elif state == State.STUNNED:
		state = State.PATROL

	var player: Node3D = world_ref.player if (world_ref and is_instance_valid(world_ref.player)) else null
	var is_night: bool = (world_ref != null and world_ref.has_method("is_night") and bool(world_ref.call("is_night")))
	var hostile_now := is_night or force_hostile or provoked_daytime

	# Calm down non-holdout Staff when ceiling lights turn back ON
	if not is_night and not force_hostile and not provoked_daytime and state == State.CHASE:
		state = State.PATROL
		_pick_new_patrol_point()

	# Daytime passive proximity aggro check (affected by crafted Staff Disguise!)
	if player and not hostile_now and not is_night:
		var dist_p := global_position.distance_to(player.global_position)
		var aggro_mult := 1.0
		if player.get("inventory") and player.inventory.has_method("get_day_aggro_multiplier"):
			aggro_mult = float(player.inventory.call("get_day_aggro_multiplier"))
		var personal_space := 2.6 * aggro_mult
		# Only aggro during day if player crowds them loudly right in their face
		if dist_p < personal_space and float(player.get("current_noise_level")) > 0.45:
			provoked_daytime = true
			hostile_now = true

	# Sight check when hostile
	if player and hostile_now:
		if _can_see_player(player, is_night):
			state = State.CHASE
		elif force_hostile:
			# Holdout waves relentlessly march toward Exit / player!
			state = State.CHASE

	var diff_mults := SettingsManager.get_difficulty_multipliers()
	var spd_mult := float(diff_mults.get("staff_speed", 1.0))
	if _dazzle_timer > 0.0:
		spd_mult *= 0.48 # Slowed & dazzled by player LED Spotlight!

	match state:
		State.PATROL:
			_move_toward_point(_patrol_target, WALK_SPEED * spd_mult, delta)
			if global_position.distance_to(_patrol_target) < 1.6 or _stuck_timer > 2.5:
				_pick_new_patrol_point()
		State.INVESTIGATE:
			_move_toward_point(_investigate_pos, WALK_SPEED * 1.45 * spd_mult, delta)
			if global_position.distance_to(_investigate_pos) < 1.8 or _stuck_timer > 3.0:
				state = State.PATROL
				_pick_new_patrol_point()
		State.CHASE:
			if player == null:
				state = State.PATROL
			else:
				var target_pos := player.global_position
				# During Holdout, if saw rig is closer than player, attack saw rig or nearby barricades!
				if force_hostile and world_ref and world_ref.has_method("get_exit_world_position"):
					var exit_pos: Vector3 = world_ref.call("get_exit_world_position")
					if global_position.distance_to(exit_pos) < global_position.distance_to(player.global_position) * 0.75:
						target_pos = exit_pos

				var dist_player := global_position.distance_to(player.global_position)
				if dist_player < 2.25:
					velocity.x = 0.0
					velocity.z = 0.0
					_face_position(player.global_position, delta)
					if _attack_cooldown <= 0.0:
						_perform_player_attack(player, float(diff_mults.get("staff_damage", 1.0)))
				else:
					_move_toward_point(target_pos, CHASE_SPEED * spd_mult, delta)
					_check_barricade_obstruction()
					if _chant_cooldown <= 0.0 and dist_player < 20.0:
						_utter_chant()
		State.ATTACK_BARRICADE:
			if not is_instance_valid(_target_barricade):
				state = State.CHASE if hostile_now else State.PATROL
			else:
				velocity.x = 0.0
				velocity.z = 0.0
				_face_position(_target_barricade.global_position, delta)
				if global_position.distance_to(_target_barricade.global_position) > 3.2:
					state = State.CHASE if hostile_now else State.PATROL
				elif _attack_cooldown <= 0.0:
					_attack_cooldown = 1.15
					_target_barricade.take_damage(22.0 * float(diff_mults.get("staff_damage", 1.0)))

	move_and_slide()

	# Detect getting stuck against shelves/walls
	if global_position.distance_to(_last_pos) < 0.025 and state != State.ATTACK_BARRICADE:
		_stuck_timer += delta
	else:
		_stuck_timer = 0.0
	_last_pos = global_position

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_animate_limbs(delta, horiz_speed, false)


func hear_noise(noise_pos: Vector3, radius: float, loudness: float, source_tag: String) -> void:
	var dist := global_position.distance_to(noise_pos)
	var det_mult := float(SettingsManager.get_difficulty_multipliers().get("detection", 1.0))
	if dist > radius * det_mult:
		return

	var is_night: bool = (world_ref != null and world_ref.has_method("is_night") and bool(world_ref.call("is_night")))
	# Distraction plates & alarms draw Staff even during daytime!
	if source_tag == "distraction" or source_tag == "alarm":
		_investigate_pos = noise_pos
		state = State.INVESTIGATE
		return

	if is_night or force_hostile or provoked_daytime:
		_investigate_pos = noise_pos
		if state != State.CHASE and state != State.ATTACK_BARRICADE:
			state = State.INVESTIGATE
		if loudness > 0.75 and dist < 14.0:
			state = State.CHASE
	elif loudness > 0.85 and dist < 8.0:
		# Extreme power-tool noise right next to Staff attracts curiosity even by day
		_investigate_pos = noise_pos
		state = State.INVESTIGATE


func take_damage(amount: float, bleed_dmg: float, stun_sec: float, knockback: Vector3, attacker: Node) -> void:
	hp = maxf(0.0, hp - amount)
	provoked_daytime = true
	state = State.CHASE
	velocity += knockback

	if bleed_dmg > 0.0:
		_bleed_timer = 4.0
		_bleed_dps = bleed_dmg / 4.0
	if stun_sec > 0.0:
		_stun_timer = maxf(_stun_timer, stun_sec)
		GameEvents.notification_requested.emit("Staff stunned!", "info")

	if hp <= 0.0:
		_die(attacker)


func apply_spotlight_dazzle(duration: float) -> void:
	_dazzle_timer = maxf(_dazzle_timer, duration)


func is_actively_hostile() -> bool:
	return state == State.CHASE or state == State.ATTACK_BARRICADE


func get_hp_ratio() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func _die(killer: Node) -> void:
	AudioManager.play_sfx_3d("smash_soft", global_position, 1.0, 0.65)
	if killer and killer.get("inventory"):
		var inv: Node = killer.inventory
		inv.call("add_item", "uniform_fabric", randi_range(1, 2))
		inv.call("add_item", "name_tag", 1)
		GameEvents.notification_requested.emit("Defeated Staff! Looted Staff Uniform Fabric & Name Tag.", "loot")
	if world_ref and world_ref.has_method("increment_stat"):
		world_ref.call("increment_stat", "staff_defeated", 1)
	queue_free()


func _can_see_player(player: Node3D, is_night: bool) -> bool:
	# Cardboard Hiding Box breaks Staff line-of-sight unless they are right on top of you!
	if bool(player.get("is_hidden_in_box")) and global_position.distance_to(player.global_position) > 3.2:
		return false
	var det_mult := float(SettingsManager.get_difficulty_multipliers().get("detection", 1.0))
	var max_sight := (SIGHT_RANGE_NIGHT if is_night else SIGHT_RANGE_DAY_PROVOKED) * det_mult
	if bool(player.get("is_crouching")):
		max_sight *= 0.62
	var dist := global_position.distance_to(player.global_position)
	if dist > max_sight:
		return false

	var space := get_world_3d().direct_space_state
	var from_pt := global_position + Vector3(0.0, 1.85, 0.0)
	var to_pt := player.global_position + Vector3(0.0, 1.25, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	return hit.get("collider") == player


func _check_barricade_obstruction() -> void:
	var best: BuildableStructure = null
	var best_d := 2.4
	for node in get_tree().get_nodes_in_group("fortifications"):
		if node is BuildableStructure:
			var st := node as BuildableStructure
			if st.kind == "hiding_box" or st.kind == "noise_chime":
				continue
			var d := global_position.distance_to(st.global_position)
			if d < best_d:
				best_d = d
				best = st
	if best:
		_target_barricade = best
		state = State.ATTACK_BARRICADE


func _perform_player_attack(player: Node3D, dmg_mult: float) -> void:
	_attack_cooldown = 1.05
	_attack_anim_timer = 0.42
	if player.has_method("take_damage"):
		player.call("take_damage", 16.0 * dmg_mult, "Caught by SCP-3008-2 Staff after closing time", false, global_position)
	if _chant_cooldown <= 0.0:
		_utter_chant()


func _utter_chant() -> void:
	_chant_cooldown = randf_range(6.5, 11.5)
	var idx := randi() % CHANT_LINES.size()
	AudioManager.play_voice_3d("staff_chant_%d" % idx, global_position + Vector3(0.0, 2.0, 0.0), 3.0, randf_range(0.95, 1.04))
	var line: String = CHANT_LINES[idx]
	GameEvents.subtitle_requested.emit("SCP-3008-2 Staff", "\"%s\"" % line, 4.2)


func _move_toward_point(target: Vector3, speed: float, delta: float) -> void:
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.15:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var dir := to_target.normalized()
	# Simple side-step steering when stuck against furniture
	if _stuck_timer > 0.6:
		dir = dir.rotated(Vector3.UP, PI * 0.45)
	velocity.x = lerpf(velocity.x, dir.x * speed, delta * 7.5)
	velocity.z = lerpf(velocity.z, dir.z * speed, delta * 7.5)
	_face_position(global_position + dir, delta)


func _face_position(pos: Vector3, delta: float) -> void:
	var dx := pos.x - global_position.x
	var dz := pos.z - global_position.z
	if absf(dx) > 0.01 or absf(dz) > 0.01:
		var target_yaw := atan2(-dx, -dz)
		rotation.y = lerp_angle(rotation.y, target_yaw, delta * 7.5)


func _pick_new_patrol_point() -> void:
	_stuck_timer = 0.0
	var offset := Vector3(randf_range(-16.0, 16.0), 0.0, randf_range(-16.0, 16.0))
	_patrol_target = global_position + offset


func _animate_limbs(delta: float, horiz_speed: float, stunned: bool) -> void:
	if stunned:
		_head_mesh.rotation.z = sin(Time.get_ticks_msec() * 0.04) * 0.35
		return
	_anim_phase += delta * (1.8 + horiz_speed * 1.4)
	var swing := clampf(horiz_speed / 5.5, 0.0, 1.0) * 0.65
	if state == State.ATTACK_BARRICADE:
		swing = 0.9
		_anim_phase += delta * 6.5

	_left_leg.rotation.x = sin(_anim_phase) * swing
	_right_leg.rotation.x = -sin(_anim_phase) * swing
	if _attack_anim_timer > 0.0:
		# Visceral overhead strike lunge so the player clearly sees the Staff swing land!
		var strike_t := 1.0 - (_attack_anim_timer / 0.42)
		var lunge := sin(strike_t * PI)
		_left_arm.rotation.x = -1.65 - lunge * 0.95
		_right_arm.rotation.x = -1.55 - lunge * 1.05
		_head_mesh.rotation.x = lunge * 0.25
	elif state == State.CHASE or state == State.ATTACK_BARRICADE:
		# Uncanny reaching arms stretched slightly forward when hunting!
		_left_arm.rotation.x = -0.85 + sin(_anim_phase) * 0.35
		_right_arm.rotation.x = -0.85 - sin(_anim_phase) * 0.35
		_head_mesh.rotation.x = 0.0
	else:
		_left_arm.rotation.x = -sin(_anim_phase) * swing * 0.7
		_right_arm.rotation.x = sin(_anim_phase) * swing * 0.7
		_head_mesh.rotation.x = 0.0
	_head_mesh.rotation.z = sin(_anim_phase * 0.5) * 0.14


func _build_uncanny_staff_model() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 2.2
	col.shape = cap
	col.position = Vector3(0.0, 1.15, 0.0)
	add_child(col)

	var skin_mat := ProceduralTextures.get_colored_material(Color(0.88, 0.80, 0.72), 0.72)
	var shirt_mat := ProceduralTextures.get_staff_shirt_material()
	var collar_mat := ProceduralTextures.get_fabric_material(Color(0.06, 0.24, 0.60))
	var pants_mat := ProceduralTextures.get_fabric_material(Color(0.11, 0.14, 0.24))
	var shoe_mat := ProceduralTextures.get_colored_material(Color(0.08, 0.08, 0.10), 0.38)
	var badge_mat := ProceduralTextures.get_colored_material(Color(0.95, 0.96, 0.99), 0.25)

	# Smooth sculpted uncanny torso (tapered capsule + rounded shoulders + polo collar + waist)
	_add_capsule(self, 0.25, 0.96, Vector3(0.0, 1.50, 0.0), shirt_mat, Vector3(1.16, 1.0, 0.68))
	_add_cyl(self, 0.22, 0.25, 0.22, Vector3(0.0, 1.06, 0.0), pants_mat, Vector3.ZERO, 16)
	# Polo collar ring & lanyard + blank white nametag on chest
	_add_cyl(self, 0.13, 0.16, 0.09, Vector3(0.0, 1.94, 0.0), collar_mat, Vector3.ZERO, 16)
	_add_box(self, Vector3(0.14, 0.075, 0.025), Vector3(-0.14, 1.72, -0.18), badge_mat)
	# Neck cylinder
	_add_cyl(self, 0.075, 0.09, 0.14, Vector3(0.0, 2.02, 0.0), skin_mat, Vector3.ZERO, 14)

	# Faceless pale oval head (smooth high-polygon uncanny proportions)
	_head_mesh = Node3D.new()
	_head_mesh.position = Vector3(0.0, 2.06, 0.0)
	add_child(_head_mesh)
	var head_mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.45
	sm.radial_segments = 24
	sm.rings = 14
	head_mi.mesh = sm
	head_mi.material_override = skin_mat
	head_mi.position = Vector3(0.0, 0.19, 0.0)
	head_mi.scale = Vector3(0.94, 1.08, 0.96)
	_head_mesh.add_child(head_mi)

	# Unnaturally long lanky sculpted arms (shoulder cap -> sleeve -> elbow -> forearm -> hand)
	_left_arm = Node3D.new()
	_left_arm.position = Vector3(-0.34, 1.88, 0.0)
	add_child(_left_arm)
	_build_staff_arm(_left_arm, shirt_mat, skin_mat)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.34, 1.88, 0.0)
	add_child(_right_arm)
	_build_staff_arm(_right_arm, shirt_mat, skin_mat)

	# Long sculpted legs in dark uniform trousers + rounded dress shoes
	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-0.15, 1.02, 0.0)
	add_child(_left_leg)
	_build_staff_leg(_left_leg, pants_mat, shoe_mat)

	_right_leg = Node3D.new()
	_right_leg.position = Vector3(0.15, 1.02, 0.0)
	add_child(_right_leg)
	_build_staff_leg(_right_leg, pants_mat, shoe_mat)


static func _build_staff_arm(parent: Node3D, shirt_mat: Material, skin_mat: Material) -> void:
	_add_sphere(parent, 0.088, 0.18, Vector3(0.0, -0.02, 0.0), shirt_mat)
	_add_cyl(parent, 0.075, 0.068, 0.38, Vector3(0.0, -0.21, 0.0), shirt_mat, Vector3.ZERO, 14)
	_add_sphere(parent, 0.056, 0.11, Vector3(0.0, -0.42, 0.0), skin_mat)
	_add_cyl(parent, 0.056, 0.044, 0.62, Vector3(0.0, -0.73, 0.0), skin_mat, Vector3.ZERO, 14)
	# Slightly elongated pale uncanny hand
	_add_capsule(parent, 0.046, 0.18, Vector3(0.0, -1.08, -0.02), skin_mat, Vector3(0.85, 1.0, 1.1))


static func _build_staff_leg(parent: Node3D, pants_mat: Material, shoe_mat: Material) -> void:
	_add_cyl(parent, 0.105, 0.085, 0.50, Vector3(0.0, -0.25, 0.0), pants_mat, Vector3.ZERO, 14)
	_add_sphere(parent, 0.082, 0.16, Vector3(0.0, -0.50, 0.0), pants_mat)
	_add_cyl(parent, 0.082, 0.068, 0.46, Vector3(0.0, -0.73, 0.0), pants_mat, Vector3.ZERO, 14)
	_add_capsule(parent, 0.065, 0.24, Vector3(0.0, -0.97, -0.05), shoe_mat, Vector3(1.0, 0.68, 1.0), Vector3(PI * 0.5, 0.0, 0.0))


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, segs: int = 14) -> void:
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
	parent.add_child(mi)


static func _add_sphere(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = h
	sm.radial_segments = 16
	sm.rings = 10
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


static func _add_capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	mi.rotation = rot
	parent.add_child(mi)
