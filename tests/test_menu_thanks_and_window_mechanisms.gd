extends SceneTree

const SETTING_SCREEN_SCRIPT := "res://scenes/Game/Menu/setting_screen.gd"
const SETTING_SCREEN_SCENE := "res://scenes/Game/Menu/setting_screen.tscn"
const MENU_SCRIPT := "res://scripts/csharp/Game/Menu/Menu.cs"
const THANK_SCREEN_SCENE := "res://scenes/Game/Menu/thank_screen.tscn"
const BUTTON_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/MechanismButton2D.cs"
const BUTTON_SCENE := "res://scenes/StageOrgan/Interactables/mechanism_button_2d.tscn"
const WINDOW_MANAGER_SCRIPT := "res://scripts/csharp/CoreOrgan/Window/WindowBoundsManager.cs"
const WINDOW_BUTTON_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/WindowResizeButton2D.cs"
const WINDOW_BUTTON_SCENE := "res://scenes/StageOrgan/Interactables/window_resize_button_2d.tscn"
const EYE_STATE_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/EyeObservedState.cs"
const EYE_STATE_SCENE := "res://scenes/StageOrgan/Interactables/eye_observed_state.tscn"
const EYE_PLATFORM_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/EyeTeleportPlatform.cs"
const EYE_PLATFORM_SCENE := "res://scenes/StageOrgan/Interactables/eye_teleport_platform.tscn"
const EYE_POINT_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/EyeTeleportPoint.cs"
const EYE_POINT_SCENE := "res://scenes/StageOrgan/Interactables/eye_teleport_point.tscn"
const LEVEL_MODULE_SCRIPT := "res://addons/enhance_save_system/Modules/level_module.gd"
const GAME_SCRIPT := "res://scripts/csharp/Game/Game.cs"
const GAME_SCENE := "res://scenes/Game/Game.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_settings_thanks_contract(failures)
	_test_thank_screen_layout_contract(failures)
	await _test_settings_thanks_runtime(failures)
	await _test_button_runtime(failures)
	_test_level_module_window_edges(failures)
	await _test_window_manager_timeline_and_tween_contract(failures)
	_test_window_resize_button_contract(failures)
	await _test_eye_observed_state_contract(failures)

	if failures.is_empty():
		print("MENU_THANKS_AND_WINDOW_MECHANISMS_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_settings_thanks_contract(failures: Array[String]) -> void:
	var setting_source := _read_text(SETTING_SCREEN_SCRIPT)
	var setting_scene := _read_text(SETTING_SCREEN_SCENE)
	var menu_source := _read_text(MENU_SCRIPT)

	_expect(setting_scene.contains("ThanksButton"), failures, "SettingScreen scene should contain a fixed ThanksButton node.")
	_expect(setting_source.contains("signal thanks_requested"), failures, "SettingScreen should emit a thanks_requested signal instead of knowing the menu tree.")
	_expect(setting_source.contains("@onready var thanks_button"), failures, "SettingScreen should keep an authored ThanksButton reference.")
	_expect(setting_source.contains("thanks_button.visible = is_in_menu_flag"), failures, "ThanksButton should only be visible for the menu entrypoint.")
	_expect(setting_source.contains("thanks_requested.emit()"), failures, "ThanksButton should request the menu to open ThankScreen.")
	_expect(menu_source.contains("thanks_requested"), failures, "Menu should connect SettingScreen.thanks_requested.")
	_expect(menu_source.contains("open_modal"), failures, "Menu should open ThankScreen after the settings thanks request.")


func _test_thank_screen_layout_contract(failures: Array[String]) -> void:
	var source := _read_text(THANK_SCREEN_SCENE)
	_expect(source.contains("RichTextLabel"), failures, "ThankScreen should include a lower RichTextLabel.")
	_expect(source.contains("HSeparator"), failures, "ThankScreen should include a separator between thanks and credits.")
	_expect(source.contains("Amiya_desi"), failures, "ThankScreen credits should mention Amiya_desi.")
	_expect(source.contains("WindowUiScaler"), failures, "ThankScreen should keep its WindowUiScaler.")


func _test_settings_thanks_runtime(failures: Array[String]) -> void:
	var packed := load(SETTING_SCREEN_SCENE) as PackedScene
	_expect(packed != null, failures, "SettingScreen scene should load.")
	if packed == null:
		return

	var menu_setting := packed.instantiate() as SettingScreen
	menu_setting.is_in_menu_flag = true
	root.add_child(menu_setting)
	await process_frame
	var menu_thanks := menu_setting.get_node("%ThanksButton") as Button
	_expect(menu_thanks.visible, failures, "Menu SettingScreen should show ThanksButton.")
	_expect(not menu_thanks.disabled, failures, "Menu SettingScreen ThanksButton should be clickable.")

	var game_setting := packed.instantiate() as SettingScreen
	game_setting.is_in_menu_flag = false
	root.add_child(game_setting)
	await process_frame
	var game_thanks := game_setting.get_node("%ThanksButton") as Button
	_expect(not game_thanks.visible, failures, "Game SettingScreen should hide ThanksButton.")
	_expect(game_thanks.disabled, failures, "Game SettingScreen ThanksButton should be disabled.")

	menu_setting.queue_free()
	game_setting.queue_free()


func _test_button_runtime(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(BUTTON_SCRIPT), failures, "MechanismButton2D script should exist.")
	_expect(ResourceLoader.exists(BUTTON_SCENE), failures, "MechanismButton2D scene should exist for editor placement.")
	if not ResourceLoader.exists(BUTTON_SCRIPT) or not ResourceLoader.exists(BUTTON_SCENE):
		return

	var player := PlayerComponent.new()
	var packed := load(BUTTON_SCENE) as PackedScene

	var one_shot := packed.instantiate()
	one_shot.set("trigger_mode", 0)
	root.add_child(one_shot)
	await process_frame
	var one_shot_triggers := [0]
	var one_shot_releases := [0]
	one_shot.connect("triggered", func(_button, _count) -> void:
		one_shot_triggers[0] += 1
	)
	one_shot.connect("released", func(_button) -> void:
		one_shot_releases[0] += 1
	)
	one_shot.call("_on_body_entered", player)
	one_shot.call("_on_body_exited", player)
	one_shot.call("_on_body_entered", player)
	one_shot.call("_on_body_exited", player)
	_expect(one_shot_triggers[0] == 1, failures, "One-shot button should only emit triggered once.")
	_expect(one_shot_releases[0] == 2, failures, "One-shot button should still release when the player leaves its area.")

	var repeatable := packed.instantiate()
	repeatable.set("trigger_mode", 1)
	root.add_child(repeatable)
	await process_frame
	var repeatable_triggers := [0]
	repeatable.connect("triggered", func(_button, _count) -> void:
		repeatable_triggers[0] += 1
	)
	repeatable.call("_on_body_entered", player)
	repeatable.call("_on_body_exited", player)
	repeatable.call("_on_body_entered", player)
	_expect(repeatable_triggers[0] == 2, failures, "Repeatable button should emit triggered on each fresh press.")

	var timed := packed.instantiate()
	timed.set("trigger_mode", 1)
	timed.set("activation_mode", 2)
	timed.set("activation_seconds", 0.12)
	root.add_child(timed)
	await process_frame
	var timed_activation_events := [0]
	timed.connect("activation_started", func(_button, _count) -> void:
		timed_activation_events[0] += 1
	)
	timed.connect("activation_refreshed", func(_button, _count) -> void:
		timed_activation_events[0] += 1
	)
	timed.call("_on_body_entered", player)
	timed.call("_on_body_exited", player)
	await create_timer(0.06).timeout
	timed.call("_on_body_entered", player)
	timed.call("_on_body_exited", player)
	await create_timer(0.08).timeout
	_expect(bool(timed.call("is_active")), failures, "Timed button activation should still be active after a fresh press refreshes its timer.")
	await create_timer(0.08).timeout
	_expect(not bool(timed.call("is_active")), failures, "Timed button activation should end after the refreshed timer expires.")
	_expect(timed_activation_events[0] == 2, failures, "Timed button should start once and refresh once when pressed again before timeout.")

	one_shot.queue_free()
	repeatable.queue_free()
	timed.queue_free()
	player.free()


func _test_level_module_window_edges(failures: Array[String]) -> void:
	var source := _read_text(LEVEL_MODULE_SCRIPT)
	_expect(source.contains("set_stage_window_edges"), failures, "LevelModule should expose set_stage_window_edges().")
	_expect(source.contains("get_stage_window_edges"), failures, "LevelModule should expose get_stage_window_edges().")
	if not source.contains("set_stage_window_edges") or not source.contains("get_stage_window_edges"):
		return

	var level := LevelModule.new()
	level.call("set_stage_window_edges", 1, {"left": 12, "top": 0, "right": 4, "bottom": -2})
	var collected := level.collect_data()
	var loaded := LevelModule.new()
	loaded.apply_data(collected)
	var edges: Dictionary = loaded.call("get_stage_window_edges", 1)
	_expect(int(edges.get("left", 0)) == 12, failures, "LevelModule should persist the left window edge delta.")
	_expect(int(edges.get("right", 0)) == 4, failures, "LevelModule should persist the right window edge delta.")
	_expect(int(edges.get("bottom", 0)) == -2, failures, "LevelModule should persist the bottom window edge delta.")


func _test_window_manager_timeline_and_tween_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(WINDOW_MANAGER_SCRIPT), failures, "WindowBoundsManager script should exist.")
	_expect(_read_text(GAME_SCENE).contains("WindowBoundsManager"), failures, "Game scene should contain a WindowBoundsManager node.")
	_expect(_read_text(GAME_SCRIPT).contains("recenter_base_window"), failures, "Game should recenter the menu-entry window into its base size.")
	if not ResourceLoader.exists(WINDOW_MANAGER_SCRIPT):
		return

	var level := LevelModule.new()
	level.current_level_id = 1
	var manager := Node.new()
	manager.set_script(load(WINDOW_MANAGER_SCRIPT))
	root.add_child(manager)
	await process_frame
	manager.set("animation_duration", 0.5)
	manager.call("capture_base_window", Vector2i(100, 100), Vector2i(1280, 720))
	manager.call("set_level_id", 1)
	root.position = Vector2i(100, 100)
	root.size = Vector2i(1280, 720)

	var temporary_token: int = manager.call("begin_temporary_edges", {"left": 10, "right": 20})
	manager.call("apply_timed_edges", {"top": 5}, 0.05)
	manager.call("apply_permanent_edges", {"bottom": -10}, &"test_permanent_bottom")

	var target_rect := manager.call("get_target_rect") as Rect2i
	_expect(target_rect.position == Vector2i(90, 95), failures, "Window edge deltas should expand left/top by moving the window origin outward.")
	_expect(target_rect.size == Vector2i(1310, 715), failures, "Window edge deltas should sum permanent, temporary, and timed size changes.")
	_expect(bool(manager.call("is_animating")), failures, "WindowBoundsManager should animate target changes with an active Tween.")

	await create_timer(0.08).timeout
	target_rect = manager.call("get_target_rect") as Rect2i
	_expect(target_rect.position == Vector2i(90, 100), failures, "Timed window edge effects should expire without removing temporary effects.")
	_expect(target_rect.size == Vector2i(1310, 710), failures, "Timed expiration should leave permanent and temporary edge effects intact.")

	manager.call("end_temporary_edges", temporary_token)
	target_rect = manager.call("get_target_rect") as Rect2i
	_expect(target_rect.position == Vector2i(100, 100), failures, "Removing a temporary effect should restore only its own edge deltas.")
	_expect(target_rect.size == Vector2i(1280, 710), failures, "Permanent edge deltas should remain after temporary effects are released.")
	_expect(int(level.get_stage_window_edges(1).get("bottom", 0)) == -10, failures, "Permanent window edge changes should be saved through LevelModule.")

	manager.queue_free()


