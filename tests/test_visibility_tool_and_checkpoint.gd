extends SceneTree

const VISIBILITY_PATH := "res://scenes/CoreOrgan/Visibility/main_viewport_visibility_2d.gd"
const VISIBILITY_BASE_PATH := "res://scenes/CoreOrgan/Visibility/main_viewport_visibility_base_2d.gd"
const POLYGON_VISIBILITY_PATH := "res://scenes/CoreOrgan/Visibility/main_viewport_polygon_visibility_2d.gd"
const POLYGON_VISIBILITY_SCENE_PATH := "res://scenes/CoreOrgan/Visibility/main_viewport_polygon_visibility_2d.tscn"
const CHECKPOINT_PATH := "res://scripts/csharp/StageOrgan/Interactables/StageCheckpointArea.cs"
const LEVEL_MODULE_PATH := "res://addons/enhance_save_system/Modules/level_module.gd"
const BASE_STAGE_PATH := "res://scripts/csharp/Game/BaseStage.cs"
const GAME_PATH := "res://scripts/csharp/Game/Game.cs"
const STAGE2_SCRIPT_PATH := "res://scripts/csharp/Game/Stage/Stage2.cs"
const STAGE1_SCRIPT_PATH := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE1_PATH := "res://scenes/Game/Stage/stage1.tscn"
const STAGE1_DIALOGUE_PATH := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"
const VISUAL_SPIKE_PATH := "res://scenes/StageOrgan/Obstacles/visual_spike.gd"
const FRAGILE_OBSTACLE_PATH := "res://scripts/csharp/StageOrgan/Obstacles/FragileObstacle2D.cs"
const PLAYER_SCENE_PATH := "res://scenes/EntityOrgan/Player/player_component.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_visibility_tool_contract(failures)
	_test_checkpoint_area_contract(failures)
	_test_level_module_stage_state_contract(failures)
	_test_stage_dialogue_request_contract(failures)
	_test_stage1_walk_edge_uses_checkpoint(failures)
	_test_stage2_checkpoint_camera_pause_contract(failures)
	_test_stage1_first_entry_contract(failures)
	_test_visual_spike_sprite_visibility_contract(failures)
	_test_fragile_obstacle_hurtbox_contract(failures)
	_test_player_visibility_footprint_contract(failures)

	if failures.is_empty():
		print("VISIBILITY_TOOL_AND_CHECKPOINT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_visibility_tool_contract(failures: Array[String]) -> void:
	var source := _read_text(VISIBILITY_PATH)
	var base_source := _read_text(VISIBILITY_BASE_PATH)
	_expect(source.begins_with("@tool"), failures, "MainViewportVisibility2D should run as a tool script.")
	_expect(load(VISIBILITY_PATH) != null, failures, "MainViewportVisibility2D script should load.")
	_expect(source.contains("enum ShapeMode"), failures, "MainViewportVisibility2D should expose shape modes.")
	_expect(source.contains("RECTANGLE"), failures, "MainViewportVisibility2D should keep rectangle detection.")
	_expect(source.contains("CIRCLE"), failures, "MainViewportVisibility2D should support circle detection.")
	_expect(source.contains("ELLIPSE"), failures, "MainViewportVisibility2D should support ellipse detection.")
	_expect(source.contains("draw_circle"), failures, "MainViewportVisibility2D should draw circle debug outlines.")
	_expect(source.contains("_draw_ellipse"), failures, "MainViewportVisibility2D should draw ellipse debug outlines.")
	_expect(source.contains("_get_shape_points"), failures, "MainViewportVisibility2D should calculate detection bounds from the selected shape.")
	_expect((source + base_source).contains("viewport_margin"), failures, "MainViewportVisibility2D should name the margin after viewport space.")
	_expect(not (source + base_source).contains("screen_margin"), failures, "MainViewportVisibility2D should not keep the old screen_margin name.")
	_expect(ResourceLoader.exists(POLYGON_VISIBILITY_PATH), failures, "MainViewportPolygonVisibility2D script should exist for polygon-shaped bodies.")
	_expect(ResourceLoader.exists(POLYGON_VISIBILITY_SCENE_PATH), failures, "MainViewportPolygonVisibility2D scene should exist for editor placement.")
	_expect(load(POLYGON_VISIBILITY_PATH) != null, failures, "MainViewportPolygonVisibility2D script should load.")
	_expect(load(POLYGON_VISIBILITY_SCENE_PATH) != null, failures, "MainViewportPolygonVisibility2D scene should load.")
	var polygon_source := _read_text(POLYGON_VISIBILITY_PATH)
	_expect(polygon_source.begins_with("@tool"), failures, "MainViewportPolygonVisibility2D should run as a tool script.")
	_expect(polygon_source.contains("class_name MainViewportPolygonVisibility2D"), failures, "Polygon visibility should have its own class_name.")
	_expect(polygon_source.contains("@export var polygon"), failures, "Polygon visibility should expose editable polygon points.")
	_expect(polygon_source.contains("draw_polyline"), failures, "Polygon visibility should draw its debug polygon in the editor.")
	_expect((polygon_source + base_source).contains("visibility_state_changed"), failures, "Polygon visibility should emit the same state change signal as MainViewportVisibility2D.")


func _test_player_visibility_footprint_contract(failures: Array[String]) -> void:
	var player_scene := _read_text(PLAYER_SCENE_PATH)
	_expect(player_scene.contains("rect = Rect2(-11.06, -40.265, 20.885, 40.075)"), failures, "Player MainViewportVisibility2D should keep the authored body observation ellipse; offscreen monitor resizing must not change visibility detection.")
	_expect(player_scene.contains("shape_mode = 2"), failures, "Player MainViewportVisibility2D should remain an ellipse.")


func _test_checkpoint_area_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(CHECKPOINT_PATH), failures, "StageCheckpointArea script should exist.")
	if not ResourceLoader.exists(CHECKPOINT_PATH):
		return
	var source := _read_text(CHECKPOINT_PATH)
	_expect(not source.contains("SaveSystem"), failures, "StageCheckpointArea should only update local checkpoint state, not write game saves.")
	_expect(source.contains("checkpoint_id"), failures, "StageCheckpointArea should expose a checkpoint_id for per-stage trigger counts.")
	_expect(source.contains("safe_spawn_path"), failures, "StageCheckpointArea should optionally save an authored safe spawn marker instead of the player's dangerous overlap position.")
	_expect(not source.contains("one_shot"), failures, "StageCheckpointArea should refresh the checkpoint on every entry, not disable itself after first trigger.")
	_expect(source.contains("record_checkpoint"), failures, "StageCheckpointArea should record trigger count through LevelModule.")

	var checkpoint := Area2D.new()
	checkpoint.set_script(load(CHECKPOINT_PATH))
	var safe_spawn := Marker2D.new()
	safe_spawn.name = "SafeSpawn"
	checkpoint.add_child(safe_spawn)
	var player := PlayerComponent.new()
	PlayerModule.new()
	var level := LevelModule.new()
	level.current_level_id = 1

	root.add_child(checkpoint)
	safe_spawn.global_position = Vector2(640.0, 128.0)
	checkpoint.set("safe_spawn_path", NodePath("SafeSpawn"))
	player.global_position = Vector2(123.0, 456.0)
	checkpoint.call("_on_body_entered", player)
	player.global_position = Vector2(222.0, 333.0)
	checkpoint.call("_on_body_entered", player)

	_expect(PlayerModule.instance.position == safe_spawn.global_position, failures, "StageCheckpointArea should prefer the authored safe spawn marker over the player's overlap position.")
	_expect(level.get_checkpoint_trigger_count(1, &"checkpoint") == 2, failures, "StageCheckpointArea should record every checkpoint entry in LevelModule.")
	checkpoint.queue_free()
	player.free()


