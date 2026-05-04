extends SceneTree

const WINDOW_MANAGER_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/WindowManager.cs"
const MANAGED_WINDOW_CONTROLLER_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/ManagedWindowController.cs"
const CLICK_THROUGH_API_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/GlobalClickThroughApi.cs"
const MAIN_OVERLAY_CLICK_THROUGH_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/MainOverlayClickThrough.cs"
const WINDOW_MANAGER_SCENE := "res://scenes/Game/window_manager_shell.tscn"
const MENU_SCRIPT := "res://scripts/csharp/Game/Menu/Menu.cs"
const MENU_SCENE := "res://scenes/Game/Menu/menu.tscn"
const BOOT_STRAP_SCRIPT := "res://scripts/csharp/Game/BootStrap.cs"
const BOOT_STRAP_SCENE := "res://scenes/Game/boot_strap.tscn"
const GAME_SCRIPT := "res://scripts/csharp/Game/Game.cs"
const GAME_SCENE := "res://scenes/Game/Game.tscn"
const SCENE_MANAGER_SCRIPT := "res://addons/scene_manager/autoload/scene_manager.gd"
const WINDOW_BOUNDS_MANAGER_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/WindowBoundsManager.cs"
const FINAL_BOSS_SCRIPT := "res://scripts/csharp/EntityOrgan/FinalBoss/FinalBoss.cs"
const FINAL_BOSS_SCENE := "res://scenes/EntityOrgan/FinalBoss/final_boss.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_resources(failures)
	_test_menu_and_bootstrap_route_to_window_manager(failures)
	_test_clickthrough_contract(failures)
	_test_window_manager_contract(failures)
	_test_scene_manager_target_window_transition_contract(failures)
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
	_expect(ResourceLoader.exists(CLICK_THROUGH_API_SCRIPT), failures, "GlobalClickThroughApi script should exist.")
	_expect(ResourceLoader.exists(MAIN_OVERLAY_CLICK_THROUGH_SCRIPT), failures, "MainOverlayClickThrough script should exist.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCENE), failures, "WindowManager shell scene should exist.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCRIPT) and load(WINDOW_MANAGER_SCRIPT) != null, failures, "WindowManager script should load.")
	_expect(ResourceLoader.exists(MANAGED_WINDOW_CONTROLLER_SCRIPT) and load(MANAGED_WINDOW_CONTROLLER_SCRIPT) != null, failures, "ManagedWindowController script should load.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCENE) and load(WINDOW_MANAGER_SCENE) != null, failures, "WindowManager shell scene should load.")
	_expect(ResourceLoader.exists(SCENE_MANAGER_SCRIPT), failures, "SceneManager script should exist.")


func _test_menu_and_bootstrap_route_to_window_manager(failures: Array[String]) -> void:
	var menu_source := _read_text(MENU_SCRIPT)
	var menu_scene := _read_text(MENU_SCENE)
	var boot_source := _read_text(BOOT_STRAP_SCRIPT)
	var boot_scene := _read_text(BOOT_STRAP_SCENE)

	_expect(menu_source.contains("start_requested"), failures, "Menu should emit start_requested instead of owning scene transitions.")
	_expect(menu_source.contains("play_start_fade"), failures, "Menu should expose a start fade for the Game-owned monitor HUD.")
	_expect(not menu_source.contains("SceneManager"), failures, "Menu should not call SceneManager now that it lives inside Game.")
	_expect(not menu_source.contains("transition_start"), failures, "Menu should not start full-screen SceneManager transitions.")
	_expect(not menu_source.contains("change_scene_to_packed"), failures, "Menu should not change scenes directly.")
	_expect(not menu_scene.contains("window_manager_packed"), failures, "Menu scene should not carry the WindowManager shell resource.")
	_expect(boot_source.contains("window_manager_packed"), failures, "BootStrap should export the WindowManager shell for resume.")
	_expect(boot_source.contains("start_with_menu"), failures, "BootStrap should pass start_with_menu into WindowManager for menu and resume paths.")
	_expect(boot_source.contains("change_scene_to_packed"), failures, "BootStrap should still route to the WindowManager shell.")
	_expect(boot_scene.contains("window_manager_packed"), failures, "BootStrap scene should assign the WindowManager shell resource.")


func _test_clickthrough_contract(failures: Array[String]) -> void:
	var api_source := _read_text(CLICK_THROUGH_API_SCRIPT)
	var overlay_source := _read_text(MAIN_OVERLAY_CLICK_THROUGH_SCRIPT)
	_expect(api_source.contains("user32.dll"), failures, "Click-through API should use the Windows user32 API.")
	_expect(api_source.contains("WS_EX_LAYERED"), failures, "Click-through API should keep the main overlay layered.")
	_expect(api_source.contains("WS_EX_TRANSPARENT"), failures, "Click-through API should enable true mouse pass-through.")
	_expect(api_source.contains("SetClickThrough"), failures, "Click-through API should expose SetClickThrough.")
	_expect(api_source.contains("WindowGetNativeHandle"), failures, "Click-through API should target the Godot root window handle instead of guessing arbitrary windows.")
	_expect(api_source.contains("OperatingSystem.IsWindows"), failures, "Click-through API should gracefully no-op off Windows.")
	_expect(overlay_source.contains("EnableOverlayClickThrough"), failures, "Overlay helper should expose an enable path.")
	_expect(overlay_source.contains("DisableOverlayClickThrough"), failures, "Overlay helper should expose a disable path.")
	_expect(overlay_source.contains("GlobalClickThroughApi"), failures, "Overlay helper should delegate to the WinAPI wrapper.")


func _test_window_manager_contract(failures: Array[String]) -> void:
	var source := _read_text(WINDOW_MANAGER_SCRIPT)
	var controller_source := _read_text(MANAGED_WINDOW_CONTROLLER_SCRIPT)
	var scene_source := _read_text(WINDOW_MANAGER_SCENE)

	_expect(source.contains("partial class WindowManager"), failures, "WindowManager should be implemented in C#.")
	_expect(source.contains("GROUP_NAME"), failures, "WindowManager should publish a group name for lookups.")
	_expect(source.contains("GAME_WINDOW_ID"), failures, "WindowManager should use a stable game window id.")
	_expect(source.contains("EnableOverlayClickThrough"), failures, "WindowManager should enable true click-through on the root overlay.")
	_expect(source.contains("TransparentBg = true"), failures, "WindowManager should make the root viewport transparent after game start.")
	_expect(source.contains("register_window"), failures, "WindowManager should register managed windows by id.")
	_expect(source.contains("get_window_by_id"), failures, "WindowManager should expose windows by id.")
	_expect(source.contains("get_controller_by_id"), failures, "WindowManager should expose controllers by id.")
	_expect(source.contains("new Window"), failures, "WindowManager should create the game subwindow as a Window node.")
	_expect(source.contains("Unresizable = true"), failures, "WindowManager should prevent manual resizing of the managed game window.")
	_expect(source.contains("canvas_item_default_texture_filter"), failures, "WindowManager should force managed subwindow viewports to Nearest texture filtering.")
	_expect(source.contains("CloseRequested"), failures, "WindowManager should wire native window close requests.")
	_expect(source.contains("instantiate_game_window"), failures, "WindowManager should have a focused game-window creation path.")
	_expect(source.contains("CreateObservationWindow"), failures, "WindowManager should create native observation windows.")
	_expect(source.contains("World2D = gameWindow.World2D"), failures, "Observation windows should share the game window World2D.")
	_expect(source.contains("Camera2D"), failures, "Observation windows should use their own Camera2D.")
	_expect(controller_source.contains("partial class ManagedWindowController"), failures, "ManagedWindowController should be implemented in C#.")
	_expect(controller_source.contains("animate_rect"), failures, "ManagedWindowController should animate window rects.")
	_expect(controller_source.contains("shake"), failures, "ManagedWindowController should expose a window shake helper.")
	_expect(controller_source.contains("restore_base_rect"), failures, "ManagedWindowController should restore the authored base rect.")
	_expect(scene_source.contains("WindowManager"), failures, "WindowManager shell scene should attach the WindowManager script.")


func _test_scene_manager_target_window_transition_contract(failures: Array[String]) -> void:
	var scene_manager_source := _read_text(SCENE_MANAGER_SCRIPT)
	var game_source := _read_text(GAME_SCRIPT)

	_expect(scene_manager_source.contains("target_window: Window"), failures, "SceneManager transition API should accept a target Window.")
	_expect(scene_manager_source.contains("_get_transition_canvas_item"), failures, "SceneManager should resolve a per-window transition canvas item.")
	_expect(scene_manager_source.contains("target_window.add_child"), failures, "SceneManager should attach target transitions inside the requested window.")
	_expect(scene_manager_source.contains("_window_transition_items"), failures, "SceneManager should keep separate transition overlays per game window.")
	_expect(game_source.contains("transition_start\", transition, reverse, GetWindow()"), failures, "Game stage transitions should target the current game subwindow instead of the root overlay.")


func _test_window_bounds_manager_window_id_contract(failures: Array[String]) -> void:
	var source := _read_text(WINDOW_BOUNDS_MANAGER_SCRIPT)
	var game_scene := _read_text(GAME_SCENE)
	var game_source := _read_text(GAME_SCRIPT)

	_expect(source.contains("partial class WindowBoundsManager"), failures, "WindowBoundsManager should be implemented in C#.")
	_expect(source.contains("window_id"), failures, "WindowBoundsManager should expose a window_id.")
	_expect(source.contains("get_window_by_id"), failures, "WindowBoundsManager should resolve managed windows through WindowManager.")
	_expect(source.contains("get_controller_by_id"), failures, "WindowBoundsManager should use ManagedWindowController when available.")
	_expect(source.contains("shift_window"), failures, "WindowBoundsManager should expose relative window shifting for Boss attacks.")
	_expect(source.contains("restore_base_window"), failures, "WindowBoundsManager should expose a base-window restore helper.")
	_expect(source.contains("recenter_base_window"), failures, "WindowBoundsManager should expose a start-game recenter helper for dragged menu windows.")
	_expect(game_scene.contains("window_id = &\"game\""), failures, "Game scene WindowBoundsManager should target the managed game window.")
	_expect(game_source.contains("is_running_in_managed_window"), failures, "Game should detect managed-window mode.")
	_expect(game_source.contains("capture_base_window"), failures, "Game should capture the managed subwindow base rect.")
	_expect(game_source.contains("recenter_base_window(BaseGameWindowSize)"), failures, "Game should recenter the managed menu window when starting play.")
	_expect(game_source.contains("SnapCameraToPlayerAsync"), failures, "Game should await the camera snap helper after stage entry.")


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
	_expect(source.contains("partial class FinalBoss"), failures, "FinalBoss should be implemented in C#.")
	_expect(source.contains("window_id"), failures, "FinalBoss should target a managed window id.")
	_expect(source.contains("show_multi_window_teaser"), failures, "FinalBoss should expose the multi-window ending teaser.")
	_expect(source.contains("crush_window"), failures, "FinalBoss should expose a window crush attack.")
	_expect(source.contains("restore_window"), failures, "FinalBoss should expose a window restore helper.")
	_expect(source.contains("get_controller_by_id"), failures, "FinalBoss should use ManagedWindowController for generic window performance.")
	_expect(source.contains("begin_temporary_edges"), failures, "FinalBoss should use WindowBoundsManager edge effects for crush attacks.")
	_expect(source.contains("restore_base_window"), failures, "FinalBoss should restore WindowBoundsManager authored bounds after attacks.")
	_expect(source.contains("perform_ui_deception"), failures, "FinalBoss UI phase should trigger fake UI/window tells.")
	_expect(source.contains("perform_window_crush"), failures, "FinalBoss window phase should trigger window crush attacks.")
	_expect(source.contains("perform_window_shift"), failures, "FinalBoss window phase should trigger window shift attacks.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
