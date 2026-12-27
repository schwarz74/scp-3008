extends Node
## Manages persistent Audio, Video, Gameplay, and Controls settings.
## Persists to user://settings.cfg and applies changes live to AudioServer,
## DisplayServer, InputMap, and gameplay subsystems.

const SETTINGS_PATH := "user://settings.cfg"
## Fixed virtual reference resolution used by Godot's canvas_items stretch mode.
## Keeping this constant ensures all menus and HUD elements scale proportionally
## across 720p, 1080p, 1440p, 4K, windowed, borderless, and fullscreen modes.
const BASE_UI_RESOLUTION := Vector2i(1280, 720)

enum DisplayMode {
	FULLSCREEN = 0,
	WINDOWED = 1,
	BORDERLESS_WINDOWED = 2,
}

const AVAILABLE_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1366, 768),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const ACTION_LABELS: Dictionary = {
	"move_forward": "Move Forward",
	"move_backward": "Move Backward",
	"move_left": "Move Left",
	"move_right": "Move Right",
	"jump": "Jump",
	"sprint": "Sprint",
	"crouch": "Crouch / Hide",
	"primary_action": "Smash / Attack / Place",
	"secondary_action": "Quiet Disassemble / Throw / Cancel",
	"interact": "Interact / Pickup / Eat",
	"inventory": "Inventory & Crafting",
	"build_mode": "Toggle Build Mode",
	"rotate_build": "Rotate Structure",
	"toggle_beacon": "Toggle Flashlight / Exit Beacon",
	"quick_save": "Quick Save",
	"pause_menu": "Pause Menu",
}

const ACTION_ORDER: Array[String] = [
	"move_forward",
	"move_backward",
	"move_left",
	"move_right",
	"jump",
	"sprint",
	"crouch",
	"primary_action",
	"secondary_action",
	"interact",
	"inventory",
	"build_mode",
	"rotate_build",
	"toggle_beacon",
	"quick_save",
	"pause_menu",
]

## Default bindings: each entry stores {"type": "key"|"mouse", "code": int}
const DEFAULT_KEYBINDS: Dictionary = {
	"move_forward": {"type": "key", "code": KEY_W},
	"move_backward": {"type": "key", "code": KEY_S},
	"move_left": {"type": "key", "code": KEY_A},
	"move_right": {"type": "key", "code": KEY_D},
	"jump": {"type": "key", "code": KEY_SPACE},
	"sprint": {"type": "key", "code": KEY_SHIFT},
	"crouch": {"type": "key", "code": KEY_C},
	"primary_action": {"type": "mouse", "code": MOUSE_BUTTON_LEFT},
	"secondary_action": {"type": "mouse", "code": MOUSE_BUTTON_RIGHT},
	"interact": {"type": "key", "code": KEY_E},
	"inventory": {"type": "key", "code": KEY_TAB},
	"build_mode": {"type": "key", "code": KEY_B},
	"rotate_build": {"type": "key", "code": KEY_R},
	"toggle_beacon": {"type": "key", "code": KEY_F},
	"quick_save": {"type": "key", "code": KEY_F5},
	"pause_menu": {"type": "key", "code": KEY_ESCAPE},
}

# Audio settings (0.0 to 1.0 linear)
var master_volume: float = 0.85
var music_volume: float = 0.65
var fx_volume: float = 0.85

# Video settings
var display_mode: int = DisplayMode.WINDOWED
var resolution_index: int = 0 # 1280x720 default for safe windowed start
var vsync_enabled: bool = true
var shadow_quality: int = 1 # 0=Low, 1=Medium, 2=High
var brightness: float = 1.0

# Gameplay settings
var fov: float = 80.0
var mouse_sensitivity: float = 0.22
var invert_y: bool = false
var head_bob_enabled: bool = true
var difficulty: int = 1 # 0=Forgiving, 1=Standard, 2=Hardcore
var day_cycle_minutes: float = 4.0 # Full day+night cycle length in real minutes
var show_subtitles: bool = true
var show_noise_meter: bool = true
var holdout_duration_seconds: float = 150.0 # 2.5 minutes (in 2-3 min spec)

# Controls
var keybinds: Dictionary = {}


func _ready() -> void:
	_reset_keybinds_dict()
	load_settings()
	apply_all_settings()


