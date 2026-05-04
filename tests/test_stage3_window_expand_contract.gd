extends SceneTree

const PROJECT_FILE := "res://project.godot"
const PLAYER_SOURCE := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const STAGE3_SOURCE := "res://scripts/csharp/Game/Stage/Stage3.cs"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE3_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage3.dialogue"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"

const STAGE3_TITLES := [
	"stage3_t01_arrival",
	"stage3_t02_window_expand_unlock",
	"stage3_t03_squeeze_first",
	"stage3_t04_stand_again",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_input_contract(failures)
	_test_player_window_expand_contract(failures)
	_test_stage3_script_contract(failures)
	_test_dialogue_contract(failures)
	await _test_stage3_scene_contract(failures)
	await _test_window_expand_runtime(failures)
	await process_frame

	if failures.is_empty():
		print("STAGE3_WINDOW_EXPAND_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_input_contract(failures: Array[String]) -> void:
	var project_source := _read_text(PROJECT_FILE)
	_expect(project_source.contains("window_expand={"), failures, "project.godot should define the window_expand input action.")
	_expect(InputMap.has_action("window_expand"), failures, "InputMap should expose window_expand at runtime.")
	var has_f := false
	if InputMap.has_action("window_expand"):
		for event in InputMap.action_get_events("window_expand"):
			if event is InputEventKey and event.physical_keycode == KEY_F:
				has_f = true
	_expect(has_f, failures, "window_expand should be bound to physical F.")


func _test_player_window_expand_contract(failures: Array[String]) -> void:
	var source := _read_text(PLAYER_SOURCE)
	_expect(source.contains("can_window_expand"), failures, "PlayerComponent should expose can_window_expand.")
	_expect(source.contains("window_expand_observation_cost_per_second = 0.22f"), failures, "Window expand should consume 0.22 observation per second by default.")
	_expect(source.contains("window_expand_left = 320") and source.contains("window_expand_right = 320"), failures, "Window expand should add 320px left/right.")
	_expect(source.contains("window_expand_top = 180") and source.contains("window_expand_bottom = 180"), failures, "Window expand should add 180px top/bottom.")
	_expect(source.contains('WindowExpandUnlockedCustomKey = "window_expand_unlocked"'), failures, "Window expand unlock should persist through PlayerModule.custom.window_expand_unlocked.")
	_expect(source.contains("unlock_window_expand") and source.contains("set_window_expand_unlocked") and source.contains("is_window_expand_unlocked"), failures, "PlayerComponent should expose window expand unlock helpers.")
	_expect(source.contains('Input.IsActionPressed("window_expand")'), failures, "PlayerComponent should hold-expand from the window_expand action.")
	_expect(source.contains("spend_observation(window_expand_observation_cost_per_second * delta)"), failures, "Window expand should spend observation every frame while held.")
	_expect(source.contains("begin_temporary_edges") and source.contains("end_temporary_edges"), failures, "Window expand should use temporary WindowBoundsManager edges.")
	_expect(not source.contains("apply_permanent_edges") and not source.contains("set_stage_window_edges"), failures, "Player window expand should not persist temporary window size.")


func _test_stage3_script_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE3_SOURCE)
	_expect(source.contains("StageLevelId = 3"), failures, "Stage3 should store one-shot dialogue flags under LevelModule stage 3.")
	_expect(source.contains("unlock_window_expand"), failures, "Stage3 should unlock window expand on enter.")
	_expect(source.contains("dialogue_requested") and source.contains("dialogue_finished"), failures, "Stage3 should use BaseStage dialogue_requested/dialogue_finished signals.")
	_expect(source.contains("get_stage_flag") and source.contains("set_stage_flag"), failures, "Stage3 dialogues should be one-shot LevelModule stage flags.")
	for title in STAGE3_TITLES:
		_expect(source.contains(title), failures, "Stage3.cs should reference dialogue title: %s" % title)


func _test_dialogue_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE3_DIALOGUE)
	_expect(not source.is_empty(), failures, "stage3.dialogue should exist.")
	_expect(ResourceLoader.exists(STAGE3_DIALOGUE), failures, "stage3.dialogue should be importable.")
	for title in STAGE3_TITLES:
		_expect(source.contains("~ %s" % title), failures, "stage3.dialogue should expose title: %s" % title)