func _test_level_module_stage_state_contract(failures: Array[String]) -> void:
	var source := _read_text(LEVEL_MODULE_PATH)
	_expect(not source.contains("_stage_states"), failures, "LevelModule should store per-stage runtime state inside the existing levels records.")
	_expect(not source.contains('"stage_states"'), failures, "LevelModule collect_data should not create a second top-level stage_states payload.")
	_expect(source.contains("record_checkpoint"), failures, "LevelModule should expose record_checkpoint().")
	_expect(source.contains("get_checkpoint_trigger_count"), failures, "LevelModule should expose checkpoint trigger counts.")
	_expect(source.contains("mark_stage_intro_seen"), failures, "LevelModule should store whether a stage intro has finished.")

	var level := LevelModule.new()
	level.current_level_id = 1
	level.record_checkpoint(1, &"walk_edge", Vector2(12.0, 34.0))
	level.record_checkpoint(1, &"walk_edge", Vector2(56.0, 78.0))
	level.mark_stage_intro_seen(1)
	var collected := level.collect_data()
	var level_record := (collected["levels"] as Dictionary).get("1", {}) as Dictionary
	_expect(level_record.has("state"), failures, "LevelModule should keep stage runtime data under levels[level_id].state.")
	_expect(not collected.has("stage_states"), failures, "LevelModule should not save a separate stage_states dictionary.")
	var loaded := LevelModule.new()
	loaded.apply_data(collected)

	_expect(loaded.get_checkpoint_trigger_count(1, &"walk_edge") == 2, failures, "LevelModule should persist checkpoint trigger counts.")
	_expect(loaded.get_stage_checkpoint_position(1) == Vector2(56.0, 78.0), failures, "LevelModule should persist the latest stage checkpoint position.")
	_expect(loaded.has_seen_stage_intro(1), failures, "LevelModule should persist finished stage intros.")


func _test_stage1_walk_edge_uses_checkpoint(failures: Array[String]) -> void:
	var source := _read_text(STAGE1_PATH)
	_expect(source.contains("path=\"%s\"" % CHECKPOINT_PATH), failures, "Stage1 scene should reference StageCheckpointArea.")
	_expect(source.contains("[node name=\"WalkEdgeArea\""), failures, "Stage1 scene should keep the WalkEdgeArea node.")
	_expect(source.contains("script = ExtResource(\"7_checkpoint\")"), failures, "Stage1 WalkEdgeArea should use StageCheckpointArea.")
	_expect(source.contains("checkpoint_id = &\"walk_edge\""), failures, "Stage1 WalkEdgeArea should record counts under the walk_edge checkpoint id.")


