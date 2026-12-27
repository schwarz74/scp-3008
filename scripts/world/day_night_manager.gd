class_name DayNightManager
extends Node
## Controls the SCP-3008 day/night cycle driven by overhead store ceiling lights
## turning ON (Day) and abruptly shutting OFF (Night).
## Also coordinates dusk PA chimes, fluorescent flicker, fog, and Holdout alarm lighting.

const DAY_FRACTION := 0.62 # 0.0..0.62 = Day, 0.62..1.0 = Night
const DUSK_WARN_AT := 0.56

var day_number: int = 1
var cycle_time: float = 0.08 # 0.0..1.0
var is_night: bool = false
var paused_for_intro: bool = false
var holdout_alarm_mode: bool = false

var _dusk_warned: bool = false
var _world_env: WorldEnvironment = null
var _fixtures: Array[Dictionary] = [] # {light, mat, base_energy, is_exit}
var _flicker_timer: float = 0.0


func initialize(env: WorldEnvironment, p_day: int, p_cycle_time: float, p_is_night: bool, in_intro: bool) -> void:
	_world_env = env
	day_number = maxi(1, p_day)
	cycle_time = clampf(p_cycle_time, 0.0, 0.999)
	is_night = p_is_night
	paused_for_intro = in_intro
	_dusk_warned = cycle_time >= DUSK_WARN_AT and not is_night
	_apply_atmosphere(true)
	GameEvents.time_of_day_changed.emit(is_night, day_number, cycle_time)


func register_ceiling_light(light: OmniLight3D, tube_mat: StandardMaterial3D, base_energy: float, is_exit_light: bool) -> void:
	var entry := {
		"light": light,
		"mat": tube_mat,
		"base_energy": base_energy,
		"is_exit": is_exit_light,
	}
	_fixtures.append(entry)
	_apply_single_fixture(entry, 1.0)


func set_intro_active(in_intro: bool) -> void:
	paused_for_intro = in_intro
	_apply_atmosphere(true)


func set_holdout_alarm(active: bool) -> void:
	holdout_alarm_mode = active
	_apply_atmosphere(true)


func _process(delta: float) -> void:
	_cleanup_freed_fixtures()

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
			_apply_single_fixture(entry, flick)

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


func _apply_atmosphere(update_fixtures: bool) -> void:
	if _world_env and _world_env.environment:
		var env := _world_env.environment
		var bright := SettingsManager.brightness
		if paused_for_intro:
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.36, 0.44, 0.56)
			env.ambient_light_color = Color(0.84, 0.88, 0.96)
			env.ambient_light_energy = 0.72 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.55, 0.60, 0.68)
			env.fog_density = 0.008
		elif holdout_alarm_mode:
			env.background_color = Color(0.07, 0.01, 0.01)
			env.ambient_light_color = Color(0.55, 0.14, 0.12)
			env.ambient_light_energy = 0.22 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.20, 0.04, 0.04)
			env.fog_density = 0.032
		elif is_night:
			env.background_color = Color(0.01, 0.015, 0.025)
			env.ambient_light_color = Color(0.14, 0.18, 0.26)
			env.ambient_light_energy = 0.07 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.02, 0.025, 0.04)
			env.fog_density = 0.042
		else:
			env.background_color = Color(0.74, 0.76, 0.78)
			env.ambient_light_color = Color(0.92, 0.93, 0.90)
			env.ambient_light_energy = 0.52 * bright
			env.fog_enabled = true
			env.fog_light_color = Color(0.78, 0.80, 0.82)
			env.fog_density = 0.016

	if update_fixtures:
		for entry in _fixtures:
			_apply_single_fixture(entry, 1.0)


func _apply_single_fixture(entry: Dictionary, mult: float) -> void:
	var light: OmniLight3D = entry["light"]
	var mat: StandardMaterial3D = entry["mat"]
	if not is_instance_valid(light) or mat == null:
		return
	var base_e := float(entry["base_energy"])
	var is_exit := bool(entry["is_exit"])

	if is_night:
		light.visible = is_exit
		light.light_energy = 0.55 if is_exit else 0.0
		mat.emission_enabled = is_exit
		mat.emission_energy_multiplier = 1.2 if is_exit else 0.0
	else:
		light.visible = true
		light.light_energy = base_e * mult
		mat.emission_enabled = true
		mat.emission_energy_multiplier = (1.4 if is_exit else 2.5) * mult


func _apply_alarm_fixtures(pulse: float) -> void:
	for entry in _fixtures:
		var light: OmniLight3D = entry["light"]
		var mat: StandardMaterial3D = entry["mat"]
		if not is_instance_valid(light) or mat == null:
			continue
		light.visible = true
		light.light_color = Color(1.0, 0.18, 0.14)
		light.light_energy = 1.15 * pulse
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.15, 0.12)
		mat.emission_energy_multiplier = 2.6 * pulse


func _cleanup_freed_fixtures() -> void:
	for i in range(_fixtures.size() - 1, -1, -1):
		if not is_instance_valid(_fixtures[i]["light"]):
			_fixtures.remove_at(i)
