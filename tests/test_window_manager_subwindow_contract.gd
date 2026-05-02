extends SceneTree

const WINDOW_MANAGER_SCRIPT := "res://scenes/CoreOrgan/Window/window_manager.gd"
const MANAGED_WINDOW_CONTROLLER_SCRIPT := "res://scenes/CoreOrgan/Window/managed_window_controller.gd"
const WINDOW_MANAGER_SCENE := "res://scenes/Game/window_manager_shell.tscn"
const MENU_SCRIPT := "res://scenes/Game/Menu/menu.gd"
const MENU_SCENE := "res://scenes/Game/Menu/menu.tscn"
const BOOT_STRAP_SCRIPT := "res://scenes/Game/boot_strap.gd"
const BOOT_STRAP_SCENE := "res://scenes/Game/boot_strap.tscn"
const GAME_SCRIPT := "res://scenes/Game/game.gd"
const GAME_SCENE := "res://scenes/Game/Game.tscn"
const WINDOW_BOUNDS_MANAGER_SCRIPT := "res://scenes/CoreOrgan/Window/window_bounds_manager.gd"
const FINAL_BOSS_SCRIPT := "res://scenes/EntityOrgan/FinalBoss/final_boss.gd"
const FINAL_BOSS_SCENE := "res://scenes/EntityOrgan/FinalBoss/final_boss.tscn"
const FINAL_BOSS_PHASE_UI_SCRIPT := "res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_ui.gd"
const FINAL_BOSS_PHASE_WINDOW_SCRIPT := "res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_window.gd"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_resources(failures)
	_test_menu_and_bootstrap_route_to_window_manager(failures)
	_test_window_manager_contract(failures)
	_test_window_bounds_manager_window_id_contract(failures)
	_test_final_boss_window_contract(failures)
	_test_project_settings_contract(failures)

	if failures.is_empty():
		print("WINDOW_MANAGER_SUBWINDOW_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_resources(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCRIPT), failures, "WindowManager script should exist.")
	_expect(ResourceLoader.exists(MANAGED_WINDOW_CONTROLLER_SCRIPT), failures, "ManagedWindowController script should exist.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCENE), failures, "WindowManager shell scene should exist.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCRIPT) and load(WINDOW_MANAGER_SCRIPT) != null, failures, "WindowManager script should load.")
	_expect(ResourceLoader.exists(MANAGED_WINDOW_CONTROLLER_SCRIPT) and load(MANAGED_WINDOW_CONTROLLER_SCRIPT) != null, failures, "ManagedWindowController script should load.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCENE) and load(WINDOW_MANAGER_SCENE) != null, failures, "WindowManager shell scene should load.")


func _test_menu_and_bootstrap_route_to_window_manager(failures: Array[String]) -> void:
	var menu_source := _read_text(MENU_SCRIPT)
	var menu_scene := _read_text(MENU_SCENE)
	var boot_source := _read_text(BOOT_STRAP_SCRIPT)
	var boot_scene := _read_text(BOOT_STRAP_SCENE)

	_expect(menu_source.contains("window_manager_packed"), failures, "Menu should export a WindowManager shell scene.")
	_expect(menu_source.contains("change_scene_to_packed(window_manager_packed"), failures, "Menu start should route to the WindowManager shell.")
	_expect(menu_source.contains("{\"game_packed\": game_packed}"), failures, "Menu should pass Game.tscn into the WindowManager shell.")
	_expect(menu_scene.contains("window_manager_packed"), failures, "Menu scene should assign the WindowManager shell resource.")
	_expect(boot_source.contains("window_manager_packed"), failures, "BootStrap should export the WindowManager shell for resume.")
	_expect(boot_source.contains("change_scene_to_packed(window_manager_packed"), failures, "BootStrap resume should route to the WindowManager shell.")
	_expect(boot_scene.contains("window_manager_packed"), failures, "BootStrap scene should assign the WindowManager shell resource.")


func _test_window_manager_contract(failures: Array[String]) -> void:
	var source := _read_text(WINDOW_MANAGER_SCRIPT)
	var controller_source := _read_text(MANAGED_WINDOW_CONTROLLER_SCRIPT)
	var scene_source := _read_text(WINDOW_MANAGER_SCENE)

	_expect(source.contains("class_name WindowManager"), failures, "WindowManager should expose a class_name.")
	_expect(source.contains("GROUP_NAME"), failures, "WindowManager should publish a group name for lookups.")
	_expect(source.contains("GAME_WINDOW_ID"), failures, "WindowManager should use a stable game window id.")
	_expect(source.contains("mouse_passthrough = true"), failures, "WindowManager should make the root overlay mouse-pass-through after game start.")
	_expect(source.contains("transparent_bg = true"), failures, "WindowManager should make the root viewport transparent after game start.")
	_expect(source.contains("register_window"), failures, "WindowManager should register managed windows by id.")
	_expect(source.contains("get_window_by_id"), failures, "WindowManager should expose windows by id.")
	_expect(source.contains("get_controller_by_id"), failures, "WindowManager should expose controllers by id.")
	_expect(source.contains("Window.new()"), failures, "WindowManager should create the game subwindow as a Window node.")
	_expect(source.contains("close_requested"), failures, "WindowManager should wire native window close requests.")
	_expect(source.contains("instantiate_game_window"), failures, "WindowManager should have a focused game-window creation path.")
	_expect(controller_source.contains("class_name ManagedWindowController"), failures, "ManagedWindowController should expose a class_name.")
	_expect(controller_source.contains("animate_rect"), failures, "ManagedWindowController should animate window rects.")
	_expect(controller_source.contains("shake"), failures, "ManagedWindowController should expose a window shake helper.")
	_expect(controller_source.contains("restore_base_rect"), failures, "ManagedWindowController should restore the authored base rect.")
	_expect(scene_source.contains("WindowManager"), failures, "WindowManager shell scene should attach the WindowManager script.")


func _test_window_bounds_manager_window_id_contract(failures: Array[String]) -> void:
	var source := _read_text(WINDOW_BOUNDS_MANAGER_SCRIPT)
	var game_scene := _read_text(GAME_SCENE)
	var game_source := _read_text(GAME_SCRIPT)

	_expect(source.contains("window_id"), failures, "WindowBoundsManager should expose a window_id.")
	_expect(source.contains("get_window_by_id"), failures, "WindowBoundsManager should resolve managed windows through WindowManager.")
	_expect(source.contains("get_controller_by_id"), failures, "WindowBoundsManager should use ManagedWindowController when available.")
	_expect(source.contains("shift_window"), failures, "WindowBoundsManager should expose relative window shifting for Boss attacks.")
	_expect(source.contains("restore_base_window"), failures, "WindowBoundsManager should expose a base-window restore helper.")
	_expect(game_scene.contains("window_id = &\"game\""), failures, "Game scene WindowBoundsManager should target the managed game window.")
	_expect(game_source.contains("is_running_in_managed_window"), failures, "Game should detect managed-window mode.")
	_expect(game_source.contains("capture_base_window"), failures, "Game should capture the managed subwindow base rect.")


func _test_project_settings_contract(failures: Array[String]) -> void:
	var source := _read_text("res://project.godot")
	_expect(source.contains("window/subwindows/embed_subwindows=false"), failures, "Project should disable embedded subwindows for native Window nodes.")
	_expect(source.contains("window/per_pixel_transparency/allowed=true"), failures, "Project should allow per-pixel transparency for the overlay.")
	_expect(source.contains("transparent_background=true"), failures, "Project should allow transparent viewport backgrounds.")


func _test_final_boss_window_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(FINAL_BOSS_SCRIPT), failures, "FinalBoss script should exist.")
	_expect(ResourceLoader.exists(FINAL_BOSS_SCENE), failures, "FinalBoss scene should exist.")
	_expect(ResourceLoader.exists(FINAL_BOSS_SCRIPT) and load(FINAL_BOSS_SCRIPT) != null, failures, "FinalBoss script should load.")
	_expect(ResourceLoader.exists(FINAL_BOSS_SCENE) and load(FINAL_BOSS_SCENE) != null, failures, "FinalBoss scene should load.")

	var source := _read_text(FINAL_BOSS_SCRIPT)
	var ui_phase_source := _read_text(FINAL_BOSS_PHASE_UI_SCRIPT)
	var window_phase_source := _read_text(FINAL_BOSS_PHASE_WINDOW_SCRIPT)
	_expect(source.contains("window_id"), failures, "FinalBoss should target a managed window id.")
	_expect(source.contains("show_multi_window_teaser"), failures, "FinalBoss should expose the multi-window ending teaser.")
	_expect(source.contains("crush_window"), failures, "FinalBoss should expose a window crush attack.")
	_expect(source.contains("restore_window"), failures, "FinalBoss should expose a window restore helper.")
	_expect(source.contains("get_controller_by_id"), failures, "FinalBoss should use ManagedWindowController for generic window performance.")
	_expect(source.contains("begin_temporary_edges"), failures, "FinalBoss should use WindowBoundsManager edge effects for crush attacks.")
	_expect(source.contains("restore_base_window"), failures, "FinalBoss should restore WindowBoundsManager authored bounds after attacks.")
	_expect(ui_phase_source.contains("perform_ui_deception"), failures, "FinalBoss UI phase should trigger fake UI/window tells.")
	_expect(window_phase_source.contains("perform_window_crush"), failures, "FinalBoss window phase should trigger window crush attacks.")
	_expect(window_phase_source.contains("perform_window_shift"), failures, "FinalBoss window phase should trigger window shift attacks.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