func _test_stage2_checkpoint_camera_pause_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE2_SCRIPT_PATH)
	_expect(source.contains("OnCheckpointCameraSafetyEntered") and source.contains("Area2D checkpoint"), failures, "Stage2 checkpoint camera safety should know which checkpoint fired.")
	_expect(source.contains("checkpoint.Get(\"trigger_count\")") and source.contains("triggerCount != 1"), failures, "Stage2 should force camera pause off only on the first trigger of each checkpoint.")
	_expect(source.contains("ForceCameraPauseOffForStage2Flow"), failures, "Stage2 should keep the first-checkpoint safety force-pause-off helper.")
	_expect(not source.contains("checkpoint_id") or source.contains("trigger_count"), failures, "Stage2 checkpoint safety should use the checkpoint's recorded trigger count, not disable the checkpoint itself.")


func _test_stage1_first_entry_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE1_SCRIPT_PATH)
	var dialogue_source := _read_text(STAGE1_DIALOGUE_PATH)
	var player_scene := _read_text(PLAYER_SCENE_PATH)
	_expect(load(STAGE1_SCRIPT_PATH) != null, failures, "Stage1 script should load while extending the C# BaseStage.")
	_expect(source.contains("RunFirstEntrySequenceAsync"), failures, "Stage1 should own an explicit first-entry sequence.")
	_expect(source.contains("player.GlobalPosition = _aniMarkPoint.GlobalPosition"), failures, "Stage1 first entry should teleport the player to AniMarkPoint.")
	_expect(source.contains("SetPlayerGravityEnabled(false)"), failures, "Stage1 first entry should disable gravity before the start animation.")
	_expect(source.contains("SetPlayerInputEnabled(false)"), failures, "Stage1 first entry should keep player input disabled until the start dialogue ends.")
	_expect(source.contains("animation_finished"), failures, "Stage1 should wait for the start animation before letting the player fall.")
	_expect(source.contains("EmitSignal(SignalName.dialogue_requested, dialogue_resource, StartDialogueTitle)"), failures, "Stage1 should request the first dialogue after the start animation.")
	_expect(source.contains("mark_stage_intro_seen"), failures, "Stage1 should mark the intro as seen after the first dialogue finishes.")
	_expect(not dialogue_source.contains("do start_ani()"), failures, "The start dialogue should not replay the start animation after Stage1 already played it.")
	_expect(player_scene.contains("&\"start\": SubResource(\"Animation_wf0cr\")"), failures, "Player AnimationPlayer should expose the authored start animation as 'start'.")


func _test_visual_spike_sprite_visibility_contract(failures: Array[String]) -> void:
	var source := _read_text(VISUAL_SPIKE_PATH)
	_expect(source.contains("@onready var sprite"), failures, "VisualSpike should keep a reference to its visual Sprite2D/Polygon2D.")
	_expect(source.contains("sprite.visible"), failures, "VisualSpike should hide only its sprite when outside the main viewport.")
	_expect(source.contains("state != MAIN_VIEWPORT_VISIBILITY_NONE"), failures, "VisualSpike should show the sprite on both partial and full viewport intersection.")


func _test_fragile_obstacle_hurtbox_contract(failures: Array[String]) -> void:
	var source := _read_text(FRAGILE_OBSTACLE_PATH)
	_expect(source.contains("GetNodeOrNull<Area2D>(\"Hurtbox2D\")") or _read_text(STAGE1_PATH).contains("[node name=\"Hurtbox\" parent=\"Mechanism/FragileObstacle2D\""), failures, "FragileObstacle2D should load cleanly with Stage1's authored Hurtbox2D child.")



func _test_stage_dialogue_request_contract(failures: Array[String]) -> void:
	var base_stage_source := _read_text(BASE_STAGE_PATH)
	var game_source := _read_text(GAME_PATH)
	var stage1_source := _read_text(STAGE1_SCRIPT_PATH)
	_expect(base_stage_source.contains("dialogue_requestedEventHandler"), failures, "BaseStage should expose a dialogue request signal.")
	_expect(game_source.contains("dialogue_requested"), failures, "Game should connect stage dialogue requests.")
	_expect(game_source.contains("Call(\"start\", dialogueResource, title"), failures, "Game should be the only stage-dialogue owner that starts ModularBalloon.")
	_expect(stage1_source.contains("WalkEdgeDialogueTitle") and stage1_source.contains("EmitSignal(SignalName.dialogue_requested"), failures, "Stage1 should request walk_edge dialogue through BaseStage.")
	_expect(not stage1_source.contains("ModularBalloon"), failures, "Stage1 should not know about ModularBalloon.")
	_expect(not stage1_source.contains("get_parent().get_node"), failures, "Stage1 should not fetch parent UI nodes directly.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
