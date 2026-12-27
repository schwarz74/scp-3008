extends Node
## Dynamic Sound & Adaptive Music Manager.
## Automatically crossfades music based on gameplay scene:
##   menu -> intro_outside -> peaceful_day -> dusk_warning -> night_tension -> combat -> holdout -> victory
## Also manages pooled 2D & spatial 3D SFX on the FX bus.

const CROSSFADE_DURATION := 1.8
const SFX_POOL_SIZE := 14

const VOICE_FILES: Dictionary = {
	"intro_parking": "res://assets/audio/voice/intro_parking.mp3",
	"pa_welcome": "res://assets/audio/voice/pa_welcome.mp3",
	"intro_trapped": "res://assets/audio/voice/intro_trapped.mp3",
	"pa_closing_soon": "res://assets/audio/voice/pa_closing_soon.mp3",
	"staff_lights_out": "res://assets/audio/voice/staff_lights_out.mp3",
	"staff_chant_0": "res://assets/audio/voice/staff_chant_0.mp3",
	"staff_chant_1": "res://assets/audio/voice/staff_chant_1.mp3",
	"staff_chant_2": "res://assets/audio/voice/staff_chant_2.mp3",
	"staff_chant_3": "res://assets/audio/voice/staff_chant_3.mp3",
	"exit_discovered": "res://assets/audio/voice/exit_discovered.mp3",
	"pa_breach_alarm": "res://assets/audio/voice/pa_breach_alarm.mp3",
	"exit_opened": "res://assets/audio/voice/exit_opened.mp3",
}

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _pa_voice_player: AudioStreamPlayer
var _active_music_is_a: bool = true
var _current_music_scene: String = ""
var _music_cache: Dictionary = {}
var _sfx_cache: Dictionary = {}
var _voice_cache: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _crossfade_tween: Tween = null

# Dynamic scene state tracking
var _in_game: bool = false
var _in_intro: bool = false
var _is_night: bool = false
var _dusk_warning: bool = false
var _combat_active: bool = false
var _holdout_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_setup_players()
	_connect_events()
	set_music_scene("menu")


func _ensure_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("FX") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "FX")
		AudioServer.set_bus_send(idx, "Master")
	if AudioServer.get_bus_index("PA_Voice") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "PA_Voice")
		AudioServer.set_bus_send(idx, "FX")
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 280.0
		AudioServer.add_bus_effect(idx, hp)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3800.0
		AudioServer.add_bus_effect(idx, lp)
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.42
		rev.damping = 0.55
		rev.wet = 0.18
		rev.dry = 0.90
		AudioServer.add_bus_effect(idx, rev)


