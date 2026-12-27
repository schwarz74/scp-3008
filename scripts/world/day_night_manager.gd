class_name DayNightManager
extends Node
## Controls the SCP-3008 day/night cycle driven by overhead store ceiling lights
## turning ON (Day) and abruptly shutting OFF (Night).
## Manages dynamic closest-N shadow budgeting for smooth real-time ceiling shadows,
## fluorescent shader flicker, SSAO contact shadows, fog, and Holdout alarm lighting.

const DAY_FRACTION := 0.62 # 0.0..0.62 = Day, 0.62..1.0 = Night
const DUSK_WARN_AT := 0.56

var day_number: int = 1
var cycle_time: float = 0.08 # 0.0..1.0
var is_night: bool = false
var paused_for_intro: bool = false
var holdout_alarm_mode: bool = false

var _dusk_warned: bool = false
var _world_env: WorldEnvironment = null
var _player_ref: Node3D = null
var _fixtures: Array[Dictionary] = [] # {light, mat, base_energy, is_exit, base_color}
var _flicker_timer: float = 0.0
var _shadow_budget_timer: float = 0.0


func _ready() -> void:
	GameEvents.settings_changed.connect(func(sec: String) -> void:
		if sec == "video" or sec == "all":
			_apply_atmosphere(false)
			_update_shadow_budget()
	)


func initialize(env: WorldEnvironment, p_day: int, p_cycle_time: float, p_is_night: bool, in_intro: bool, p_player: Node3D = null) -> void:
	_world_env = env
	_player_ref = p_player
	day_number = maxi(1, p_day)
	cycle_time = clampf(p_cycle_time, 0.0, 0.999)
	is_night = p_is_night
	paused_for_intro = in_intro
	_dusk_warned = cycle_time >= DUSK_WARN_AT and not is_night
	_apply_atmosphere(true)
	GameEvents.time_of_day_changed.emit(is_night, day_number, cycle_time)


func set_player_ref(p_player: Node3D) -> void:
	_player_ref = p_player
	_update_shadow_budget()


func register_ceiling_light(light: Light3D, tube_mat: Material, base_energy: float, is_exit_light: bool, base_col: Color = Color(1.0, 0.96, 0.88)) -> void:
	var entry := {
		"light": light,
		"mat": tube_mat,
		"base_energy": base_energy,
		"is_exit": is_exit_light,
		"base_color": base_col,
	}
	_fixtures.append(entry)
	_apply_single_fixture(entry, 1.0, 0.0)


func set_intro_active(in_intro: bool) -> void:
	paused_for_intro = in_intro
	_apply_atmosphere(true)


func set_holdout_alarm(active: bool) -> void:
	holdout_alarm_mode = active
	_apply_atmosphere(true)


