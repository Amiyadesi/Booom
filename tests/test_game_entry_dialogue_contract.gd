extends SceneTree

const GAME_PATH := "res://scripts/csharp/Game/Game.cs"
const PROJECT_PATH := "res://project.godot"
const STATS_MODULE_PATH := "res://addons/enhance_save_system/Modules/stats_module.gd"
const GLOBAL_DIALOGUE_PATH := "res://addons/dialogue_manager/dialogue_file/global.dialogue"
const BASE_STAGE_PATH := "res://scripts/csharp/Game/BaseStage.cs"


func _init() -> void:
	var failures: Array[String] = []
	_test_game_entry_dialogue_contract(failures)
	_test_dialogue_manager_autoload_contract(failures)
	_test_stats_entry_state_contract(failures)
	_test_base_stage_door_reference_contract(failures)

	if failures.is_empty():
		print("GAME_ENTRY_DIALOGUE_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_game_entry_dialogue_contract(failures: Array[String]) -> void:
	var source := _read_text(GAME_PATH)
	var enter_index := source.find("current_stage.Call(\"enter\", spawnDoorId, restoreSavedPosition)")
	if enter_index < 0:
		enter_index = source.find("current_stage.enter(spawnDoorId, restoreSavedPosition)")
	var snap_index := source.find("SnapCameraToPlayerAsync")
	var dialogue_index := source.find("_play_game_entry_dialogue_once()")

	_expect(source.contains("_gameEntryDialogueChecked") or source.contains("_game_entry_dialogue_checked"), failures, "Game should keep a one-shot flag for the entry dialogue check.")
	_expect(source.contains("_shouldPlayGameEntryDialogue"), failures, "Game should keep an explicit gate so menu-start sessions do not play resume/unclean-exit dialogue during later stage changes.")
	_expect(source.contains("_shouldPlayGameEntryDialogue = !start_with_menu"), failures, "Game should only arm the entry dialogue for resume loads that skipped the monitor menu.")
	_expect(source.contains("_play_game_entry_dialogue_once"), failures, "Game should isolate the entry dialogue decision in one method.")
	_expect(enter_index >= 0 and dialogue_index > enter_index, failures, "Game should check entry dialogue only after the target stage has entered.")
	_expect(source.contains("had_unclean_exit"), failures, "Game should use StatsModule.had_unclean_exit() to choose clean/error dialogue.")
	_expect(source.contains('"error_quit"'), failures, "Game should request the error_quit global dialogue title after an unclean exit.")
	_expect(source.contains('"open_game"'), failures, "Game should request the open_game global dialogue title after a clean exit.")
	_expect(source.contains("\"clean_exit\", false"), failures, "Game should reuse clean_exit to mark the active session dirty while it is running.")
	_expect(not source.contains("was_in_game_on_load"), failures, "Game should not add a separate previous-in-game state for entry dialogue.")
	_expect(not source.contains("mark_session_unclean_until_closed"), failures, "Game should not require an extra StatsModule state wrapper for entry dialogue.")
	_expect(source.contains("change_stage(current_stage_id, new StringName(\"\"), !start_with_menu)"), failures, "Resume loads should enter the saved stage through the same change_stage path that snaps the camera.")
	_expect(source.contains("GdAccess.SetCurrentLevelId(nextStageId)"), failures, "Game should update LevelModule.current_level_id before instancing the next stage so child _Ready persistence checks read the correct stage state.")
	_expect(source.contains("|| _gameEntryDialogueChecked") and source.contains("|| levelModule?.Call(\"has_seen_stage_intro\", 1)"), failures, "Game should skip entry dialogue unless the resume gate is armed and Stage1 intro has already completed.")
	_expect(enter_index >= 0 and snap_index > enter_index, failures, "Game should snap the camera after the target stage has entered.")
	_expect(_read_text(GLOBAL_DIALOGUE_PATH).contains("~ open_game"), failures, "global.dialogue should expose open_game.")
	_expect(_read_text(GLOBAL_DIALOGUE_PATH).contains("~ error_quit"), failures, "global.dialogue should expose error_quit.")
	_test_camera_snap_contract(failures)


func _test_dialogue_manager_autoload_contract(failures: Array[String]) -> void:
	var project_source := _read_text(PROJECT_PATH)
	_expect(project_source.contains('DialogueManager="*uid://c3rodes2l3gxb"'), failures, "DialogueManager autoload should point at dialogue_manager.gd, the Node singleton wrapper.")
	_expect(not project_source.contains('DialogueManager="*uid://c4c5lsrwy3opj"'), failures, "DialogueManager.cs is a RefCounted .NET helper and must not be used as the autoload.")
	_expect(not project_source.contains("DialogueManager.cs\""), failures, "Project settings should not autoload DialogueManager.cs directly.")


func _test_stats_entry_state_contract(failures: Array[String]) -> void:
	var stats_script := load(STATS_MODULE_PATH) as GDScript
	_expect(stats_script != null, failures, "StatsModule script should load.")
	if stats_script == null:
		return

	var stats: Object = stats_script.new()
	stats.apply_data({"clean_exit": false, "is_in_game_flag": true})
	_expect(stats.had_unclean_exit(), failures, "StatsModule should remember an unclean previous exit after load.")

	stats.apply_data({"clean_exit": true, "is_in_game_flag": false})
	_expect(not stats.had_unclean_exit(), failures, "StatsModule should remember a clean previous exit after load.")

	var source := _read_text(STATS_MODULE_PATH)
	_expect(not source.contains("_was_in_game_on_load"), failures, "StatsModule should not add a separate previous-in-game state.")
	_expect(not source.contains("was_in_game_on_load"), failures, "StatsModule should not expose a previous-in-game helper for this flow.")


func _test_camera_snap_contract(failures: Array[String]) -> void:
	var source := _read_text(BASE_STAGE_PATH)
	_expect(source.contains("snap_camera_to_player"), failures, "BaseStage should expose a camera snap helper for Game to call after stage entry.")
	_expect(source.contains("camera.GlobalPosition = player.GlobalPosition"), failures, "Camera snap should directly place GameCamera on the player.")
	_expect(source.contains("ResetPhysicsInterpolation"), failures, "Camera snap should reset interpolation so the camera does not glide from the old stage.")
	_expect(source.contains("force_snap_to_active_pcam") or source.contains("teleport_position"), failures, "Camera snap should ask PhantomCamera2D to bypass damping on stage entry.")
	_expect(source.contains("snap_to_pixel"), failures, "Stage camera handoff should enable PhantomCamera snap_to_pixel to avoid subpixel shimmer with pixel art.")
	var immediate_snap_index := source.find("SnapCameraToPlayerNow")
	var frame_await_index := source.find("ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame)")
	_expect(immediate_snap_index >= 0 and frame_await_index > immediate_snap_index, failures, "BaseStage should align GameCamera before yielding a frame, so authored stages never render once from the world origin.")


func _test_base_stage_door_reference_contract(failures: Array[String]) -> void:
	var source := _read_text(BASE_STAGE_PATH)
	_expect(not source.contains("Array<NodePath> doors"), failures, "BaseStage doors should remain node references; authored stage scenes resolve exported door paths to Node objects at load time.")
	_expect(source.contains("Array<Node> doors"), failures, "BaseStage doors should use a C# node-reference array to match the existing authored scene data.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