func _test_window_resize_button_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(WINDOW_BUTTON_SCRIPT), failures, "WindowResizeButton2D script should exist.")
	_expect(ResourceLoader.exists(WINDOW_BUTTON_SCENE), failures, "WindowResizeButton2D scene should exist for editor placement.")
	_expect(load(WINDOW_BUTTON_SCRIPT) != null, failures, "WindowResizeButton2D script should load.")
	_expect(load(WINDOW_BUTTON_SCENE) != null, failures, "WindowResizeButton2D scene should load.")
	var source := _read_text(WINDOW_BUTTON_SCRIPT)
	_expect(source.contains(": MechanismButton2D"), failures, "WindowResizeButton2D should reuse the base button behavior.")
	_expect(source.contains("left_delta"), failures, "WindowResizeButton2D should expose a left edge delta.")
	_expect(source.contains("right_delta"), failures, "WindowResizeButton2D should expose a right edge delta.")
	_expect(source.contains("activation_started") or source.contains("ActivationStarted"), failures, "WindowResizeButton2D should let MechanismButton2D own temporary activation timing.")
	_expect(source.contains("begin_temporary_edges"), failures, "WindowResizeButton2D should begin temporary edge effects from activation_started.")
	_expect(not source.contains("apply_timed_edges"), failures, "WindowResizeButton2D should not own timed-button scheduling; the base button should refresh active time.")
	_expect(source.contains("apply_permanent_edges"), failures, "WindowResizeButton2D should support saved permanent edge effects.")


