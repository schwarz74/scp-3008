extends Node
## Root application scene coordinator (`res://scenes/main.tscn`).
## Owns the active 3D GameWorld and UI CanvasLayer overlays cleanly so menus,
## settings, pause, HUD, and inventory transitions remain decoupled.

var _world_container: Node3D
var _ui_layer: CanvasLayer

var _main_menu: MainMenu
var _settings_menu: SettingsMenu
var _hud: GameHUD
var _inv_ui: InventoryCraftingUI
var _build_menu: BuildMenuUI
var _pause_menu: PauseMenu
var _end_screen: EndScreenUI

var _current_world: GameWorld = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.main_coordinator = self

	_world_container = Node3D.new()
	_world_container.name = "WorldContainer"
	_world_container.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world_container)

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UILayer"
	add_child(_ui_layer)

	_hud = GameHUD.new()
	_hud.visible = false
	_ui_layer.add_child(_hud)

	_inv_ui = InventoryCraftingUI.new()
	_ui_layer.add_child(_inv_ui)

	_build_menu = BuildMenuUI.new()
	_ui_layer.add_child(_build_menu)

	_main_menu = MainMenu.new()
	_main_menu.open_settings_requested.connect(_on_open_settings)
	_ui_layer.add_child(_main_menu)

	_pause_menu = PauseMenu.new()
	_pause_menu.open_settings_requested.connect(_on_open_settings)
	_ui_layer.add_child(_pause_menu)

	_end_screen = EndScreenUI.new()
	_ui_layer.add_child(_end_screen)

	_settings_menu = SettingsMenu.new()
	_settings_menu.closed.connect(_on_settings_closed)
	_ui_layer.add_child(_settings_menu)

	GameEvents.game_paused.connect(func(is_paused: bool) -> void:
		_pause_menu.visible = is_paused and not _settings_menu.visible
		if is_paused and _inv_ui.visible:
			_inv_ui.visible = false
		if is_paused and _build_menu.visible:
			_build_menu.visible = false
	)

	show_main_menu()


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING:
		if event.is_action_pressed("inventory"):
			if _build_menu.visible:
				_build_menu.close_menu(false)
			_inv_ui.toggle_open()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("build_mode"):
			if _inv_ui.visible:
				_inv_ui.close_ui()
			if _build_menu.visible:
				_build_menu.close_menu(false)
			else:
				_build_menu.open_menu()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("pause_menu"):
			if _inv_ui.visible:
				_inv_ui.close_ui()
			elif _build_menu.visible:
				_build_menu.close_menu(false)
			else:
				GameManager.set_paused(true)
			get_viewport().set_input_as_handled()
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		if event.is_action_pressed("pause_menu"):
			if _settings_menu.visible:
				_settings_menu.visible = false
				_pause_menu.visible = true
			else:
				GameManager.set_paused(false)
			get_viewport().set_input_as_handled()


func show_main_menu() -> void:
	_clear_world()
	_hud.visible = false
	_inv_ui.visible = false
	_build_menu.visible = false
	_pause_menu.visible = false
	_end_screen.visible = false
	_main_menu.show_menu()


func load_game_world(save_data: Dictionary) -> void:
	_clear_world()
	_main_menu.visible = false
	_pause_menu.visible = false
	_end_screen.visible = false
	_inv_ui.visible = false
	_build_menu.visible = false

	_current_world = GameWorld.new()
	_current_world.name = "GameWorld"
	_world_container.add_child(_current_world)
	_current_world.initialize_world(save_data)

	_hud.bind_world(_current_world)
	_hud.visible = true
	_inv_ui.bind_world(_current_world)
	_build_menu.bind_world(_current_world)


func _on_open_settings() -> void:
	if GameManager.current_state == GameManager.GameState.PAUSED:
		_pause_menu.visible = false
	_settings_menu.open_settings()


func _on_settings_closed() -> void:
	if GameManager.current_state == GameManager.GameState.PAUSED:
		_pause_menu.visible = true


func _clear_world() -> void:
	if _current_world and is_instance_valid(_current_world):
		_current_world.queue_free()
		_current_world = null