func _reset_keybinds_dict() -> void:
	keybinds.clear()
	for action_name in DEFAULT_KEYBINDS:
		keybinds[action_name] = DEFAULT_KEYBINDS[action_name].duplicate()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SETTINGS_PATH)
	if err != OK:
		return

	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	fx_volume = clampf(float(cfg.get_value("audio", "fx_volume", fx_volume)), 0.0, 1.0)

	display_mode = clampi(int(cfg.get_value("video", "display_mode", display_mode)), 0, 2)
	resolution_index = clampi(int(cfg.get_value("video", "resolution_index", resolution_index)), 0, AVAILABLE_RESOLUTIONS.size() - 1)
	vsync_enabled = bool(cfg.get_value("video", "vsync_enabled", vsync_enabled))
	shadow_quality = clampi(int(cfg.get_value("video", "shadow_quality", shadow_quality)), 0, 2)
	brightness = clampf(float(cfg.get_value("video", "brightness", brightness)), 0.7, 1.4)

	fov = clampf(float(cfg.get_value("gameplay", "fov", fov)), 60.0, 110.0)
	mouse_sensitivity = clampf(float(cfg.get_value("gameplay", "mouse_sensitivity", mouse_sensitivity)), 0.05, 1.0)
	invert_y = bool(cfg.get_value("gameplay", "invert_y", invert_y))
	head_bob_enabled = bool(cfg.get_value("gameplay", "head_bob_enabled", head_bob_enabled))
	difficulty = clampi(int(cfg.get_value("gameplay", "difficulty", difficulty)), 0, 2)
	day_cycle_minutes = clampf(float(cfg.get_value("gameplay", "day_cycle_minutes", day_cycle_minutes)), 2.0, 12.0)
	show_subtitles = bool(cfg.get_value("gameplay", "show_subtitles", show_subtitles))
	show_noise_meter = bool(cfg.get_value("gameplay", "show_noise_meter", show_noise_meter))
	holdout_duration_seconds = clampf(float(cfg.get_value("gameplay", "holdout_duration_seconds", holdout_duration_seconds)), 120.0, 180.0)

	for action_name in DEFAULT_KEYBINDS:
		var saved_val: Variant = cfg.get_value("controls", action_name, null)
		if saved_val is Dictionary and saved_val.has("type") and saved_val.has("code"):
			keybinds[action_name] = {
				"type": str(saved_val["type"]),
				"code": int(saved_val["code"]),
			}


func save_settings() -> void:
	var cfg := ConfigFile.new()

	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "fx_volume", fx_volume)

	cfg.set_value("video", "display_mode", display_mode)
	cfg.set_value("video", "resolution_index", resolution_index)
	cfg.set_value("video", "vsync_enabled", vsync_enabled)
	cfg.set_value("video", "shadow_quality", shadow_quality)
	cfg.set_value("video", "brightness", brightness)

	cfg.set_value("gameplay", "fov", fov)
	cfg.set_value("gameplay", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("gameplay", "invert_y", invert_y)
	cfg.set_value("gameplay", "head_bob_enabled", head_bob_enabled)
	cfg.set_value("gameplay", "difficulty", difficulty)
	cfg.set_value("gameplay", "day_cycle_minutes", day_cycle_minutes)
	cfg.set_value("gameplay", "show_subtitles", show_subtitles)
	cfg.set_value("gameplay", "show_noise_meter", show_noise_meter)
	cfg.set_value("gameplay", "holdout_duration_seconds", holdout_duration_seconds)

	for action_name in keybinds:
		cfg.set_value("controls", action_name, keybinds[action_name])

	cfg.save(SETTINGS_PATH)


func apply_all_settings() -> void:
	apply_audio_settings()
	apply_video_settings()
	apply_control_settings()
	GameEvents.settings_changed.emit("all")


func apply_audio_settings() -> void:
	_ensure_audio_buses()
	_set_bus_linear("Master", master_volume)
	_set_bus_linear("Music", music_volume)
	_set_bus_linear("FX", fx_volume)
	GameEvents.settings_changed.emit("audio")


func _ensure_audio_buses() -> void:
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


func _set_bus_linear(bus_name: String, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func apply_video_settings() -> void:
	var res := AVAILABLE_RESOLUTIONS[clampi(resolution_index, 0, AVAILABLE_RESOLUTIONS.size() - 1)]

	# Always preserve the fixed reference UI canvas resolution so UI scales
	# smoothly with whatever display mode / resolution is chosen.
	var root_window := get_tree().root if get_tree() else null
	if root_window:
		root_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root_window.content_scale_size = BASE_UI_RESOLUTION
		root_window.content_scale_factor = 1.0

	if DisplayServer.get_name() == "headless":
		GameEvents.settings_changed.emit("video")
		return

	var screen_idx := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen_idx)
	var screen_pos := DisplayServer.screen_get_position(screen_idx)
	var usable_rect := DisplayServer.screen_get_usable_rect(screen_idx)

	match display_mode:
		DisplayMode.FULLSCREEN:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
			if root_window:
				root_window.scaling_3d_scale = clampf(float(res.y) / float(maxi(screen_size.y, 1)), 0.5, 1.0)
		DisplayMode.BORDERLESS_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_size(screen_size)
			DisplayServer.window_set_position(screen_pos)
			if root_window:
				root_window.scaling_3d_scale = clampf(float(res.y) / float(maxi(screen_size.y, 1)), 0.5, 1.0)
		DisplayMode.WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var max_w := maxi(640, usable_rect.size.x)
			var max_h := maxi(360, usable_rect.size.y)
			var clamped_size := Vector2i(mini(res.x, max_w), mini(res.y, max_h))
			DisplayServer.window_set_size(clamped_size)
			DisplayServer.window_set_position(usable_rect.position + (usable_rect.size - clamped_size) / 2)
			if root_window:
				root_window.scaling_3d_scale = 1.0

	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)

	GameEvents.settings_changed.emit("video")


