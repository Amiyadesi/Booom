extends SceneTree

const MENU_SCRIPT := "res://scripts/csharp/Game/Menu/Menu.cs"
const MENU_SCENE := "res://scenes/Game/Menu/menu.tscn"
const BOOT_STRAP_SCRIPT := "res://scripts/csharp/Game/BootStrap.cs"
const BOOT_STRAP_SCENE := "res://scenes/Game/boot_strap.tscn"
const BOOT_INTRO_SCENE := "res://scenes/Game/boot_intro.tscn"
const WINDOW_MANAGER_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/WindowManager.cs"
const WINDOW_MANAGER_SCENE := "res://scenes/Game/window_manager_shell.tscn"
const GAME_SCRIPT := "res://scripts/csharp/Game/Game.cs"
const GAME_SCENE := "res://scenes/Game/Game.tscn"
const STAGE1_SCRIPT := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE1_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"


func _init() -> void:
	var failures: Array[String] = []
	_test_menu_is_game_owned_monitor_hud(failures)
	_test_bootstrap_and_window_manager_menu_flag(failures)
	_test_game_menu_mode_contract(failures)
	_test_stage1_monitor_intro_contract(failures)

	if failures.is_empty():
		print("MONITOR_MENU_STAGE1_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_menu_is_game_owned_monitor_hud(failures: Array[String]) -> void:
	var menu_source := _read_text(MENU_SCRIPT)
	var menu_scene := _read_text(MENU_SCENE)
	_expect(ResourceLoader.exists(MENU_SCRIPT), failures, "Menu C# script should exist.")
	_expect(ResourceLoader.exists(MENU_SCENE), failures, "Menu scene should exist.")
	_expect(load(MENU_SCRIPT) != null, failures, "Menu C# script should load.")
	_expect(load(MENU_SCENE) != null, failures, "Menu scene should load.")
	_expect(menu_source.contains("start_requestedEventHandler"), failures, "Menu should expose a typed start_requested signal.")
	_expect(menu_source.contains("EmitSignal(SignalName.start_requested)"), failures, "Menu start button should emit start_requested.")
	_expect(menu_source.contains("play_start_fade"), failures, "Menu should expose play_start_fade.")
	_expect(not menu_source.contains("SceneManager"), failures, "Menu should not use SceneManager.")
	_expect(not menu_source.contains("transition_start"), failures, "Menu should not use SceneManager transitions.")
	_expect(not menu_source.contains("change_scene_to_packed"), failures, "Menu should not change scenes.")
	_expect(menu_scene.contains("MonitorOverlay"), failures, "Menu scene should include fixed screen-space monitor overlay nodes.")
	_expect(menu_scene.contains("BootFlash"), failures, "Menu scene should include an adjustable boot flash layer.")
	_expect(menu_scene.contains("ScanlineLayer"), failures, "Menu scene should include an adjustable scanline layer.")


func _test_bootstrap_and_window_manager_menu_flag(failures: Array[String]) -> void:
	var boot_source := _read_text(BOOT_STRAP_SCRIPT)
	var boot_scene := _read_text(BOOT_STRAP_SCENE)
	var window_source := _read_text(WINDOW_MANAGER_SCRIPT)
	var window_scene := _read_text(WINDOW_MANAGER_SCENE)
	_expect(boot_source.contains("start_with_menu"), failures, "BootStrap should pass a start_with_menu property.")
	_expect(boot_source.contains("!inGame") or boot_source.contains("not inGame"), failures, "BootStrap should start with menu only when not resuming.")
	_expect(boot_source.contains("RouteToWindowManager"), failures, "BootStrap should use one WindowManager routing helper for menu and resume.")
	_expect(ResourceLoader.exists(BOOT_STRAP_SCENE), failures, "BootStrap scene should exist.")
	_expect(ResourceLoader.exists(BOOT_INTRO_SCENE), failures, "Boot intro scene should exist as the subwindow-hosted opening animation.")
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCENE), failures, "WindowManager shell scene should exist.")
	_expect(boot_scene.contains("window_manager_shell.tscn"), failures, "BootStrap scene should route to the WindowManagerShell scene.")
	_expect(not boot_scene.contains("AnimationPlayer") and not boot_scene.contains("Made by Amiya_desi"), failures, "BootStrap should not render the opening animation in the root window.")
	_expect(boot_scene.contains("uid://dgrdkgn7pwoiv"), failures, "BootStrap scene should reference the real WindowManagerShell UID.")
	_expect(not boot_scene.contains("uid://bwmshell20260502"), failures, "BootStrap scene should not keep the stale placeholder WindowManagerShell UID.")
	_expect(window_scene.contains("uid://dgrdkgn7pwoiv"), failures, "WindowManagerShell should keep the UID referenced by BootStrap.")
	_expect(window_source.contains("public bool start_with_menu"), failures, "WindowManager should export start_with_menu.")
	_expect(window_source.contains("boot_intro_packed") and window_source.contains("boot_intro_finished"), failures, "WindowManager should host the boot intro in GameWindow before showing Game.")
	_expect(window_source.contains("_gameInstance.Set(\"start_with_menu\", start_with_menu)"), failures, "WindowManager should pass start_with_menu into Game before adding it.")
	_expect(window_source.contains("Mode = Window.ModeEnum.Windowed"), failures, "WindowManager should keep the menu-backed game window as a native windowed child.")
	_expect(window_source.contains("Borderless = false"), failures, "WindowManager should start the menu-backed game as a normal draggable child window.")
	_expect(window_source.contains("Unresizable = true"), failures, "WindowManager should prevent manual resizing of the initial game window.")
	_expect(window_source.contains("var initialSize = game_window_size"), failures, "WindowManager should use the base game size even for menu preview.")
	_expect(window_source.contains("_center_position_for_size(initialSize)"), failures, "WindowManager should initially center the menu-backed game window.")


