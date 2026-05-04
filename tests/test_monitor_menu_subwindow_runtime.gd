extends SceneTree

const SHELL_SCENE_PATH := "res://scenes/Game/window_manager_shell.tscn"
const GAME_SCENE_PATH := "res://scenes/Game/Game.tscn"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	var shell_scene := load(SHELL_SCENE_PATH) as PackedScene
	var game_scene := load(GAME_SCENE_PATH) as PackedScene
	_expect(shell_scene != null, failures, "Window manager shell should load.")
	_expect(game_scene != null, failures, "Game scene should load.")
	if shell_scene == null or game_scene == null:
		_finish(failures)
		return

	var shell := shell_scene.instantiate()
	shell.set("game_packed", game_scene)
	shell.set("start_with_menu", true)
	root.add_child(shell)

	var game: Node = null
	var game_window: Window = null
	for _index in range(60):
		await process_frame
		game = shell.call("get_game_instance") as Node
		game_window = shell.call("get_window_by_id", &"game") as Window
		if game != null and game_window != null:
			break

	_expect(game != null, failures, "WindowManager should instantiate Game for the monitor menu.")
	_expect(game_window != null, failures, "Monitor menu should live inside the managed game subwindow.")
	if game == null or game_window == null:
		shell.queue_free()
		await process_frame
		_finish(failures)
		return

	var monitor_layer := game.get_node_or_null("MonitorMenuLayer") as CanvasLayer
	_expect(monitor_layer != null and monitor_layer.visible, failures, "Game should show the monitor menu layer inside the game subwindow.")
	if monitor_layer != null:
		_expect(monitor_layer.get_window() == game_window, failures, "The monitor menu HUD should render in the managed game subwindow, not the root overlay.")
	_expect(game_window.mode == Window.MODE_WINDOWED, failures, "The monitor menu subwindow should stay Windowed.")
	_expect(not game_window.borderless, failures, "The monitor menu subwindow should start as a normal draggable game window.")
	_expect(game_window.unresizable, failures, "The initial game subwindow should block manual resizing.")
	_expect(game_window.size == Vector2i(1280, 720), failures, "The monitor menu should start at the base game size instead of screen-cover size.")
	_expect(game_window != root.get_window(), failures, "The monitor menu should not be rendered in the root window.")

	var bounds := game.get_node_or_null("WindowBoundsManager")
	if bounds != null:
		bounds.set("animation_duration", 0.0)
	var expected_center := _center_position(game_window.size)
	game_window.position = expected_center + Vector2i(91, 53)
	var menu := game.get_node_or_null("MonitorMenuLayer/Menu")
	if menu != null:
		menu.set("start_fade_seconds", 0.05)
	game.call("begin_menu_start_sequence")

	for _index in range(30):
		await process_frame
		await physics_frame

	_expect(game_window.mode == Window.MODE_WINDOWED, failures, "Starting from the monitor menu should keep the game as a native subwindow.")
	_expect(not game_window.borderless, failures, "Starting the game should restore a normal bordered game subwindow.")
	_expect(game_window.size == Vector2i(1280, 720), failures, "Starting the game should keep the base game window size.")
	_expect(game_window.position == expected_center, failures, "Starting the game should recenter the dragged menu subwindow before the intro.")

	shell.queue_free()
	await process_frame
	_finish(failures)


func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("MONITOR_MENU_SUBWINDOW_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)


func _center_position(size: Vector2i) -> Vector2i:
	var screen_index := DisplayServer.window_get_current_screen()
	var screen_position := DisplayServer.screen_get_position(screen_index)
	var screen_size := DisplayServer.screen_get_size(screen_index)
	return screen_position + Vector2i(
		int((screen_size.x - size.x) * 0.5),
		int((screen_size.y - size.y) * 0.5)
	)
