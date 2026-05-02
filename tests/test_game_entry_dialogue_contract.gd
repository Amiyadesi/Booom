extends SceneTree

const GAME_PATH := "res://scenes/Game/game.gd"
const STATS_MODULE_PATH := "res://addons/enhance_save_system/Modules/stats_module.gd"
const GLOBAL_DIALOGUE_PATH := "res://addons/dialogue_manager/dialogue_file/global.dialogue"
const BASE_STAGE_PATH := "res://scenes/Game/base_stage.gd"


func _init() -> void:
	var failures: Array[String] = []
	_test_game_entry_dialogue_contract(failures)
	_test_stats_entry_state_contract(failures)

	if failures.is_empty():
		print("GAME_ENTRY_DIALOGUE_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_game_entry_dialogue_contract(failures: Array[String]) -> void:
	var source := _read_text(GAME_PATH)
	var enter_index := source.find("current_stage.enter(spawn_door_id, restore_saved_position)")
	var snap_index := source.find("current_stage.snap_camera_to_player()")
	var dialogue_index := source.find("_play_game_entry_dialogue_once()")

	_expect(source.contains("_game_entry_dialogue_checked"), failures, "Game should keep a one-shot flag for the entry dialogue check.")
	_expect(source.contains("func _play_game_entry_dialogue_once"), failures, "Game should isolate the entry dialogue decision in one method.")
	_expect(enter_index >= 0 and dialogue_index > enter_index, failures, "Game should check entry dialogue only after the target stage has entered.")
	_expect(source.contains("StatsModule.instance.had_unclean_exit()"), failures, "Game should use StatsModule.had_unclean_exit() to choose clean/error dialogue.")
	_expect(source.contains('"error_quit"'), failures, "Game should request the error_quit global dialogue title after an unclean exit.")
	_expect(source.contains('"open_game"'), failures, "Game should request the open_game global dialogue title after a clean exit.")
	_expect(source.contains("StatsModule.instance.clean_exit = false"), failures, "Game should reuse clean_exit to mark the active session dirty while it is running.")
	_expect(not source.contains("was_in_game_on_load"), failures, "Game should not add a separate previous-in-game state for entry dialogue.")
	_expect(not source.contains("mark_session_unclean_until_closed"), failures, "Game should not require an extra StatsModule state wrapper for entry dialogue.")
	_expect(enter_index >= 0 and snap_index > enter_index, failures, "Game should snap the camera after the target stage has entered.")
	_expect(_read_text(GLOBAL_DIALOGUE_PATH).contains("~ open_game"), failures, "global.dialogue should expose open_game.")
	_expect(_read_text(GLOBAL_DIALOGUE_PATH).contains("~ error_quit"), failures, "global.dialogue should expose error_quit.")
	_test_camera_snap_contract(failures)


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
	_expect(source.contains("func snap_camera_to_player"), failures, "BaseStage should expose a camera snap helper for Game to call after stage entry.")
	_expect(source.contains("camera.global_position = player.global_position"), failures, "Camera snap should directly place GameCamera on the player.")
	_expect(source.contains("reset_physics_interpolation"), failures, "Camera snap should reset interpolation so the camera does not glide from the old stage.")
	_expect(source.contains("teleport_position"), failures, "Camera snap should ask PhantomCamera2D to bypass damping on stage entry.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