func _process(delta: float) -> void:
	_cleanup_freed_fixtures()

	_shadow_budget_timer += delta
	if _shadow_budget_timer >= 0.25:
		_shadow_budget_timer = 0.0
		_update_shadow_budget()

	if holdout_alarm_mode:
		_flicker_timer += delta * 6.5
		var pulse := 0.35 + 0.65 * absf(sin(_flicker_timer))
		_apply_alarm_fixtures(pulse)
		return

	if paused_for_intro:
		return

	var cycle_seconds := maxf(60.0, SettingsManager.day_cycle_minutes * 60.0)
	cycle_time += delta / cycle_seconds

	if not _dusk_warned and not is_night and cycle_time >= DUSK_WARN_AT:
		_dusk_warned = true
		GameEvents.dusk_warning_triggered.emit()
		GameEvents.subtitle_requested.emit(
			"PA System",
			"Attention shoppers: the store will be closing shortly. Please prepare to exit.",
			6.0
		)
		AudioManager.play_voice("pa_closing_soon", 2.0, true, 0.95)
		GameEvents.notification_requested.emit("Store lights flickering — Night falls soon!", "warning")

	# Flickering ceiling lights right before closing
	if _dusk_warned and not is_night:
		_flicker_timer += delta * 18.0
		var flick := 0.35 if sin(_flicker_timer * 2.7) > 0.72 else 1.0
		for entry in _fixtures:
			_apply_single_fixture(entry, flick, 0.85)

	if not is_night and cycle_time >= DAY_FRACTION:
		is_night = true
		AudioManager.play_sfx("lights_off_clunk", 2.0)
		_apply_atmosphere(true)
		GameEvents.lights_toggled.emit(false)
		GameEvents.time_of_day_changed.emit(true, day_number, cycle_time)
		GameEvents.subtitle_requested.emit(
			"SCP-3008-2",
			"The store is now closed, please exit the building.",
			6.5
		)
		AudioManager.play_voice("staff_lights_out", 2.5, true, 0.55)
		GameEvents.notification_requested.emit("LIGHTS OUT — Staff are now HOSTILE!", "warning")

	elif cycle_time >= 1.0:
		cycle_time = fmod(cycle_time, 1.0)
		day_number += 1
		is_night = false
		_dusk_warned = false
		AudioManager.play_sfx("lights_on_hum", 0.5)
		_apply_atmosphere(true)
		GameEvents.lights_toggled.emit(true)
		GameEvents.time_of_day_changed.emit(false, day_number, cycle_time)
		GameEvents.notification_requested.emit("Day %d — Ceiling lights restored. Staff returned to passive patrol." % day_number, "success")


func get_phase_label() -> String:
	if paused_for_intro:
		return "OUTSIDE — PARKING LOT"
	if holdout_alarm_mode:
		return "STORE CLOSING — HOLDOUT!"
	if is_night:
		return "NIGHT %d — LIGHTS OFF" % day_number
	if _dusk_warned:
		return "DAY %d — CLOSING SOON" % day_number
	return "DAY %d — LIGHTS ON" % day_number


func get_remaining_phase_seconds() -> float:
	var cycle_seconds := maxf(60.0, SettingsManager.day_cycle_minutes * 60.0)
	if is_night:
		return maxf(0.0, (1.0 - cycle_time) * cycle_seconds)
	return maxf(0.0, (DAY_FRACTION - cycle_time) * cycle_seconds)


func get_active_shadow_light_count() -> int:
	var cnt := 0
	for entry in _fixtures:
		var light: Light3D = entry["light"]
		if is_instance_valid(light) and light.visible and light.shadow_enabled:
			cnt += 1
	return cnt


func _update_shadow_budget() -> void:
	if _fixtures.is_empty():
		return
	# Dynamically enable real-time soft shadows on the closest ceiling fixtures around the player
	# (scaled smoothly by Video -> Lighting & Shadow Quality setting!)
	var max_shadow_lights := 6
	match SettingsManager.shadow_quality:
		0: max_shadow_lights = 5  # Low (nearest immediate cell + neighbors)
		1: max_shadow_lights = 10 # Medium (full 3x3 surrounding room cluster!)
		2: max_shadow_lights = 16 # High (wide atmospheric multi-aisle shadows!)

	var ref_pos := _player_ref.global_position if (_player_ref and is_instance_valid(_player_ref)) else Vector3.ZERO
	var ranked: Array[Dictionary] = []
	for entry in _fixtures:
		var light: Light3D = entry["light"]
		if not is_instance_valid(light):
			continue
		var d2 := light.global_position.distance_squared_to(ref_pos)
		ranked.append({"light": light, "d2": d2})

	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["d2"]) < float(b["d2"])
	)

	var shadow_blur := 1.2 if SettingsManager.shadow_quality == 0 else (1.75 if SettingsManager.shadow_quality == 1 else 2.2)
	for i in range(ranked.size()):
		var l: Light3D = ranked[i]["light"]
		l.shadow_enabled = (i < max_shadow_lights)
		l.shadow_blur = shadow_blur