func _test_eye_observed_state_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(EYE_STATE_SCRIPT), failures, "EyeObservedState script should exist.")
	_expect(ResourceLoader.exists(EYE_STATE_SCENE), failures, "EyeObservedState scene should exist for attaching to blocks.")
	_expect(ResourceLoader.exists(EYE_POINT_SCRIPT), failures, "EyeTeleportPoint script should exist.")
	_expect(ResourceLoader.exists(EYE_POINT_SCENE), failures, "EyeTeleportPoint scene should exist for authored preset points.")
	_expect(load(EYE_STATE_SCRIPT) != null, failures, "EyeObservedState script should load.")
	_expect(load(EYE_POINT_SCRIPT) != null, failures, "EyeTeleportPoint script should load.")
	var eye_scene := load(EYE_STATE_SCENE) as PackedScene
	var point_scene := load(EYE_POINT_SCENE) as PackedScene
	_expect(eye_scene != null, failures, "EyeObservedState scene should load.")
	_expect(point_scene != null, failures, "EyeTeleportPoint scene should load.")
	if eye_scene != null:
		var eye_state := eye_scene.instantiate()
		root.add_child(eye_state)
		await process_frame
		_expect(eye_state.get_node_or_null("MainViewportVisibility2D") != null, failures, "EyeObservedState scene should instantiate with its visibility child.")
		eye_state.queue_free()
	var platform_packed := load(EYE_PLATFORM_SCENE) as PackedScene
	if platform_packed != null:
		var platform := platform_packed.instantiate()
		var points_root := Node2D.new()
		var point := EyeTeleportPoint.new()
		root.add_child(platform)
		root.add_child(points_root)
		var laser := LaserBeam2D.new()
		laser.beam_color = Color(1.0, 0.25, 0.1, 0.9)
		root.add_child(laser)
		await process_frame
		var state := platform.get_node_or_null("EyeObservedState") as EyeObservedState
		if state != null:
			point.point_id = state.teleport_point_id
			point.global_position = Vector2(240, 120)
			points_root.add_child(point)
			state.teleport_points_root_path = state.get_path_to(points_root)
			await process_frame
		var accepted: bool = platform.call("receive_hit", laser)
		var glow := platform.get_node_or_null("Glow") as Sprite2D
		_expect(accepted == true, failures, "EyeTeleportPlatform should accept laser hits through receive_hit.")
		_expect(glow != null and glow.visible, failures, "EyeTeleportPlatform glow should pulse when a laser hit is accepted.")
		if glow != null:
			_expect(glow.modulate.r > glow.modulate.b and glow.modulate.g > glow.modulate.b, failures, "EyeTeleportPlatform glow should turn gold when a laser hit starts a teleport.")
		laser.queue_free()
		points_root.queue_free()
		platform.queue_free()
	var scene_source := _read_text(EYE_STATE_SCENE)
	var script_source := _read_text(EYE_STATE_SCRIPT)
	var platform_source := _read_text(EYE_PLATFORM_SCRIPT)
	var platform_scene := _read_text(EYE_PLATFORM_SCENE)
	_expect(scene_source.contains("MainViewportVisibility2D"), failures, "EyeObservedState scene should include a MainViewportVisibility2D child.")
	_expect(script_source.contains("visibility_state_changed"), failures, "EyeObservedState should react to visibility state changes.")
	_expect(script_source.contains("EyeTeleportPoint"), failures, "EyeObservedState should target EyeTeleportPoint presets.")
	_expect(script_source.contains("GlobalPosition"), failures, "EyeObservedState should teleport the target node by global_position.")
	_expect(not script_source.contains("laser_teleport_enabled") and script_source.contains("FindNextLaserTeleportPoint"), failures, "EyeObservedState should always use laser hits as sequential teleport requests, with no legacy stasis opt-out.")
	_expect(script_source.contains("laser_hit_visual_requested") and script_source.contains("LaserTeleportGoldColor"), failures, "EyeObservedState should request a gold laser-hit visual while the platform teleports.")
	_expect(platform_source.contains("receive_hit") and platform_source.contains("OnLaserHitVisualRequested"), failures, "EyeTeleportPlatform should forward laser hits and update its glow.")
	_expect(platform_scene.contains("[node name=\"Glow\"") and platform_scene.contains("visible = false"), failures, "EyeTeleportPlatform scene should include an initially hidden authored Glow node.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
