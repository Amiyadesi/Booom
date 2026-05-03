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

	var level := LevelModule.new()
	level.mark_stage_intro_seen(1)
	var shell := shell_scene.instantiate()
	shell.set("game_packed", game_scene)
	root.add_child(shell)

	var game: Node = null
	var game_window: Window = null
	for _index in range(40):
		await process_frame
		game = shell.call("get_game_instance") as Node
		game_window = shell.call("get_window_by_id", &"game") as Window
		if game != null and game_window != null and game.get_node_or_null("GameCamera") != null:
			break

	_expect(game != null, failures, "WindowManager should instantiate Game inside the game subwindow.")
	_expect(game_window != null, failures, "WindowManager should register the game subwindow.")
	if game == null or game_window == null:
		shell.queue_free()
		await process_frame
		_finish(failures)
		return

	for _index in range(20):
		await process_frame
		await physics_frame

	var camera := game.get_node("GameCamera") as Camera2D
	var player := game.get_node("PlayerComponent") as Node2D
	_expect(camera.enabled, failures, "GameCamera should be enabled in the subwindow viewport.")
	_expect(game_window.get_camera_2d() == camera, failures, "The game subwindow viewport should use GameCamera as its active Camera2D.")
	_expect(int(game_window.get("canvas_item_default_texture_filter")) == 0, failures, "The game subwindow viewport should render pixel art with Nearest filtering.")
	var current_stage := game.get("current_stage") as Node
	var phantom_camera := current_stage.find_child("PhantomCamera2D", true, false) as Node
	_expect(phantom_camera != null and bool(phantom_camera.get("snap_to_pixel")), failures, "The active stage PhantomCamera2D should snap to pixels in the game subwindow.")
	if phantom_camera != null and phantom_camera.has_method("get_transform_output"):
		var pcam_transform := phantom_camera.call("get_transform_output") as Transform2D
		_expect(camera.global_position.distance_to(pcam_transform.origin) < 4.0, failures, "Stage entry should snap GameCamera onto the active PhantomCamera2D output inside the subwindow.")
	else:
		_expect(camera.global_position.distance_to(player.global_position) < 4.0, failures, "Stage entry should snap GameCamera onto the player when no PhantomCamera output is available.")
	await _test_phantom_camera_uses_game_subwindow_viewport_on_ready_and_resize(game_window, failures)

	shell.queue_free()
	await process_frame
	_finish(failures)


func _test_phantom_camera_uses_game_subwindow_viewport_on_ready_and_resize(game_window: Window, failures: Array[String]) -> void:
	if not Engine.has_singleton("PhantomCameraManager"):
		_expect(false, failures, "PhantomCameraManager singleton should be available.")
		return

	var manager := Engine.get_singleton("PhantomCameraManager")
	var initial_size := Vector2i(game_window.get_visible_rect().size)
	_expect(manager.get("screen_size") == initial_size, failures, "Game should initialize PhantomCameraManager.screen_size from the managed game subwindow viewport.")

	var wrong_size := Vector2i(1920, 1080)
	manager.set("screen_size", wrong_size)
	await process_frame
	await physics_frame
	_expect(manager.get("screen_size") == wrong_size, failures, "Game should update PhantomCameraManager.screen_size from window resize events instead of polling every frame.")

	game_window.size = Vector2i(960, 540)
	await process_frame
	await physics_frame

	var expected := Vector2i(game_window.get_visible_rect().size)
	_expect(expected == Vector2i(960, 540), failures, "Test setup should resize the managed game subwindow viewport.")
	_expect(manager.get("screen_size") == expected, failures, "Game should update PhantomCameraManager.screen_size when the managed game subwindow viewport resizes.")


func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("GAME_SUBWINDOW_CAMERA_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