func apply_control_settings() -> void:
	for action_name in keybinds:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		else:
			InputMap.action_erase_events(action_name)

		var binding: Dictionary = keybinds[action_name]
		var ev := _dict_to_input_event(binding)
		if ev:
			InputMap.action_add_event(action_name, ev)

	# Hotbar 1-9 convenience actions
	for i in range(1, 10):
		var hotbar_action := "hotbar_%d" % i
		if not InputMap.has_action(hotbar_action):
			InputMap.add_action(hotbar_action)
			var key_ev := InputEventKey.new()
			key_ev.physical_keycode = (KEY_1 + i - 1) as Key
			InputMap.action_add_event(hotbar_action, key_ev)

	GameEvents.keybinds_changed.emit()


func set_keybind(action_name: String, event: InputEvent) -> bool:
	if not keybinds.has(action_name):
		return false
	if event is InputEventKey:
		var k := event as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if code == KEY_NONE:
			return false
		keybinds[action_name] = {"type": "key", "code": int(code)}
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		keybinds[action_name] = {"type": "mouse", "code": int(mb.button_index)}
	else:
		return false

	apply_control_settings()
	save_settings()
	return true


func restore_default_keybinds() -> void:
	_reset_keybinds_dict()
	apply_control_settings()
	save_settings()


func get_binding_display_name(action_name: String) -> String:
	if not keybinds.has(action_name):
		return "Unbound"
	var binding: Dictionary = keybinds[action_name]
	if binding["type"] == "key":
		return OS.get_keycode_string(binding["code"] as Key)
	elif binding["type"] == "mouse":
		match int(binding["code"]):
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			MOUSE_BUTTON_XBUTTON1:
				return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2:
				return "Mouse 5"
			_:
				return "Mouse %d" % int(binding["code"])
	return "Unbound"


func get_difficulty_multipliers() -> Dictionary:
	match difficulty:
		0: # Forgiving
			return {"staff_damage": 0.65, "staff_speed": 0.85, "needs_rate": 0.65, "detection": 0.8}
		2: # Hardcore
			return {"staff_damage": 1.45, "staff_speed": 1.15, "needs_rate": 1.35, "detection": 1.25}
		_: # Standard
			return {"staff_damage": 1.0, "staff_speed": 1.0, "needs_rate": 1.0, "detection": 1.0}


func _dict_to_input_event(binding: Dictionary) -> InputEvent:
	if binding.get("type", "") == "key":
		var key_ev := InputEventKey.new()
		key_ev.physical_keycode = int(binding["code"]) as Key
		return key_ev
	elif binding.get("type", "") == "mouse":
		var mb_ev := InputEventMouseButton.new()
		mb_ev.button_index = int(binding["code"]) as MouseButton
		return mb_ev
	return null