func _apply_atmosphere(update_fixtures: bool) -> void:
	if _world_env and _world_env.environment:
		var env := _world_env.environment
		var bright := SettingsManager.brightness
		# Grounded SSAO contact shadows under furniture, walls, Staff, and player!
		env.ssao_enabled = SettingsManager.shadow_quality >= 1
		env.ssao_radius = 0.85 if SettingsManager.shadow_quality == 1 else 1.15
		env.ssao_intensity = 1.65 if SettingsManager.shadow_quality == 1 else 2.15
		env.ssao_power = 1.5
		env.ssao_detail = 0.6

		if paused_for_intro:
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.36, 0.44, 0.56)
			env.ambient_light_color = Color(0.76, 0.82, 0.92)
			env.ambient_light_energy = 0.55 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.55, 0.60, 0.68)
			env.fog_density = 0.007
		elif holdout_alarm_mode:
			env.background_color = Color(0.07, 0.01, 0.01)
			env.ambient_light_color = Color(0.45, 0.12, 0.10)
			env.ambient_light_energy = 0.18 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.20, 0.04, 0.04)
			env.fog_density = 0.030
		elif is_night:
			env.background_color = Color(0.01, 0.015, 0.025)
			env.ambient_light_color = Color(0.12, 0.16, 0.24)
			env.ambient_light_energy = 0.06 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.02, 0.025, 0.04)
			env.fog_density = 0.040
		else:
			# Crisp ambient-to-key lighting ratio so real-time ceiling shadows read cleanly on the floor!
			env.background_color = Color(0.68, 0.70, 0.74)
			env.ambient_light_color = Color(0.86, 0.88, 0.92)
			env.ambient_light_energy = 0.24 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.72, 0.74, 0.78)
			env.fog_density = 0.013

	if update_fixtures:
		for entry in _fixtures:
			_apply_single_fixture(entry, 1.0, 0.0)


func _apply_single_fixture(entry: Dictionary, mult: float, flicker_amt: float) -> void:
	var light: Light3D = entry["light"]
	var mat: Material = entry["mat"]
	if not is_instance_valid(light) or mat == null:
		return
	var base_e := float(entry["base_energy"])
	var is_exit := bool(entry["is_exit"])
	var base_col: Color = entry.get("base_color", Color(1.0, 0.96, 0.88))

	if is_night:
		light.visible = is_exit
		light.light_energy = 0.95 if is_exit else 0.0
		_set_tube_material(mat, base_col, 1.2 if is_exit else 0.0, 0.0)
	else:
		light.visible = true
		light.light_color = Color(1.0, 0.42, 0.36) if is_exit else base_col
		light.light_energy = base_e * mult
		_set_tube_material(mat, base_col, (1.5 if is_exit else 2.8) * mult, flicker_amt)


func _apply_alarm_fixtures(pulse: float) -> void:
	var alarm_col := Color(1.0, 0.16, 0.12)
	for entry in _fixtures:
		var light: Light3D = entry["light"]
		var mat: Material = entry["mat"]
		if not is_instance_valid(light) or mat == null:
			continue
		light.visible = true
		light.light_color = alarm_col
		light.light_energy = 2.0 * pulse
		_set_tube_material(mat, alarm_col, 3.0 * pulse, 0.4)


static func _set_tube_material(mat: Material, col: Color, energy: float, flicker_amt: float) -> void:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		sm.set_shader_parameter("tube_color", col)
		sm.set_shader_parameter("emission_energy", energy)
		sm.set_shader_parameter("flicker_strength", flicker_amt)
	elif mat is StandardMaterial3D:
		var std := mat as StandardMaterial3D
		std.emission_enabled = energy > 0.01
		std.emission = col
		std.emission_energy_multiplier = energy


func _cleanup_freed_fixtures() -> void:
	for i in range(_fixtures.size() - 1, -1, -1):
		if not is_instance_valid(_fixtures[i]["light"]):
			_fixtures.remove_at(i)