func _setup_players() -> void:
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	_music_a.volume_db = -80.0
	add_child(_music_a)

	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	_music_b.volume_db = -80.0
	add_child(_music_b)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "FX"
	add_child(_voice_player)

	_pa_voice_player = AudioStreamPlayer.new()
	_pa_voice_player.bus = "PA_Voice"
	add_child(_pa_voice_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "FX"
		add_child(p)
		_sfx_pool.append(p)


func _connect_events() -> void:
	GameEvents.intro_started.connect(func() -> void:
		_in_game = true
		_in_intro = true
		_holdout_active = false
		_combat_active = false
		_refresh_dynamic_music()
	)
	GameEvents.intro_completed.connect(func() -> void:
		_in_intro = false
		_refresh_dynamic_music()
	)
	GameEvents.game_started.connect(func(save_data: Dictionary) -> void:
		_in_game = true
		_in_intro = not bool(save_data.get("intro_completed", false))
		_is_night = bool(save_data.get("is_night", false))
		_dusk_warning = false
		_combat_active = false
		_holdout_active = false
		_refresh_dynamic_music()
	)
	GameEvents.time_of_day_changed.connect(func(is_night: bool, _day: int, _phase: float) -> void:
		_is_night = is_night
		_dusk_warning = false
		_refresh_dynamic_music()
	)
	GameEvents.dusk_warning_triggered.connect(func() -> void:
		_dusk_warning = true
		play_sfx("pa_chime", 0.0)
		_refresh_dynamic_music()
	)
	GameEvents.staff_alert_state_changed.connect(func(_count: int, combat: bool) -> void:
		if _combat_active != combat:
			_combat_active = combat
			_refresh_dynamic_music()
	)
	GameEvents.exit_holdout_started.connect(func(_dur: float) -> void:
		_holdout_active = true
		play_sfx("alarm_siren", 2.0)
		_refresh_dynamic_music()
	)
	GameEvents.exit_holdout_completed.connect(func() -> void:
		_holdout_active = false
		_refresh_dynamic_music()
	)
	GameEvents.player_escaped.connect(func(_stats: Dictionary) -> void:
		_in_game = false
		set_music_scene("victory")
	)
	GameEvents.player_died.connect(func(_reason: String) -> void:
		_combat_active = false
		_holdout_active = false
		set_music_scene("night_tension")
	)


func enter_menu_music() -> void:
	_in_game = false
	_in_intro = false
	_combat_active = false
	_holdout_active = false
	set_music_scene("menu")


func _refresh_dynamic_music() -> void:
	if not _in_game:
		set_music_scene("menu")
		return
	if _in_intro:
		set_music_scene("intro_outside")
	elif _holdout_active:
		set_music_scene("holdout")
	elif _combat_active:
		set_music_scene("combat")
	elif _is_night:
		set_music_scene("night_tension")
	elif _dusk_warning:
		set_music_scene("dusk_warning")
	else:
		set_music_scene("peaceful_day")


func set_music_scene(scene_name: String) -> void:
	if scene_name == _current_music_scene:
		return
	_current_music_scene = scene_name

	if not _music_cache.has(scene_name):
		_music_cache[scene_name] = ProceduralSynth.build_music_track(scene_name)

	var stream: AudioStreamWAV = _music_cache[scene_name]
	var incoming: AudioStreamPlayer = _music_b if _active_music_is_a else _music_a
	var outgoing: AudioStreamPlayer = _music_a if _active_music_is_a else _music_b
	_active_music_is_a = not _active_music_is_a

	incoming.stream = stream
	incoming.volume_db = -42.0
	incoming.play()

	if _crossfade_tween and _crossfade_tween.is_valid():
		_crossfade_tween.kill()

	_crossfade_tween = create_tween()
	_crossfade_tween.set_parallel(true)
	_crossfade_tween.tween_property(incoming, "volume_db", -5.0, CROSSFADE_DURATION)
	if outgoing.playing:
		_crossfade_tween.tween_property(outgoing, "volume_db", -48.0, CROSSFADE_DURATION)
		_crossfade_tween.chain().tween_callback(outgoing.stop)


func get_current_music_scene() -> String:
	return _current_music_scene


func play_sfx(sfx_name: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	var stream := _get_sfx_stream(sfx_name)
	var player := _sfx_pool[_sfx_pool_idx]
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.4, 2.5)
	player.play()


func play_sfx_3d(sfx_name: String, world_pos: Vector3, volume_db: float = 0.0, pitch_scale: float = 1.0, max_distance: float = 36.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root := get_tree().current_scene
	if root == null:
		play_sfx(sfx_name, volume_db, pitch_scale)
		return
	var player := AudioStreamPlayer3D.new()
	player.bus = "FX"
	player.stream = _get_sfx_stream(sfx_name)
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.4, 2.5)
	player.max_distance = max_distance
	player.unit_size = 5.0
	root.add_child(player)
	player.global_position = world_pos
	player.finished.connect(player.queue_free)
	player.play()


func play_voice(voice_id: String, volume_db: float = 0.0, use_pa_effect: bool = false, delay_sec: float = 0.0) -> void:
	var stream := get_voice_stream(voice_id)
	if stream == null:
		return
	if delay_sec > 0.0 and DisplayServer.get_name() != "headless":
		var timer := get_tree().create_timer(delay_sec, false)
		timer.timeout.connect(func() -> void:
			_start_voice_stream(stream, volume_db, use_pa_effect)
		)
	else:
		_start_voice_stream(stream, volume_db, use_pa_effect)


func _start_voice_stream(stream: AudioStream, volume_db: float, use_pa_effect: bool) -> void:
	var target := _pa_voice_player if use_pa_effect else _voice_player
	if target == null:
		return
	target.stream = stream
	target.volume_db = volume_db
	target.play()


func play_voice_3d(voice_id: String, world_pos: Vector3, volume_db: float = 2.5, pitch_scale: float = 1.0, max_distance: float = 34.0) -> void:
	var stream := get_voice_stream(voice_id)
	if stream == null:
		play_sfx_3d("staff_voice", world_pos, volume_db, pitch_scale, max_distance)
		return
	if DisplayServer.get_name() == "headless":
		return
	var root := get_tree().current_scene
	if root == null:
		_start_voice_stream(stream, volume_db, false)
		return
	var player := AudioStreamPlayer3D.new()
	player.bus = "FX"
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_scale, 0.65, 1.35)
	player.max_distance = max_distance
	player.unit_size = 6.0
	root.add_child(player)
	player.global_position = world_pos
	player.finished.connect(player.queue_free)
	player.play()


func get_voice_stream(voice_id: String) -> AudioStream:
	if _voice_cache.has(voice_id):
		return _voice_cache[voice_id]
	var path := str(VOICE_FILES.get(voice_id, ""))
	if path.is_empty():
		return null
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = ResourceLoader.load(path) as AudioStream
	if stream == null and FileAccess.file_exists(path):
		stream = AudioStreamMP3.load_from_file(path)
	if stream != null:
		_voice_cache[voice_id] = stream
	return stream


func _get_sfx_stream(sfx_name: String) -> AudioStreamWAV:
	if not _sfx_cache.has(sfx_name):
		_sfx_cache[sfx_name] = ProceduralSynth.build_sfx(sfx_name)
	return _sfx_cache[sfx_name]