func _test_game_menu_mode_contract(failures: Array[String]) -> void:
	var game_source := _read_text(GAME_SCRIPT)
	var game_scene := _read_text(GAME_SCENE)
	_expect(game_source.contains("public bool start_with_menu"), failures, "Game should export start_with_menu.")
	_expect(game_source.contains("begin_menu_start_sequence"), failures, "Game should expose begin_menu_start_sequence.")
	_expect(game_source.contains("enter_monitor_preview"), failures, "Game should ask Stage1 for monitor preview in menu mode.")
	_expect(game_source.contains("begin_menu_intro_sequence"), failures, "Game should ask Stage1 to begin the menu intro after UI fade.")
	_expect(game_source.contains("RevealInitialStageAfterCameraReadyAsync"), failures, "Game should keep the initial transition cover up until the first Stage1 camera has snapped.")
	_expect(game_source.contains("SetTransitionCoverAlpha(1.0") and game_source.contains("SetTransitionCoverAlpha(0.0"), failures, "Game should explicitly cover then reveal the first stage instead of tweening visible before camera setup.")
	_expect(game_source.count("enter_monitor_preview") == 1, failures, "Game should request Stage1 monitor preview through enter() only once; duplicate preview calls can skip the authored opening sweep.")
	_expect(game_source.contains("start_requested"), failures, "Game should connect Menu.start_requested.")
	_expect(game_source.contains("play_start_fade"), failures, "Game should await the menu HUD fade before starting the intro.")
	_expect(game_source.contains("recenter_base_window_immediate(BaseGameWindowSize)"), failures, "Game should snap the draggable menu window to its small centered rect before the intro starts, without a visible resize tween.")
	_expect(game_source.contains("if (!start_with_menu)") or game_source.contains("if (start_with_menu)"), failures, "Game should keep the initial menu preview out of the window-shrink path.")
	_expect(game_scene.contains("MonitorMenuLayer"), failures, "Game scene should contain a screen-space monitor menu CanvasLayer.")
	_expect(game_scene.contains("menu.tscn"), failures, "Game scene should instance the authored Menu scene.")
	_expect(game_scene.contains("visible = false"), failures, "Game scene should keep the monitor menu hidden unless start_with_menu is true.")


func _test_stage1_monitor_intro_contract(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE1_SCRIPT)
	var stage_scene := _read_text(STAGE1_SCENE)
	var dialogue_source := _read_text(STAGE1_DIALOGUE)
	_expect(stage_source.contains("enter_monitor_preview"), failures, "Stage1 should expose enter_monitor_preview.")
	_expect(stage_source.contains("begin_menu_intro_sequence"), failures, "Stage1 should expose begin_menu_intro_sequence.")
	_expect(stage_source.contains("HelpDialogueTitle"), failures, "Stage1 should name the help dialogue used during the slow sweep.")
	_expect(stage_source.contains("SlowIntroSweepSeconds"), failures, "Stage1 should separate the slow monitor sweep duration.")
	_expect(stage_source.contains("FastIntroSweepSeconds"), failures, "Stage1 should separate the fast push-in duration.")
	_expect(stage_source.contains("EmitSignal(SignalName.dialogue_requested, dialogue_resource, HelpDialogueTitle)"), failures, "Stage1 should emit help dialogue while the camera moves.")
	_expect(stage_source.contains("RequestHelpDialogueAndWaitAsync"), failures, "Stage1 should wait for the help dialogue before the fast push-in and start animation.")
	_expect(stage_source.contains("RunFirstEntrySequenceAsync") and stage_source.contains("await PlayMenuIntroSweepAsync();"), failures, "Stage1 first-entry intro should use the same slow help sweep plus fast push-in path as menu start.")
	_expect(stage_source.contains("PlayPlayerAnimationAndWaitAsync"), failures, "Stage1 should wait for the authored start animation with a bounded helper.")
	_expect(stage_source.contains("ForcePhantomCameraSnap(_introPathCamera") and stage_source.contains("ForcePhantomCameraSnap(_phantomCamera2D"), failures, "Stage1 should explicitly snap the PhantomCameraHost to the intended preview/intro pcam instead of tweening from the previous active camera.")
	_expect(stage_source.contains("ReleasePlayerAnimationPriority"), failures, "Stage1 should release INTRO animation priority after the intro lock.")
	_expect(stage_scene.contains("IntroHelpMarker"), failures, "Stage1 should expose an authored marker for the help trigger.")
	_expect(not stage_scene.contains("ForegroundDust"), failures, "Stage1 should not keep the generated foreground dust VFX.")
	_expect(not stage_scene.contains("ElectricFlicker2D"), failures, "Stage1 should not keep the generated electric flicker VFX.")
	_expect(dialogue_source.contains("~ help"), failures, "Stage1 dialogue should keep help.")
	_expect(dialogue_source.contains("~ start"), failures, "Stage1 dialogue should keep start.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
