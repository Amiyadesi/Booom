extends SceneTree

const GAME_SOURCE := "res://scripts/csharp/Game/Game.cs"
const PROJECT_CONFIG := "res://project.godot"
const GLOBAL_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/global.dialogue"
const STAGE1_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"
const STAGE5_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage5.dialogue"

const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE4_SCENE := "res://scenes/Game/Stage/stage4.tscn"
const STAGE5_SCENE := "res://scenes/Game/Stage/stage5.tscn"
const STAGE5_SCRIPT := "res://scripts/csharp/Game/Stage/Stage5.cs"

const STAGE1_REQUIRED_TITLES := [
	"start",
	"look_wall",
	"walk_edge",
	"obstacle_fail",
	"find_knife",
	"platfrom_tele",
	"obstacle_success",
	"first_pause",
	"after_spike",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_game_stage_path_and_revive_contract(failures)
	_test_project_runtime_bridge_contract(failures)
	_test_story_dialogue_contract(failures)
	await _test_stage_route_graph_contract(failures)
	await _test_stage5_runtime_ending_contract(failures)
	await process_frame

	if failures.is_empty():
		print("FULL_STORY_ROUTE_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_game_stage_path_and_revive_contract(failures: Array[String]) -> void:
	var source := _read_text(GAME_SOURCE)
	_expect(source.contains('StagePath = "res://scenes/Game/Stage/stage{0}.tscn"'), failures, "Game should keep the stage{n}.tscn loading convention so Stage5 can be reached by target_stage_id = 5.")
	_expect(source.contains("deathCount == 1"), failures, "Game should keep first-death detection for global/revive.")
	_expect(source.contains('"revive"'), failures, "Game should still request the global revive title after the first death.")
	_expect(source.contains("return_to_main_menu_from_ending"), failures, "Game should expose the Stage5 return-to-main-menu hook.")


func _test_project_runtime_bridge_contract(failures: Array[String]) -> void:
	var project_config := _read_text(PROJECT_CONFIG)
	_expect(not project_config.contains("McpRuntimeInputBridge"), failures, "project.godot should not autoload the removed MCP runtime input bridge.")
	_expect(not DirAccess.dir_exists_absolute("res://godot_mcp_runtime"), failures, "Story-route contracts should not depend on a godot_mcp_runtime gameplay bridge.")


func _test_story_dialogue_contract(failures: Array[String]) -> void:
	var stage1_dialogue := _read_text(STAGE1_DIALOGUE)
	for title in STAGE1_REQUIRED_TITLES:
		_expect(stage1_dialogue.contains("~ %s" % title), failures, "Stage1 dialogue should keep title: %s" % title)
	_expect(stage1_dialogue.contains("~ platfrom_tele"), failures, "Stage1 should preserve the existing misspelled platfrom_tele title.")

	var global_dialogue := _read_text(GLOBAL_DIALOGUE)
	_expect(global_dialogue.contains("~ revive"), failures, "global.dialogue should keep the first-death revive title.")

	var stage5_dialogue := _read_text(STAGE5_DIALOGUE)
	_expect(stage5_dialogue.contains("~ stage5_t01_ending"), failures, "Stage5 should expose the non-death ending title.")
	for line in [
		"澄息: 到头了。",
		"澄息: 这里什么都没有。",
		"澄息: ……不对。",
		"澄息: 刚才那道缝，像是在看回来。",
		"澄息: 别问我。我也不想知道。",
		"澄息: 至少你看见过我。",
		"澄息: 这件事……应该算数。",
		"澄息: 如果还有下一次，别装作没来过。",
	]:
		_expect(stage5_dialogue.contains(line), failures, "Stage5 ending dialogue should keep user-specified line: %s" % line)
	_expect(not stage5_dialogue.contains("import \"res://addons/dialogue_manager/dialogue_file/global.dialogue\""), failures, "Stage5 dialogue should not import global.dialogue.")
	_expect(not stage5_dialogue.contains("death"), failures, "Stage5 dialogue should not add death titles.")
	_expect(not stage5_dialogue.contains("revive"), failures, "Stage5 dialogue should not copy global/revive.")
	_expect(not stage5_dialogue.contains("encourage"), failures, "Stage5 dialogue should not add death encouragement titles.")


func _test_stage_route_graph_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(STAGE1_SCENE), failures, "Stage1 scene should exist.")
	_expect(ResourceLoader.exists(STAGE2_SCENE), failures, "Stage2 scene should exist.")
	_expect(ResourceLoader.exists(STAGE3_SCENE), failures, "Stage3 scene should exist.")
	_expect(ResourceLoader.exists(STAGE4_SCENE), failures, "Stage4 scene should exist.")
	_expect(ResourceLoader.exists(STAGE5_SCENE), failures, "Stage5 scene should exist.")

	await _expect_door_route(STAGE1_SCENE, "Mechanism/Door", &"stage1_end", 2, &"stage2_enter", failures)
	await _expect_door_route(STAGE2_SCENE, "Door2", &"stage2_end", 3, &"stage3_enter", failures)
	await _expect_door_route(STAGE3_SCENE, "Mechanism/Stage4Door", &"stage3_end", 4, &"stage4_enter", failures)
	await _expect_door_route(STAGE4_SCENE, "Mechanism/FinalBossArena/VictoryDoor", &"stage4_exit", 5, &"stage5_enter", failures)
	await _expect_door_route(STAGE5_SCENE, "Mechanism/EntryDoor", &"stage5_enter", 4, &"stage4_exit", failures)


func _test_stage5_runtime_ending_contract(failures: Array[String]) -> void:
	var packed := load(STAGE5_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage5 should load for runtime ending contract.")
	var stage5_source := _read_text(STAGE5_SCRIPT)
	_expect(stage5_source.contains("EndingCanvasFeedback") and stage5_source.contains("AudioCue.WindowAlignSuccess"), failures, "Stage5 ending canvas reveal should have one small feedback beat without expanding the ending sequence.")
	if packed == null:
		return

	var stage := packed.instantiate()
	root.add_child(stage)
	var player_body := CharacterBody2D.new()
	player_body.name = "PlayerComponent"
	player_body.add_to_group("player")
	root.add_child(player_body)
	await process_frame

	var terrain_tilemap := stage.get_node_or_null("TileLayer/TileMapLayer") as TileMapLayer
	var bg_layer := stage.get_node_or_null("TileLayer/BgLayer") as TileMapLayer
	_expect(terrain_tilemap != null and terrain_tilemap.collision_enabled, failures, "Stage5 should use collision-enabled TileMap terrain.")
	_expect(bg_layer != null and not bg_layer.collision_enabled, failures, "Stage5 should use non-collision TileMap background.")
	for removed_path in ["TileLayer/RoomBackdrop", "TileLayer/Floor", "TileLayer/LeftWall", "TileLayer/RightWall", "TileLayer/Ceiling"]:
		_expect(stage.get_node_or_null(removed_path) == null, failures, "Stage5 should not keep greybox terrain node: %s" % removed_path)
	for calm_path in [
		"Mechanism/Stage5LabDecor/FinalChamberBackPanel/PanelSeamA",
		"Mechanism/Stage5LabDecor/FinalChamberBackPanel/PanelVerticalBraceA",
	]:
		_expect(stage.get_node_or_null(calm_path) != null, failures, "Stage5 should keep quiet authored lab detail: %s" % calm_path)
	for removed_clump_path in [
		"Mechanism/Stage5LabDecor/DeadScreenGlass",
		"Mechanism/Stage5LabDecor/SuspenseFalseDoorFrame",
		"Mechanism/Stage5LabDecor/LastObservationTrace",
		"Mechanism/Stage5LabDecor/DistantExitHairline",
		"Mechanism/Stage5LabDecor/RestPointUnlitExitCable",
		"Mechanism/Stage5LabDecor/RestPointBase",
		"Mechanism/Stage5LabDecor/ObservationDust",
		"Mechanism/Stage5LabDecor/ChengxiRestHalo",
	]:
		_expect(stage.get_node_or_null(removed_clump_path) == null, failures, "Stage5 should not keep the noisy right-side visual clump: %s" % removed_clump_path)
	var trigger := stage.get_node_or_null("Mechanism/EndingTrigger")
	var ending_canvas := stage.get_node_or_null("EndingCanvas")
	_expect(trigger is Area2D, failures, "Stage5 should have a runtime EndingTrigger Area2D.")
	_expect(ending_canvas != null and not bool(ending_canvas.get("visible")), failures, "Stage5 ending canvas should start hidden.")
	if trigger is Area2D and ending_canvas != null:
		trigger.emit_signal("body_entered", player_body)
		await process_frame
		stage.emit_signal("dialogue_finished", "stage5_t01_ending")
		await process_frame
		_expect(bool(ending_canvas.get("visible")), failures, "Stage5 should show THE END after ending dialogue completion.")

	stage.queue_free()
	player_body.queue_free()


func _expect_door_route(scene_path: String, door_path: NodePath, expected_door_id: StringName, expected_stage_id: int, expected_target_door_id: StringName, failures: Array[String]) -> void:
	var packed := load(scene_path) as PackedScene
	_expect(packed != null, failures, "%s should load." % scene_path)
	if packed == null:
		return

	var stage := packed.instantiate()
	var door := stage.get_node_or_null(door_path)
	_expect(door != null, failures, "%s should contain door %s." % [scene_path, door_path])
	if door != null:
		_expect(door.get("door_id") == expected_door_id, failures, "%s:%s should use door_id %s." % [scene_path, door_path, expected_door_id])
		_expect(int(door.get("target_stage_id")) == expected_stage_id, failures, "%s:%s should target stage %d." % [scene_path, door_path, expected_stage_id])
		_expect(door.get("target_door_id") == expected_target_door_id, failures, "%s:%s should target door %s." % [scene_path, door_path, expected_target_door_id])
	stage.free()
	await process_frame


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
