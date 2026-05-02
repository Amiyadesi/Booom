extends Node
class_name WindowManager

signal managed_window_close_requested(window_id: StringName)
signal managed_window_registered(window_id: StringName, window: Window)

const GROUP_NAME := &"window_manager"
const GAME_WINDOW_ID := &"game"
const DEFAULT_GAME_WINDOW_SIZE := Vector2i(1280, 720)
const MANAGED_WINDOW_CONTROLLER_SCRIPT := preload("res://scenes/CoreOrgan/Window/managed_window_controller.gd")

@export var game_packed: PackedScene
@export var game_window_title := "Boundary Window"
@export var game_window_size := DEFAULT_GAME_WINDOW_SIZE
@export var min_game_window_size := Vector2i(640, 360)

var _windows_by_id: Dictionary = {}
var _controllers_by_id: Dictionary = {}
var _game_instance: Node


func _ready() -> void:
	add_to_group(GROUP_NAME)
	get_tree().set_auto_accept_quit(false)
	_configure_root_overlay()
	if game_packed != null:
		call_deferred("instantiate_game_window")


func instantiate_game_window() -> Window:
	var game_window := Window.new()
	game_window.name = "GameWindow"
	game_window.title = game_window_title
	game_window.size = game_window_size
	game_window.min_size = min_game_window_size
	game_window.position = _center_position_for_size(game_window_size)
	game_window.mode = Window.MODE_WINDOWED
	game_window.borderless = false
	game_window.always_on_top = true
	game_window.unresizable = true
	game_window.maximize_disabled = true
	game_window.minimize_disabled = true
	game_window.transparent_bg = false
	game_window.visible = false
	add_child(game_window)
	register_window(GAME_WINDOW_ID, game_window)

	if game_packed != null:
		_game_instance = game_packed.instantiate()
		game_window.add_child(_game_instance)
	game_window.visible = true
	return game_window


func register_window(window_id: StringName, window: Window) -> Node:
	if window == null or window_id.is_empty():
		return null
	var key := String(window_id)
	_windows_by_id[key] = window

	var controller := window.get_node_or_null("ManagedWindowController")
	if controller == null:
		controller = MANAGED_WINDOW_CONTROLLER_SCRIPT.new()
		controller.name = "ManagedWindowController"
		window.add_child(controller)
	controller.configure(window_id, window)
	_controllers_by_id[key] = controller

	if not window.close_requested.is_connected(_on_managed_window_close_requested):
		window.close_requested.connect(_on_managed_window_close_requested.bind(window_id))
	managed_window_registered.emit(window_id, window)
	return controller


func get_window_by_id(window_id: StringName) -> Window:
	return _windows_by_id.get(String(window_id), null) as Window


func get_controller_by_id(window_id: StringName) -> Node:
	return _controllers_by_id.get(String(window_id), null) as Node


func get_game_instance() -> Node:
	return _game_instance


func spawn_observation_teaser_windows(count: int = 3, base_size: Vector2i = Vector2i(260, 140)) -> Array[Window]:
	var spawned: Array[Window] = []
	var screen_rect := _resolve_screen_rect()
	for index in range(maxi(count, 0)):
		var teaser := Window.new()
		teaser.name = "ObservationTeaserWindow%d" % (index + 1)
		teaser.title = "OBS-%02d" % (index + 1)
		teaser.size = base_size
		teaser.position = screen_rect.position + Vector2i(
			80 + index * (base_size.x + 24),
			maxi(80, screen_rect.size.y - base_size.y - 96)
		)
		teaser.borderless = false
		teaser.always_on_top = true
		teaser.unresizable = true
		teaser.unfocusable = true
		teaser.transparent_bg = false
		var label := Label.new()
		label.text = "OBSERVING..."
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		teaser.add_child(label)
		add_child(teaser)
		var teaser_id := StringName("teaser_%d" % index)
		register_window(teaser_id, teaser)
		teaser.visible = true
		spawned.append(teaser)
	return spawned


func _configure_root_overlay() -> void:
	var root_window := get_window()
	var screen_rect := _resolve_screen_rect()
	root_window.mode = Window.MODE_WINDOWED
	root_window.borderless = true
	root_window.always_on_top = true
	root_window.unfocusable = true
	root_window.transparent = true
	root_window.transparent_bg = true
	root_window.mouse_passthrough = true
	root_window.position = screen_rect.position
	root_window.size = screen_rect.size
	if not root_window.close_requested.is_connected(_on_root_close_requested):
		root_window.close_requested.connect(_on_root_close_requested)


func _on_root_close_requested() -> void:
	if _game_instance != null and _game_instance.has_method("_on_close_requested"):
		_game_instance.call("_on_close_requested")
		return
	get_tree().quit()


func _on_managed_window_close_requested(window_id: StringName) -> void:
	managed_window_close_requested.emit(window_id)


func _center_position_for_size(size: Vector2i) -> Vector2i:
	var screen_rect := _resolve_screen_rect()
	return screen_rect.position + Vector2i(
		int((screen_rect.size.x - size.x) * 0.5),
		int((screen_rect.size.y - size.y) * 0.5)
	)


func _resolve_screen_rect() -> Rect2i:
	var screen_index := DisplayServer.window_get_current_screen()
	return Rect2i(DisplayServer.screen_get_position(screen_index), DisplayServer.screen_get_size(screen_index))
