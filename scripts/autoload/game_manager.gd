extends Node
## High-level coordinator managing active session state, scene transitions,
## pause handling, and save delegation.

enum GameState {
	MAIN_MENU,
	PLAYING,
	PAUSED,
	GAME_OVER,
	VICTORY,
}

var current_state: int = GameState.MAIN_MENU
var active_save_data: Dictionary = {}
var main_coordinator: Node = null
var active_world: Node = null


func start_new_game(world_name: String, size_key: String, custom_seed: int = -1, skip_intro: bool = false, custom_grid_size: int = -1) -> void:
	active_save_data = SaveManager.create_new_save_data(world_name, size_key, custom_seed, skip_intro, custom_grid_size)
	SaveManager.save_game(active_save_data)
	_enter_world()


func load_existing_game(save_id: String) -> bool:
	var loaded := SaveManager.load_game(save_id)
	if loaded.is_empty():
		return false
	active_save_data = loaded
	_enter_world()
	return true


func save_active_game() -> bool:
	if active_world == null or active_save_data.is_empty():
		return false
	if active_world.has_method("collect_save_data"):
		active_save_data = active_world.call("collect_save_data", active_save_data)
	var ok := SaveManager.save_game(active_save_data)
	if ok:
		GameEvents.notification_requested.emit("Game Saved (%s)" % str(active_save_data.get("world_name", "")), "info")
	return ok


func return_to_main_menu(save_before_exit: bool = false) -> void:
	if save_before_exit and current_state in [GameState.PLAYING, GameState.PAUSED]:
		save_active_game()
	get_tree().paused = false
	current_state = GameState.MAIN_MENU
	active_world = null
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if main_coordinator and main_coordinator.has_method("show_main_menu"):
		main_coordinator.call("show_main_menu")


func set_paused(paused: bool) -> void:
	if current_state != GameState.PLAYING and current_state != GameState.PAUSED:
		return
	current_state = GameState.PAUSED if paused else GameState.PLAYING
	get_tree().paused = paused
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	GameEvents.game_paused.emit(paused)


func trigger_game_over(reason: String) -> void:
	current_state = GameState.GAME_OVER
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameEvents.player_died.emit(reason)


func trigger_victory(stats: Dictionary) -> void:
	save_active_game()
	current_state = GameState.VICTORY
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameEvents.player_escaped.emit(stats)


func _enter_world() -> void:
	get_tree().paused = false
	current_state = GameState.PLAYING
	if main_coordinator and main_coordinator.has_method("load_game_world"):
		main_coordinator.call("load_game_world", active_save_data)
	GameEvents.game_started.emit(active_save_data)