func _test_stage3_scene_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE3_SCENE)
	_expect(source.contains("dialogue_resource = ExtResource"), failures, "stage3.tscn should assign dialogue_resource.")
	_expect(not source.contains("stage3_entry"), failures, "Stage3 should not reintroduce the wrong stage3_entry door naming.")
	_expect(not source.contains("target_stage_id = 4"), failures, "Stage3 greybox should not create a Stage4 exit yet.")
	_expect(source.contains("AbilityUnlockZone"), failures, "Stage3 should include an authored ability unlock area.")

	var packed := load(STAGE3_SCENE) as PackedScene
	_expect(packed != null, failures, "stage3.tscn should load.")
	if packed == null:
		return

	var stage := packed.instantiate()
	_expect(stage.get("dialogue_resource") != null, failures, "Stage3 root should expose stage3.dialogue as dialogue_resource.")

	var return_door := stage.get_node_or_null("Door")
	_expect(return_door != null, failures, "Stage3 should keep the stage3_enter return door.")
	if return_door != null:
		_expect(return_door.get("door_id") == &"stage3_enter", failures, "Stage3 return door id should be stage3_enter.")
		_expect(int(return_door.get("target_stage_id")) == 2, failures, "Stage3 return door should target Stage2.")
		_expect(return_door.get("target_door_id") == &"stage2_end", failures, "Stage3 return door should target stage2_end.")

	var squeeze := stage.get_node_or_null("SqueezePuzzle/WindowSqueezePlate")
	_expect(squeeze != null, failures, "Stage3 should contain WindowSqueezePlate.")
	if squeeze != null:
		_expect(int(squeeze.get("effect_mode")) == 1, failures, "WindowSqueezePlate should use ACTIVE effect_mode.")
		_expect(int(squeeze.get("activation_mode")) == 1, failures, "WindowSqueezePlate should stay active only WHILE_PRESSED.")
		_expect(int(squeeze.get("left_delta")) < 0 and int(squeeze.get("right_delta")) < 0, failures, "WindowSqueezePlate should squeeze left/right with negative deltas.")
		_expect(int(squeeze.get("top_delta")) < 0 and int(squeeze.get("bottom_delta")) < 0, failures, "WindowSqueezePlate should squeeze top/bottom with negative deltas.")

	for path in ["DialogueTriggers/T03_SqueezeFirst", "DialogueTriggers/T04_StandAgain"]:
		var area := stage.get_node_or_null(path) as Area2D
		_expect(area != null, failures, "%s should be an Area2D dialogue trigger." % path)
		_expect(area != null and int(area.collision_mask) == 2, failures, "%s should listen for the player collision layer." % path)
		_expect(area != null and area.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "%s should have an authored CollisionShape2D." % path)

	stage.free()


func _test_window_expand_runtime(failures: Array[String]) -> void:
	_reset_player_custom()
	Input.action_release("window_expand")
	var manager := FakeWindowBoundsManager.new()
	root.add_child(manager)
	manager.add_to_group("window_bounds_manager")

	var player_packed := load(PLAYER_SCENE) as PackedScene
	_expect(player_packed != null, failures, "Player scene should load for window expand runtime test.")
	if player_packed == null:
		manager.queue_free()
		return

	var player := player_packed.instantiate()
	root.add_child(player)
	await process_frame

	Input.action_press("window_expand")
	await process_frame
	_expect(manager.begin_count == 0, failures, "Locked window expand should not begin temporary edges.")

	player.call("unlock_window_expand")
	_expect(bool(player.call("is_window_expand_unlocked")), failures, "unlock_window_expand should enable the ability immediately.")
	_expect(bool(PlayerModule.instance.custom.get("window_expand_unlocked", false)), failures, "unlock_window_expand should persist PlayerModule.custom.window_expand_unlocked.")
	await process_frame
	_expect(manager.begin_count == 1, failures, "Holding F after unlock should begin temporary window edges.")
	_expect(int(manager.last_edges.get("left", 0)) == 320 and int(manager.last_edges.get("right", 0)) == 320, failures, "Window expand runtime should add 320px left/right.")
	_expect(int(manager.last_edges.get("top", 0)) == 180 and int(manager.last_edges.get("bottom", 0)) == 180, failures, "Window expand runtime should add 180px top/bottom.")
	var after_expand_observation := float(player.call("get_component_data").get("observation_value", 1.0))
	_expect(after_expand_observation < 1.0, failures, "Holding F should spend observation while expanded.")

	Input.action_release("window_expand")
	await process_frame
	_expect(manager.end_count == 1, failures, "Releasing F should end temporary window edges.")

	Input.action_press("window_expand")
	await process_frame
	var begin_before_empty := manager.begin_count
	player.set("observation_zero_kills_player", false)
	player.set("window_expand_observation_cost_per_second", 100.0)
	player.call("spend_observation", 0.99)
	await process_frame
	_expect(manager.begin_count >= begin_before_empty, failures, "Window expand should be active before the empty-observation stop check.")
	_expect(manager.end_count >= 2, failures, "Observation exhaustion should end temporary window edges automatically.")

	Input.action_release("window_expand")
	player.queue_free()
	manager.queue_free()


class FakeWindowBoundsManager:
	extends Node

	var begin_count := 0
	var end_count := 0
	var last_edges := {}
	var last_token := 0

	func begin_temporary_edges(edges: Dictionary, token: int = 0) -> int:
		begin_count += 1
		last_edges = edges.duplicate()
		last_token = token if token != 0 else 9001
		return last_token

	func end_temporary_edges(token: int) -> void:
		if token == last_token:
			end_count += 1


func _reset_player_custom() -> void:
	if PlayerModule.instance == null:
		PlayerModule.new()
	PlayerModule.instance.custom.clear()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
