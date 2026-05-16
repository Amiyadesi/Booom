extends SceneTree

const PROJECT_FILE := "res://project.godot"
const PLAYER_SOURCE := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const STAGE3_SOURCE := "res://scripts/csharp/Game/Stage/Stage3.cs"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE3_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage3.dialogue"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const VISUAL_BLOCK_SOURCE := "res://scripts/csharp/StageOrgan/Visibility/VisualBlock2D.cs"
const WINDOW_MANAGER_SOURCE := "res://scripts/csharp/CoreOrgan/Window/WindowManager.cs"
const WINDOW_ALIGN_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowAlignTarget.cs"
const WINDOW_CALCULATOR_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowCalculator.cs"
const STAGE3_GATE_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/Stage3MechanismGate.cs"
const STAGE3_GATE_SCENE := "res://scenes/StageOrgan/Interactables/stage3_mechanism_gate.tscn"
const WINDOW_ALIGNMENT_GATE_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowAlignmentGate.cs"
const WINDOW_ALIGNMENT_GATE_SCENE := "res://scenes/StageOrgan/Interactables/window_alignment_gate.tscn"
const MECHANISM_BUTTON_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/MechanismButton2D.cs"
const WINDOW_MANAGER_SCENE := "res://scenes/Game/window_manager_shell.tscn"
const OBSERVATION_BLIND_ZONE_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/ObservationBlindZone.cs"
const MECHANISM_BUTTON_SCENE := "res://scenes/StageOrgan/Interactables/mechanism_button_2d.tscn"
const GAME_DOOR_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/GameDoor.cs"
const CAMERA_VIEWPORT_SIZE := Vector2(1280, 720)
const STAGE3_CAMERA_ZOOM := Vector2(2, 2)
const PHANTOM_CAMERA_SIMPLE_FOLLOW := 2
const STAGE3_ALIGN_TARGET_RECT := Rect2i(Vector2i(96, 160), Vector2i(1280, 720))
const STAGE3_PUZZLE3_RESIZED_SIZE := Vector2i(1440, 720)
const STAGE3_CALCULATOR_TARGET_RECT := Rect2i(Vector2i(96, 40), Vector2i(1280, 960))
const STAGE3_FINAL_PREVIEW_SIZE := Vector2i(1920, 1080)
const STAGE3_FINAL_COMPRESSED_RECT := Rect2i(Vector2i(1056, 0), Vector2i(320, 180))
const STAGE3_MAIN_FLOOR_Y := 632.0
const STAGE3_GATE_TOP_MAX_Y := 360.0
const STAGE3_BUTTON_MAX_Y := 596.0

const STAGE3_TITLES := [
	"stage3_t01_arrival",
	"stage3_t03_squeeze_first",
	"stage3_t04_stand_again",
	"stage3_t05_window_align",
	"stage3_t06_window_calculator",
	"stage3_d01_die2",
	"stage3_d01_die3",
	"stage3_d02_die5_snark",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_input_contract(failures)
	_test_player_window_expand_contract(failures)
	_test_stage3_script_contract(failures)
	_test_dialogue_contract(failures)
	await _test_stage3_scene_contract(failures)
	await _test_stage3_mechanism_trigger_runtime(failures)
	await _test_window_expand_runtime(failures)
	await process_frame

	if failures.is_empty():
		print("STAGE3_FINAL_COMPRESSION_CONTRACT_OK")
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
	_expect(not source.contains("OnAbilityUnlockBodyEntered"), failures, "Stage3 should no longer own the F-key ability unlock trigger.")
	_expect(not source.contains("WindowExpandUnlockedFlag"), failures, "Stage3 should not write the window_expand_unlocked flag.")
	_expect(not source.contains("unlock_window_expand"), failures, "Stage3 should not call PlayerComponent.unlock_window_expand; Stage4 owns that unlock.")
	_expect(source.contains("stage3_death_count") and source.contains("stage3_d02_die5_snark"), failures, "Stage3 should own stage-local death encouragement and snark dialogue.")
	_expect(source.contains("dialogue_requested"), failures, "Stage3 should request authored dialogue through BaseStage dialogue_requested.")
	_expect(not source.contains("OnDialogueFinished"), failures, "Stage3 should not keep an empty dialogue_finished callback.")
	_expect(source.contains("get_stage_flag") and source.contains("set_stage_flag"), failures, "Stage3 dialogues should be one-shot LevelModule stage flags.")
	_expect(source.contains("public override void exit()") and source.contains("EndFinalCompressionTemporaryWindowEffect"), failures, "Stage3 should restore its final compression temporary effect when the stage exits or the player dies.")
	_expect(source.contains("AudioCues.Play(AudioCue.WindowAlignSuccess)") and source.contains("AudioCues.Play(AudioCue.WindowResize)"), failures, "Stage3 puzzle beats should keep short audio feedback for solved states and compression pressure.")
	_expect(source.contains("AudioCues.StartLoop(AudioCue.SqueezePressureLoop, FinalCompressionLoopKey") and source.contains("AudioCues.StopLoop(FinalCompressionLoopKey"), failures, "Stage3 final compression should use AudioCues keyed loop start/stop.")
	_expect(source.contains("final_compression_duration_seconds") and source.contains("final_compression_steps"), failures, "Stage3 final compression timing should be exported for tuning.")
	_expect(source.contains("RunFinalCompressionAsync") and source.contains("InterpolateEdges"), failures, "Stage3 final compression should preview-expand, then compress gradually instead of applying one jump.")
	_expect(source.contains("FinalCompressionSqueezeEdges") and source.contains("begin_temporary_edges") and source.contains("end_temporary_edges"), failures, "Stage3 final compression should use temporary WindowBoundsManager edges only.")
	_expect(source.contains("final_compression_preview_size = new(1920, 1080)") and source.contains("final_compression_preview_hold_seconds"), failures, "Stage3 final compression should start by expanding to a 1920x1080 preview window before squeezing down.")
	_expect(source.contains("final_compression_left = -480") and source.contains("final_compression_right = -480"), failures, "Stage3 final compression should squeeze width down to observation-window scale from 1280x960.")
	_expect(source.contains("final_compression_top = -390") and source.contains("final_compression_bottom = -390"), failures, "Stage3 final compression should squeeze height down to observation-window scale from 1280x960.")
	_expect(source.contains("Puzzle3ResizeButton") and source.contains("ShowPuzzle3RandomAlignmentFrame"), failures, "Stage3 first gate should be driven by a single resize button plus a door-front random overlay frame.")
	_expect(source.contains("reset_final_compression_for_retry") and source.contains("reset_button"), failures, "Stage3 should reset one-shot compression buttons after death/retry so the trap can trigger again.")
	_expect(source.contains("CameraPausePointPath") and source.contains("BeginFinalCompressionCameraLock") and source.contains("_finalCompressionCameraTween"), failures, "Stage3 final compression should tween the paused GameCamera to the authored CameraPausePoint.")
	_expect(source.contains("EdgesForTargetRect") and source.contains("FinalCompressionUpperRightSqueezeEdges"), failures, "Stage3 final compression should convert a lower-left-to-upper-right target rect into temporary edges.")
	_expect(source.contains("register_phase3_respawn_provider") and source.contains("clear_phase3_respawn_provider") and source.contains("get_phase3_respawn_position"), failures, "Stage3 should provide a compression-only respawn override before the start trigger.")
	_expect(source.contains("commit_current_edges_permanent"), failures, "Stage3 calculator alignment should commit the previewed window increase permanently for Stage3.")
	_expect(source.contains("show_alignment_zone") and source.contains("hide_alignment_zone"), failures, "Stage3 should create root-window alignment zones through WindowManager.")
	_expect(source.contains("SetDeferred(Area2D.PropertyName.Monitoring") and source.contains("SetDeferred(Area2D.PropertyName.Monitorable"), failures, "Stage3 should defer Area2D monitoring changes when enabling hazards/gates from mechanism signals.")
	_expect(not source.contains("SetMechanicPrompt") and not source.contains("FinalCompressionActivePrompt") and not source.contains("CalculatorFailedPrompt"), failures, "Stage3 should not explain puzzle state through explicit tooltips; use authored layout, feedback, and dialogue instead.")
	for title in STAGE3_TITLES:
		_expect(source.contains(title), failures, "Stage3.cs should reference dialogue title: %s" % title)

	var window_manager_source := _read_text(WINDOW_MANAGER_SOURCE)
	_expect(window_manager_source.contains("show_alignment_zone") and window_manager_source.contains("hide_alignment_zone") and window_manager_source.contains("get_alignment_zone_rect"), failures, "WindowManager should expose root-window alignment zone APIs.")
	var window_manager_scene := _read_text(WINDOW_MANAGER_SCENE)
	_expect(window_manager_scene.contains("alignment_zone_scene") and window_manager_scene.contains("window_alignment_zone.tscn"), failures, "WindowManagerShell should explicitly instance the authored root-window alignment zone prefab.")
	var align_source := _read_text(WINDOW_ALIGN_SOURCE)
	_expect(align_source.contains("alignment_zone_id") and align_source.contains("get_alignment_zone_rect"), failures, "WindowAlignTarget should support WindowManager alignment zone ids.")
	var calculator_source := _read_text(WINDOW_CALCULATOR_SOURCE)
	_expect(calculator_source.contains("preview_restore_after_seconds") and calculator_source.contains("success_effect_id") and calculator_source.contains("success_edges"), failures, "WindowCalculator should export preview/permanent success tuning parameters.")
	var button_source := _read_text(MECHANISM_BUTTON_SOURCE)
	_expect(button_source.contains("PulseVisualRoot") and button_source.contains("targetScale") and button_source.contains("TweenProperty(plate"), failures, "MechanismButton2D should juice button presses with plate travel/squash tweens instead of only recoloring.")
	var gate_source := _read_text(STAGE3_GATE_SOURCE)
	_expect(gate_source.contains("PulseLockCore") and gate_source.contains("overshoot") and gate_source.contains("StatusLampTopLeft"), failures, "Stage3MechanismGate should juice gate state changes with lock/light pulses and panel overshoot.")
	var button_scene := _read_text(MECHANISM_BUTTON_SCENE)
	_expect(button_scene.contains("collision_layer = 0") and button_scene.contains("collision_mask = 2"), failures, "MechanismButton2D prefab should listen for the player layer so Stage3 calculator/compression buttons trigger in play.")
	_expect(button_scene.contains("name=\"Visual\"") and button_scene.contains("name=\"Base\"") and button_scene.contains("name=\"Plate\"") and button_scene.contains("name=\"StatusLight\"") and not button_scene.contains("name=\"CableGlow\""), failures, "MechanismButton2D prefab should keep authored pressure-plate visuals without restoring the removed CableGlow clutter.")
	_expect(button_scene.contains("cable_glow_path = NodePath(\"\")"), failures, "MechanismButton2D prefab should leave the optional cable glow path unassigned when no CableGlow visual is authored.")
	var door_source := _read_text(GAME_DOOR_SOURCE)
	_expect(door_source.contains("show_door_art") and door_source.contains("ApplyDoorArtVisibility"), failures, "GameDoor should let return/spawn anchor doors hide the large elevator art.")
	_expect(door_source.contains("lock_player_on_transition") and door_source.contains("set_dialogue_control_locked"), failures, "GameDoor should lock player input immediately after interact until stage travel begins.")


func _test_dialogue_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE3_DIALOGUE)
	_expect(not source.is_empty(), failures, "stage3.dialogue should exist.")
	_expect(ResourceLoader.exists(STAGE3_DIALOGUE), failures, "stage3.dialogue should be importable.")
	_expect(not source.contains("window_expand_unlock"), failures, "Stage3 dialogue should not keep the F unlock title.")
	_expect(not source.contains("按住 F") and not source.contains("用 F"), failures, "Stage3 dialogue should not teach F; Stage4 owns the F unlock.")
	for title in STAGE3_TITLES:
		_expect(source.contains("~ %s" % title), failures, "stage3.dialogue should expose title: %s" % title)


func _test_stage3_scene_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE3_SCENE)
	_expect(source.contains("dialogue_resource = ExtResource"), failures, "stage3.tscn should assign dialogue_resource.")
	_expect(not source.contains("window_resize_button_2d.tscn"), failures, "Stage3 should remove the unused old WindowSqueezePlate resource dependency.")
	_expect(not source.contains("stage3_entry"), failures, "Stage3 should not reintroduce the wrong stage3_entry door naming.")
	_expect(source.contains("Stage4Door") and source.contains("target_stage_id = 4"), failures, "Stage3 should now expose the Stage4 route from its current end platform.")
	_expect(not source.contains("BlindObservationArea") and not source.contains("BridgeBlindZone"), failures, "Stage3 playable scene should remove the blind observation bridge placement.")
	_expect(not source.contains("ProjectedObservationBridge") and not source.contains("observation_anchor.tscn"), failures, "Stage3 should not use the Stage2 projected-observation bridge pattern.")
	_expect(not source.contains("ObservationBlock") and not source.contains("FinalCompression/SidePath"), failures, "Stage3 should remove standalone visibility-block side-path puzzle remnants.")
	_expect(not source.contains("AbilityUnlockZone"), failures, "Stage3 should not include an authored F ability unlock area.")
	_expect(not source.contains("FExpandPrompt") and not source.contains("F：扩展窗口"), failures, "Stage3 should not present F expand prompts.")
	_expect(not source.contains("Puzzle1_WindowExpand"), failures, "Stage3 should not keep the old standalone F-window puzzle container.")
	_expect(ResourceLoader.exists(VISUAL_BLOCK_SOURCE), failures, "VisualBlock2D source should exist for Stage3 visibility block puzzle.")
	_expect(ResourceLoader.exists(WINDOW_ALIGN_SOURCE), failures, "WindowAlignTarget source should exist for Stage3 alignment puzzle.")
	_expect(ResourceLoader.exists(WINDOW_CALCULATOR_SOURCE), failures, "WindowCalculator source should exist for Stage3 calculator puzzle.")
	_expect(ResourceLoader.exists(STAGE3_GATE_SOURCE) and ResourceLoader.exists(STAGE3_GATE_SCENE), failures, "Stage3 should use an authored tscn mechanism gate instead of TileMap/StaticBody gates.")
	_test_stage3_gate_scene_visual_contract(failures)
	var alignment_gate_scene_source := _read_text(WINDOW_ALIGNMENT_GATE_SCENE)
	_expect(not alignment_gate_scene_source.contains("PlayerHintTrigger") and not alignment_gate_scene_source.contains("RectangleShape2D_trigger"), failures, "WindowAlignmentGate prefab should not keep the unused invisible hint trigger.")
	_expect(ResourceLoader.exists(WINDOW_ALIGNMENT_GATE_SOURCE) and ResourceLoader.exists(WINDOW_ALIGNMENT_GATE_SCENE), failures, "Stage3 should provide a reusable WindowAlignmentGate.tscn scene.")
	_expect(not source.contains("StaticBody2D"), failures, "Stage3 scene should not contain StaticBody2D greybox mechanisms.")

	var packed := load(STAGE3_SCENE) as PackedScene
	_expect(packed != null, failures, "stage3.tscn should load.")
	if packed == null:
		return

	var stage := packed.instantiate()
	_expect(stage.get("dialogue_resource") != null, failures, "Stage3 root should expose stage3.dialogue as dialogue_resource.")
	_test_stage3_camera_contract(stage, failures)

	var return_door := stage.get_node_or_null("Mechanism/Door")
	_expect(return_door != null, failures, "Stage3 should keep the stage3_enter return door.")
	if return_door != null:
		_expect(return_door.get("door_id") == &"stage3_enter", failures, "Stage3 return door id should be stage3_enter.")
		_expect(int(return_door.get("target_stage_id")) == 2, failures, "Stage3 return door should target Stage2.")
		_expect(return_door.get("target_door_id") == &"stage2_end", failures, "Stage3 return door should target stage2_end.")
		_expect(return_door.get("show_door_art") == false, failures, "Stage3 return/spawn anchor door should hide the large elevator art so it does not appear as a false new door.")

	var stage4_door := stage.get_node_or_null("Mechanism/Stage4Door")
	_expect(stage4_door != null, failures, "Stage3 should contain Stage4Door.")
	if stage4_door != null:
		_expect(stage4_door.get("door_id") == &"stage3_end", failures, "Stage3 final door id should be stage3_end.")
		_expect(int(stage4_door.get("target_stage_id")) == 4, failures, "Stage3 final door should target Stage4.")
		_expect(stage4_door.get("target_door_id") == &"stage4_enter", failures, "Stage3 final door should target Stage4 enter.")
		_expect(stage4_door.get("show_door_art") == true, failures, "Stage3 final Stage4Door should keep the visible elevator art.")

	_expect(stage.get_node_or_null("TileLayer") is Node2D, failures, "Stage3 should group authored tile layers under TileLayer.")
	_expect(stage.get_node_or_null("Mechanism") is Node2D, failures, "Stage3 should group doors, triggers, and puzzle mechanisms under Mechanism.")

	var tile_map := stage.get_node_or_null("TileLayer/TileMapLayer") as TileMapLayer
	var bg_layer := stage.get_node_or_null("TileLayer/BgLayer") as TileMapLayer
	var bg_layer2 := stage.get_node_or_null("TileLayer/BgLayer2") as TileMapLayer
	_expect(tile_map != null and tile_map.collision_enabled, failures, "Stage3 should keep a collision-enabled terrain TileMapLayer.")
	_expect(bg_layer != null and not bg_layer.collision_enabled, failures, "Stage3 should add a non-collision TileMap background layer.")
	_expect(bg_layer2 != null and not bg_layer2.collision_enabled, failures, "Stage3 should keep a non-collision secondary TileMap background layer.")
	_expect(tile_map != null and tile_map.get_used_cells().size() >= 500, failures, "Stage3 terrain TileMap should be filled beyond the earlier 40-cell placeholder.")
	_expect(bg_layer != null and bg_layer.get_used_cells().size() >= 1000, failures, "Stage3 background TileMap should contain full authored wall coverage, not a 40-cell placeholder.")
	_expect(bg_layer2 != null and bg_layer2.get_used_cells().size() >= 4, failures, "Stage3 secondary background TileMap should contain authored accent coverage.")
	if tile_map != null and bg_layer != null and stage4_door is Node2D:
		var terrain_bounds := _tilemap_world_bounds(tile_map)
		var bg_bounds := _tilemap_world_bounds(bg_layer)
		var stage4_door_x := (stage4_door as Node2D).global_position.x
		_expect(terrain_bounds.end.x >= stage4_door_x + 256.0, failures, "Stage3 terrain shell should extend past Stage4Door instead of ending before final compression.")
		_expect(bg_bounds.end.x >= stage4_door_x + 128.0, failures, "Stage3 background wall should extend through the Stage4Door area.")
		_expect(tile_map.get_cell_source_id(Vector2i(104, 10)) == -1 and tile_map.get_cell_source_id(Vector2i(105, 10)) == -1, failures, "Stage3 old right wall should be opened so final compression is inside the authored shell.")

	for path in ["Puzzle3_WindowAlign", "Puzzle4_WindowCalculator", "FinalCompression"]:
		_expect(stage.get_node_or_null("Mechanism/%s" % path) != null, failures, "Stage3 should contain authored puzzle container: %s" % path)
	var lab_decor := stage.get_node_or_null("Mechanism/Stage3LabDecor")
	_expect(lab_decor != null, failures, "Stage3 may keep a small authored lab decor container, but it should not drive gameplay.")
	if lab_decor != null:
		_expect(_count_descendants_of_type(lab_decor, "Line2D") <= 3, failures, "Stage3LabDecor should stay sparse and avoid naked debug-line clutter.")
		_expect(_count_descendants_of_type(lab_decor, "Polygon2D") <= 3, failures, "Stage3LabDecor should keep only a few broad panels, not stacked black blocks.")
	var light_layer := stage.get_node_or_null("Stage3LightLayer") as CanvasItem
	_expect(light_layer != null and light_layer.z_index <= 0, failures, "Stage3 guide lights should sit behind gameplay mechanisms, not cover platforms and hazards.")
	_expect(stage.get_node_or_null("Puzzle2_LaserSequence") == null, failures, "Laser sequence should not remain a standalone Stage3 puzzle container.")

	var prompts := stage.get_node_or_null("Mechanism/KeyPrompts") as CanvasItem
	_expect(prompts == null, failures, "Stage3 should delete permanent on-scene mechanic prompt labels.")
	for forbidden_text in ["F：扩展窗口", "用 F 撑回去", "压缩开始后", "右键激光", "对齐窗口轮廓", "计算临时窗口高度"]:
		_expect(_find_visible_label_with_text(stage, forbidden_text, true) == null, failures, "Stage3 should not keep visible debug/prompt text: %s" % forbidden_text)

	_expect(stage.get_node_or_null("Mechanism/Checkpoints/CP_Ability") == null, failures, "Stage3 should not keep an ability checkpoint for F unlock.")
	_expect(stage.get_node_or_null("Mechanism/Checkpoints/CP_WindowAlign") is Area2D, failures, "Stage3 should include a later puzzle checkpoint.")
	_expect(stage.get_node_or_null("Mechanism/Checkpoints/CP_FinalCompression") is Area2D, failures, "Stage3 should checkpoint before the final compression section.")

	for terrain_path in [
		"ArrivalPlatform",
		"Mechanism/FinalCompression/PreSqueezePlatform",
		"Mechanism/FinalCompression/MidJumpPlatform",
		"Mechanism/FinalCompression/HighJumpPlatform",
		"Mechanism/FinalCompression/ExitPlaceholderPlatform",
		"Mechanism/FinalCompression/LandingPlatform",
		"Mechanism/Puzzle3_WindowAlign/AlignLandingPlatform",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPlatform",
	]:
		_expect(stage.get_node_or_null(terrain_path) == null, failures, "Stage3 terrain should be TileMap-authored, not greybox node: %s" % terrain_path)

	var squeeze := stage.get_node_or_null("Mechanism/FinalCompression/WindowSqueezePlate")
	_expect(squeeze == null, failures, "FinalCompression should remove the old WindowSqueezePlate so CompressionStartTrigger is the only shrink trigger.")

	var laser_platform := stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform")
	var laser_state := stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform/EyeObservedState")
	var laser_teleport_id: Variant = ""
	if laser_state != null:
		laser_teleport_id = laser_state.get("teleport_point_id")
	if String(laser_teleport_id).is_empty() and laser_platform != null:
		laser_teleport_id = laser_platform.get("teleport_point_id")
	_expect(String(laser_teleport_id) == "stage3_laser_seq", failures, "Stage3 laser sequence platform should be embedded inside final compression.")
	var laser_sequence := stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence")
	_expect(_count_eye_platforms_with_id(laser_sequence, "stage3_laser_seq") >= 2, failures, "FinalCompression should use at least two eye platforms so the climb reads as a staged lower-left to upper-right route.")
	_expect(stage.get_node_or_null("Mechanism/BlindObservationArea/BridgeBlindZone") == null, failures, "Stage3 should not keep the removed blind-zone bridge placement.")
	for point_name in ["PointA", "PointB", "PointC"]:
		_expect(stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence/LaserSequencePoints/%s" % point_name) is Marker2D, failures, "FinalCompression should include sequential laser teleport point %s." % point_name)
	var point_a := _node_position(stage, "Mechanism/FinalCompression/LaserSequence/LaserSequencePoints/PointA")
	var point_c := _node_position(stage, "Mechanism/FinalCompression/LaserSequence/LaserSequencePoints/PointC")
	_expect(point_a.y != INF and point_c.y != INF and point_a.y - point_c.y >= 320.0, failures, "FinalCompression laser sequence should climb from the lower-left guide to the upper-right guide without pinning the whole route to the ceiling.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/ObservationBlock") == null, failures, "Puzzle3 should remove the standalone visibility block side-route.")
	var align_gate := stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate")
	_expect(align_gate != null and bool(align_gate.get("show_alignment_zone_on_ready")) == false, failures, "Puzzle3 first alignment frame should appear only after the single resize button and door-front trigger, not on scene ready.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/Puzzle3ResizeButton") is MechanismButton2D, failures, "Puzzle3 first gate should include a single authored resize button before the door.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/FrameSpawnTrigger") is Area2D, failures, "Puzzle3 first gate should include a door-front trigger that spawns the random root overlay frame.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget") is WindowAlignTarget, failures, "Puzzle3 should instance WindowAlignTarget inside the reusable WindowAlignmentGate scene.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget/Glow") == null, failures, "Puzzle3 should not keep a world-space alignment glow; the target belongs to the root window overlay.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowCalculator") is WindowCalculator, failures, "Puzzle4 should instance WindowCalculator.")
	var calculator := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowCalculator") as WindowCalculator
	if calculator != null:
		var required := calculator.required_combination
		_expect(required.size() == 3 and required[0] == &"B" and required[1] == &"C" and required[2] == &"E", failures, "Puzzle4 calculator should require B+C+E.")
		calculator.press_button(&"B")
		calculator.press_button(&"C")
		calculator.press_button(&"E")
		var calculator_edges := calculator.get_current_edges()
		_expect(int(calculator_edges.get("left", 0)) == 0 and int(calculator_edges.get("right", 0)) == 0 and int(calculator_edges.get("top", 0)) == 120 and int(calculator_edges.get("bottom", 0)) == 120, failures, "Puzzle4 calculator B+C+E should expand only top/bottom by 120px each.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionStartTrigger") is MechanismButton2D, failures, "FinalCompression should include a real compression start trigger.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionReleaseSwitch") is MechanismButton2D, failures, "FinalCompression should include a real release switch.")
	var compression_respawn := stage.get_node_or_null("Mechanism/FinalCompression/CompressionRespawnPoint") as Marker2D
	_expect(compression_respawn != null, failures, "FinalCompression should include an explicit respawn marker before the compression trigger.")
	for mechanism_path in [
		"Mechanism/FinalCompression/CompressionStartTrigger",
		"Mechanism/FinalCompression/CompressionReleaseSwitch",
		"Mechanism/Puzzle3_WindowAlign/Puzzle3ResizeButton",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonA",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonB",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonC",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonD",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonE",
	]:
		var button := stage.get_node_or_null(mechanism_path) as Area2D
		_expect(button != null and int(button.collision_layer) == 0 and int(button.collision_mask) == 2, failures, "Stage3 mechanism button should listen for player layer: %s." % mechanism_path)
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/PressureHazards/SpikeA") != null, failures, "FinalCompression should include front spike pressure.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionCorridor") is Node2D, failures, "FinalCompression should include an authored visible compression corridor, not only invisible window edges.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionCorridor/LeftPressureWall") is Polygon2D, failures, "FinalCompression should show the left wall that visually squeezes the route.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionCorridor/RightPressureWall") is Polygon2D, failures, "FinalCompression should show the right wall that visually squeezes the route.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionUnderframe/LowerServiceTrench") is Polygon2D, failures, "FinalCompression should fill the lower half with quiet mechanical structure instead of leaving a blank void.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionUnderframe/UnderRouteSupportB") is Polygon2D, failures, "FinalCompression should support the climbing route with readable industrial struts.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/PressureIndicators") is Node2D, failures, "FinalCompression should include visible pressure indicators.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/PressureIndicators/WarningStripA") is Polygon2D, failures, "FinalCompression should show red pressure warning strips during the pressure beat.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/SidePath/VisualBlockA") == null, failures, "FinalCompression should not keep side-path visual blocks as a fourth puzzle.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate") != null, failures, "Puzzle3 alignment should use the reusable WindowAlignmentGate scene.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody") is Stage3MechanismGate, failures, "WindowAlignmentGate should own the authored Stage3 gate body.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody/PanelGroup/PanelUpper") is Polygon2D, failures, "Puzzle3 hard gate should use the segmented mechanical door visuals.")
	_expect(_closed_gate_blocks_route(stage, "Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody"), failures, "Puzzle3 gate should be tall enough to block the route while closed.")
	var calculator_target := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2") as WindowAlignTarget
	_expect(calculator_target != null, failures, "Puzzle4 should include a second alignment target.")
	_expect(calculator_target != null and calculator_target.target_rect == STAGE3_CALCULATOR_TARGET_RECT, failures, "Puzzle4 calculator target should be a 1280x960 root-overlay rect.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2/Glow") == null, failures, "Puzzle4 should not keep a world-space calculator alignment glow.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/ButtonsVisual") == null, failures, "Puzzle4 should remove loose colored button marker polygons.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorPanel") is Node2D, failures, "Puzzle4 should place calculator buttons inside an authored panel.")
	for readout_path in [
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonAEffect",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonBEffect",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonCEffect",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonDEffect",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonEEffect",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/AccumulatorReadout",
	]:
		_expect(stage.get_node_or_null(readout_path) is Label, failures, "Puzzle4 calculator should display window delta readout: %s." % readout_path)
	var button_a_readout := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonAEffect") as Label
	var button_b_readout := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/ButtonBEffect") as Label
	_expect(button_a_readout != null and button_a_readout.text.contains("W+") and button_a_readout.text.contains("L+"), failures, "Calculator ButtonA readout should show horizontal/left window growth.")
	_expect(button_b_readout != null and button_b_readout.text.contains("H+") and button_b_readout.text.contains("T+"), failures, "Calculator ButtonB readout should show vertical/top window growth.")
	var calculator_panel_back := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/PanelBack") as Polygon2D
	var calculator_panel_bounds := _polygon_local_bounds(calculator_panel_back)
	_expect(calculator_panel_bounds.size.y > 0.0 and calculator_panel_bounds.size.y <= 240.0, failures, "Puzzle4 calculator panel should be a grounded console, not a huge black wall slab.")
	_expect(calculator_panel_bounds.size.x <= 1120.0, failures, "Puzzle4 calculator panel may group the buttons, but should not swallow the whole screen as a greybox backdrop.")
	for button_name in ["ButtonA", "ButtonB", "ButtonC", "ButtonD", "ButtonE"]:
		_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/%s" % button_name) is MechanismButton2D, failures, "Puzzle4 should include mechanism %s." % button_name)
		_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/%s/Visual/Plate" % button_name) is Polygon2D, failures, "Puzzle4 mechanism %s should have a pressure-plate visual." % button_name)
		_expect(_node_position(stage, "Mechanism/Puzzle4_WindowCalculator/Buttons/%s" % button_name).y <= STAGE3_BUTTON_MAX_Y, failures, "Puzzle4 mechanism %s should sit on a visible pedestal above the floor, not be buried in terrain." % button_name)
	_expect(_minimum_distance_between_children(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons")) >= 150.0, failures, "Puzzle4 calculator buttons should have at least 150px between centers.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorGate") is Stage3MechanismGate, failures, "Puzzle4 calculator should control the authored Stage3 gate scene.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorGate/PanelGroup/PanelUpper") is Polygon2D, failures, "Puzzle4 calculator gate should use the segmented mechanical door visuals.")
	_expect(_closed_gate_blocks_route(stage, "Mechanism/Puzzle4_WindowCalculator/CalculatorGate"), failures, "Puzzle4 calculator gate should be tall enough to block the route while closed.")

	for path in ["Mechanism/DialogueTriggers/T03_SqueezeFirst", "Mechanism/DialogueTriggers/T04_StandAgain", "Mechanism/DialogueTriggers/T05_WindowAlign", "Mechanism/DialogueTriggers/T06_Calculator"]:
		var area := stage.get_node_or_null(path) as Area2D
		_expect(area != null, failures, "%s should be an Area2D dialogue trigger." % path)
		_expect(area != null and int(area.collision_mask) == 2, failures, "%s should listen for the player collision layer." % path)
		_expect(area != null and area.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "%s should have an authored CollisionShape2D." % path)

	var align_x := _node_x(stage, "Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget")
	var align_button_x := _node_x(stage, "Mechanism/Puzzle3_WindowAlign/Puzzle3ResizeButton")
	var calculator_x := _node_x(stage, "Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2")
	var compression_x := _node_x(stage, "Mechanism/FinalCompression/CompressionStartTrigger")
	var compression_respawn_x := _node_x(stage, "Mechanism/FinalCompression/CompressionRespawnPoint")
	var release_x := _node_x(stage, "Mechanism/FinalCompression/CompressionReleaseSwitch")
	var door_x := _node_x(stage, "Mechanism/Stage4Door")
	_expect(align_x < calculator_x and calculator_x < compression_x and compression_x < door_x, failures, "Stage3 flow should be window align -> calculator -> final compression -> Stage4Door.")
	_expect(align_button_x < align_x, failures, "Puzzle3 resize button should sit before the first gate alignment frame trigger.")
	_expect(calculator_x - align_x >= 800.0, failures, "Stage3 should leave a readable gap between window align and calculator beats.")
	_expect(compression_x - calculator_x >= 600.0, failures, "Stage3 should leave a readable runway before final compression.")
	_expect(release_x - compression_x >= 520.0, failures, "Stage3 final compression should have a playable pressure span before release.")
	_expect(compression_respawn_x < compression_x - 80.0, failures, "Stage3 final compression death respawn should be safely before the compression trigger, not on top of it.")
	_expect(_node_position(stage, "Mechanism/FinalCompression/CompressionStartTrigger").y <= STAGE3_BUTTON_MAX_Y, failures, "Final compression start trigger should sit on a visible pedestal above the floor.")
	_expect(_node_position(stage, "Mechanism/FinalCompression/CompressionReleaseSwitch").y <= point_c.y + 40.0, failures, "Final compression release switch should sit at the upper-right end of the laser sequence, not below it.")
	_expect(_node_position(stage, "Mechanism/FinalCompression/CompressionReleaseSwitch").y <= _node_position(stage, "Mechanism/FinalCompression/CompressionStartTrigger").y - 300.0, failures, "Final compression release should require a real lower-left to upper-right climb, not remain near the start plane.")
	_expect(_flat_final_compression_floor_samples(stage) <= 1, failures, "Final compression should break the continuous floor into a left-lower to right-upper route, not a flat hallway.")
	_expect(_node_x(stage, "Mechanism/DialogueTriggers/T03_SqueezeFirst") >= compression_x, failures, "Compression dialogue should trigger in the final compression section, not at the old early squeeze.")
	_expect(_node_x(stage, "Mechanism/FinalCompression/CompressionReleaseSwitch") < door_x, failures, "Final compression release should happen before Stage4Door.")

	stage.free()


func _test_stage3_gate_scene_visual_contract(failures: Array[String]) -> void:
	var packed := load(STAGE3_GATE_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage3 mechanism gate scene should load for visual contract.")
	if packed == null:
		return

	var gate := packed.instantiate()
	for path in [
		"RailLeft",
		"RailRight",
		"PanelGroup/PanelUpper",
		"PanelGroup/PanelLower",
		"LockCore",
		"LightStripLeft",
		"LightStripRight",
	]:
		_expect(gate.get_node_or_null(path) != null, failures, "Stage3 gate prefab should include mechanical lock visual node: %s." % path)
	gate.free()


func _test_stage3_camera_contract(stage: Node, failures: Array[String]) -> void:
	var camera_zone := stage.get_node_or_null("CameraZone")
	_expect(camera_zone != null, failures, "Stage3 should keep a CameraZone like Stage1/Stage2.")

	var pcam := stage.get_node_or_null("CameraZone/PhantomCamera2D") as Node2D
	_expect(pcam != null, failures, "Stage3 should expose a PhantomCamera2D for the long route.")
	if pcam != null:
		_expect(pcam.top_level, failures, "Stage3 PhantomCamera2D should be top_level like Stage1/Stage2 route cameras.")
		_expect(int(pcam.get("follow_mode")) == PHANTOM_CAMERA_SIMPLE_FOLLOW, failures, "Stage3 PhantomCamera2D should use SIMPLE follow mode instead of a fixed NONE camera.")
		_expect(pcam.get("zoom") == STAGE3_CAMERA_ZOOM, failures, "Stage3 PhantomCamera2D should use the shared 2x route zoom.")
		_expect(bool(pcam.get("follow_damping")), failures, "Stage3 PhantomCamera2D should keep plugin damping enabled.")
		_expect(pcam.get("follow_damping_value") == Vector2(0.22, 0.16), failures, "Stage3 PhantomCamera2D damping should match Stage1/Stage2 route cameras.")
		_expect(bool(pcam.get("lookahead")), failures, "Stage3 PhantomCamera2D should keep lookahead enabled for rightward puzzle reads.")
		_expect(bool(pcam.get("lookahead_max")), failures, "Stage3 PhantomCamera2D should cap lookahead like Stage1/Stage2.")
		_expect(pcam.get("lookahead_time") == Vector2(0.18, 0.04), failures, "Stage3 PhantomCamera2D lookahead time should match Stage1/Stage2.")
		_expect(pcam.get("lookahead_max_value") == Vector2(280, 120), failures, "Stage3 PhantomCamera2D lookahead max should match Stage1/Stage2.")
		_expect(pcam.get("limit_target") == NodePath("../Area2D/CollisionShape2D"), failures, "Stage3 PhantomCamera2D should clamp to CameraZone/Area2D/CollisionShape2D.")

	_expect(stage.get_node_or_null("CameraPausePoint") is Marker2D, failures, "Stage3 final compression should keep an authored CameraPausePoint marker.")

	var limit_shape := stage.get_node_or_null("CameraZone/Area2D/CollisionShape2D") as CollisionShape2D
	_expect(limit_shape != null, failures, "Stage3 camera limit should be authored as CameraZone/Area2D/CollisionShape2D.")
	if limit_shape == null:
		return

	var rect_shape := limit_shape.shape as RectangleShape2D
	_expect(rect_shape != null, failures, "Stage3 camera limit should use a RectangleShape2D.")
	if rect_shape == null:
		return

	var limit_rect := Rect2(limit_shape.global_position - rect_shape.size * 0.5, rect_shape.size)
	_expect(_vec2_near(limit_rect.position, Vector2(-96, -64), 0.1), failures, "Stage3 camera limit should start on the 32px grid before the entry door.")
	_expect(_vec2_near(limit_rect.end, Vector2(4608, 832), 0.1), failures, "Stage3 camera limit should end after Stage4Door while staying inside the authored shell.")

	for path in [
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget",
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody",
		"Mechanism/Puzzle4_WindowCalculator/Buttons",
		"Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorGate",
		"Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform",
		"Mechanism/FinalCompression/CompressionStartTrigger",
		"Mechanism/FinalCompression/PressureHazards",
		"Mechanism/FinalCompression/CompressionReleaseSwitch",
		"Mechanism/Stage4Door",
	]:
		var point := _node_position(stage, path)
		_expect(point.x != INF and limit_rect.has_point(point), failures, "Stage3 camera limit should cover route beat: %s." % path)

	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget", [
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget",
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody",
	], "window align")
	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2", [
		"Mechanism/Puzzle4_WindowCalculator/Buttons",
		"Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorGate",
	], "calculator")
	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/FinalCompression/CompressionStartTrigger", [
		"Mechanism/FinalCompression/CompressionStartTrigger",
		"Mechanism/FinalCompression/PressureHazards",
		"Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform",
	], "final compression start")
	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/FinalCompression/CompressionReleaseSwitch", [
		"Mechanism/FinalCompression/CompressionReleaseSwitch",
		"Mechanism/Stage4Door",
	], "final compression release")
	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/Stage4Door", [
		"Mechanism/FinalCompression/CompressionReleaseSwitch",
		"Mechanism/Stage4Door",
	], "Stage4 door")


func _test_window_expand_runtime(failures: Array[String]) -> void:
	_reset_player_custom()
	Input.action_release("window_expand")
	for existing in get_nodes_in_group("window_bounds_manager"):
		existing.remove_from_group("window_bounds_manager")

	var manager := WindowBoundsManager.new()
	manager.animation_duration = 0.0
	root.add_child(manager)
	await process_frame
	manager.capture_base_window(Vector2i(100, 100), Vector2i(640, 360))
	var base_rect := manager.get_target_rect()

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
	_expect(manager.get_target_rect() == base_rect, failures, "Locked window expand should not begin temporary edges.")

	player.call("unlock_window_expand")
	_expect(bool(player.call("is_window_expand_unlocked")), failures, "unlock_window_expand should enable the ability immediately.")
	_expect(bool(PlayerModule.instance.custom.get("window_expand_unlocked", false)), failures, "unlock_window_expand should persist PlayerModule.custom.window_expand_unlocked.")
	await process_frame
	var expanded_rect := manager.get_target_rect()
	_expect(expanded_rect != base_rect, failures, "Holding F after unlock should begin temporary window edges.")
	_expect(expanded_rect.size.x == base_rect.size.x + 640, failures, "Window expand runtime should add 320px left/right.")
	_expect(expanded_rect.size.y == base_rect.size.y + 360, failures, "Window expand runtime should add 180px top/bottom.")
	var after_expand_observation := float(player.call("get_component_data").get("observation_value", 1.0))
	_expect(after_expand_observation < 1.0, failures, "Holding F should spend observation while expanded.")

	Input.action_release("window_expand")
	await process_frame
	_expect(manager.get_target_rect() == base_rect, failures, "Releasing F should end temporary window edges.")

	Input.action_press("window_expand")
	await process_frame
	var active_before_empty := manager.get_target_rect() != base_rect
	player.set("observation_zero_kills_player", false)
	player.set("window_expand_observation_cost_per_second", 100.0)
	player.call("spend_observation", 0.99)
	await process_frame
	_expect(active_before_empty, failures, "Window expand should be active before the empty-observation stop check.")
	_expect(manager.get_target_rect() == base_rect, failures, "Observation exhaustion should end temporary window edges automatically.")

	Input.action_release("window_expand")
	player.queue_free()
	manager.restore_base_window(0.0)
	manager.queue_free()


func _test_stage3_mechanism_trigger_runtime(failures: Array[String]) -> void:
	for existing in get_nodes_in_group("window_bounds_manager"):
		existing.remove_from_group("window_bounds_manager")
	for existing in get_nodes_in_group("window_manager"):
		existing.remove_from_group("window_manager")

	var window_manager := WindowManager.new()
	var bounds_manager := WindowBoundsManager.new()
	bounds_manager.animation_duration = 0.0
	root.add_child(window_manager)
	root.add_child(bounds_manager)
	await process_frame
	window_manager.call("register_window", &"game", root)
	bounds_manager.capture_base_window(STAGE3_ALIGN_TARGET_RECT.position, STAGE3_ALIGN_TARGET_RECT.size)
	var base_rect := bounds_manager.get_target_rect()

	var packed := load(STAGE3_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage3 scene should load for mechanism trigger runtime.")
	if packed == null:
		window_manager.queue_free()
		bounds_manager.queue_free()
		return

	var stage := packed.instantiate()
	root.add_child(stage)
	var player_body := CharacterBody2D.new()
	player_body.name = "PlayerComponent"
	player_body.add_to_group("player")
	root.add_child(player_body)
	await process_frame

	_expect(window_manager.call("get_alignment_zone_rect", &"stage3_window_align") == Rect2i(), failures, "Stage3 first gate should not create its root overlay frame before the resize button and door-front trigger.")
	var puzzle3_button := stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/Puzzle3ResizeButton")
	if puzzle3_button != null:
		puzzle3_button.call("_on_body_entered", player_body)
	await process_frame
	var puzzle3_resized_rect := bounds_manager.get_target_rect()
	_expect(puzzle3_resized_rect.size == STAGE3_PUZZLE3_RESIZED_SIZE, failures, "Puzzle3 single button should resize the game window before the first gate frame appears.")
	var puzzle3_frame_trigger := stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/FrameSpawnTrigger")
	if puzzle3_frame_trigger != null:
		puzzle3_frame_trigger.emit_signal("body_entered", player_body)
	await process_frame
	var puzzle3_frame_rect: Rect2i = window_manager.call("get_alignment_zone_rect", &"stage3_window_align")
	_expect(puzzle3_frame_rect.size == puzzle3_resized_rect.size, failures, "Stage3 first gate random overlay frame should use the button-resized window size.")
	var puzzle3_target := stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget")
	var puzzle3_gate := stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody")
	if puzzle3_target != null:
		puzzle3_target.set("stable_alignment_seconds", 0.0)
		puzzle3_target.call("set_test_window_rect", puzzle3_frame_rect)
		puzzle3_target.call("update_alignment")
		await process_frame
	_expect(puzzle3_gate != null and not bool(puzzle3_gate.call("is_closed")), failures, "Stage3 alignment gate should open when the game window rect matches the main-window overlay frame.")
	_expect(window_manager.call("get_alignment_zone_rect", &"stage3_window_align") == Rect2i(), failures, "Stage3 first gate alignment frame should hide after the gate opens.")
	_expect(bounds_manager.get_target_rect() == base_rect, failures, "Stage3 first gate should restore its temporary resize after opening so the calculator starts from the base window.")
	var puzzle3_panel_group := stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody/PanelGroup") as Node2D
	_expect(puzzle3_panel_group != null and puzzle3_panel_group.position != Vector2.ZERO, failures, "Stage3 alignment gate should visibly slide its segmented panels open after alignment.")

	var button_b := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonB")
	var button_c := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonC")
	var button_e := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonE")
	var button_a := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonA")
	var button_d := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonD")
	var calculator_gate := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorGate")
	if button_a != null:
		button_a.call("_on_body_entered", player_body)
	if button_d != null:
		button_d.call("_on_body_entered", player_body)
	if button_e != null:
		button_e.call("_on_body_entered", player_body)
	await process_frame
	var wrong_preview_rect := bounds_manager.get_target_rect()
	_expect(wrong_preview_rect != base_rect and wrong_preview_rect.size == Vector2i(base_rect.size.x + 320, base_rect.size.y + 80), failures, "Stage3 wrong calculator result should preview its temporary window size instead of snapping back instantly.")
	_expect(window_manager.call("get_alignment_zone_rect", &"stage3_calculator_align") == Rect2i(), failures, "Stage3 wrong calculator result should not show the success alignment frame.")
	_expect(calculator_gate != null and bool(calculator_gate.call("is_closed")), failures, "Stage3 wrong calculator result should not open the calculator gate.")
	for old_button in [button_a, button_d, button_e]:
		if old_button != null:
			old_button.call("_on_body_exited", player_body)
	if button_b != null:
		button_b.call("_on_body_entered", player_body)
	await process_frame
	_expect(bounds_manager.get_target_rect() == base_rect, failures, "Stage3 next calculator attempt should restore the wrong preview before accepting the new input.")
	_expect(button_a != null and not bool(button_a.call("is_latched")), failures, "Stage3 next calculator attempt should clear old wrong ButtonA latch.")
	_expect(button_d != null and not bool(button_d.call("is_latched")), failures, "Stage3 next calculator attempt should clear old wrong ButtonD latch.")
	_expect(button_e != null and not bool(button_e.call("is_latched")), failures, "Stage3 next calculator attempt should clear old wrong ButtonE latch before it is pressed again.")
	_expect(button_b != null and bool(button_b.call("is_latched")), failures, "Stage3 next calculator attempt should keep the new first ButtonB input latched.")
	if button_c != null:
		button_c.call("_on_body_entered", player_body)
	if button_e != null:
		button_e.call("_on_body_entered", player_body)
	await process_frame
	var preview_rect := bounds_manager.get_target_rect()
	var accumulator_readout := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorPanel/Readout/AccumulatorReadout") as Label
	_expect(accumulator_readout != null and accumulator_readout.text.contains("H+240"), failures, "Stage3 calculator readout should show the current accumulated vertical window growth after B+C+E.")
	_expect(preview_rect == STAGE3_CALCULATOR_TARGET_RECT and preview_rect.size.y == base_rect.size.y + 240, failures, "Stage3 calculator B+C+E should preview a 1280x960 height expansion from the 1280x720 base.")
	_expect(window_manager.call("get_alignment_zone_rect", &"stage3_calculator_align") == STAGE3_CALCULATOR_TARGET_RECT, failures, "Stage3 calculator preview should create a 1280x960 root-window alignment frame.")
	_expect(button_b != null and bool(button_b.call("is_latched")), failures, "Stage3 calculator ButtonB should latch its visual state after being pressed.")
	_expect(button_c != null and bool(button_c.call("is_latched")), failures, "Stage3 calculator ButtonC should latch its visual state after being pressed.")
	_expect(button_e != null and bool(button_e.call("is_latched")), failures, "Stage3 calculator ButtonE should latch its visual state after being pressed.")

	var calculator_target := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2")
	if calculator_target != null:
		calculator_target.set("stable_alignment_seconds", 0.0)
		calculator_target.call("set_test_window_rect", window_manager.call("get_alignment_zone_rect", &"stage3_calculator_align"))
		calculator_target.call("update_alignment")
	await process_frame
	_expect(calculator_gate != null and not bool(calculator_gate.call("is_closed")), failures, "Stage3 calculator gate should open after the preview window is aligned to the root overlay frame.")
	var calculator_panel_group := stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorGate/PanelGroup") as Node2D
	_expect(calculator_panel_group != null and calculator_panel_group.position != Vector2.ZERO, failures, "Stage3 calculator gate should visibly slide its segmented panels open after alignment.")
	_expect(window_manager.call("get_alignment_zone_rect", &"stage3_calculator_align") == Rect2i(), failures, "Stage3 calculator alignment frame should hide after a successful permanent commit.")
	var committed_rect := bounds_manager.get_target_rect()
	_expect(committed_rect == STAGE3_CALCULATOR_TARGET_RECT, failures, "Stage3 calculator alignment should commit the 1280x960 window rect.")

	var compression_trigger := stage.get_node_or_null("Mechanism/FinalCompression/CompressionStartTrigger")
	stage.set("final_compression_duration_seconds", 0.0)
	stage.set("final_compression_steps", 1)
	stage.set("final_compression_preview_hold_seconds", 0.05)
	if compression_trigger != null:
		compression_trigger.call("_on_body_entered", player_body)
	await process_frame
	var preview_compression_rect := bounds_manager.get_target_rect()
	_expect(preview_compression_rect.size == STAGE3_FINAL_PREVIEW_SIZE, failures, "Stage3 final compression should first expand to a 1920x1080 preview window before squeezing. got=%s" % preview_compression_rect)
	var pcam := stage.get_node_or_null("CameraZone/PhantomCamera2D") as Node2D
	_expect(pcam != null and pcam.get("follow_offset") == Vector2(260, -120), failures, "Stage3 final compression should bias the camera right/up so the player reads as lower-left during the chase.")
	await create_timer(0.08).timeout
	await process_frame
	var squeezed_rect := bounds_manager.get_target_rect()
	_expect(squeezed_rect == STAGE3_FINAL_COMPRESSED_RECT, failures, "Stage3 final compression should shrink from the lower-left toward the upper-right observation-window rect. got=%s" % squeezed_rect)
	_expect(compression_trigger != null and bool(compression_trigger.call("is_latched")), failures, "Stage3 compression start plate should latch visually while pressure is active.")
	var respawn_point := stage.get_node_or_null("Mechanism/FinalCompression/CompressionRespawnPoint") as Marker2D
	var compression_respawn_position: Vector2 = stage.call("get_phase3_respawn_position", player_body)
	_expect(respawn_point != null and compression_respawn_position == respawn_point.global_position, failures, "Stage3 should respawn compression deaths at the authored point before the trigger.")
	var pressure_indicators := stage.get_node_or_null("Mechanism/FinalCompression/PressureIndicators") as CanvasItem
	_expect(pressure_indicators != null and pressure_indicators.visible, failures, "Stage3 compression should show pressure indicators while the squeeze is active.")
	if compression_trigger != null:
		compression_trigger.call("_on_body_exited", player_body)
	stage.call("reset_final_compression_for_retry")
	await process_frame
	if compression_trigger != null:
		compression_trigger.call("_on_body_entered", player_body)
	await process_frame
	_expect(bounds_manager.get_target_rect().size == STAGE3_FINAL_PREVIEW_SIZE, failures, "Stage3 final compression retry after death/reset should again begin with the 1920x1080 preview.")
	await create_timer(0.08).timeout
	await process_frame
	_expect(bounds_manager.get_target_rect() == STAGE3_FINAL_COMPRESSED_RECT, failures, "Stage3 final compression retry should squeeze back to the same upper-right pressure rect.")
	var release_switch := stage.get_node_or_null("Mechanism/FinalCompression/CompressionReleaseSwitch")
	if release_switch != null:
		release_switch.call("_on_body_entered", player_body)
	await process_frame
	_expect(bounds_manager.get_target_rect() == committed_rect, failures, "Stage3 final compression should restore the committed calculator rect when the authored release switch is pressed.")
	_expect(release_switch != null and bool(release_switch.call("is_latched")), failures, "Stage3 compression release switch should latch visually after restoring the window.")
	_expect(stage.call("get_phase3_respawn_position", player_body) == Vector2.ZERO, failures, "Stage3 compression respawn override should clear after the pressure is released.")

	stage.queue_free()
	player_body.queue_free()
	window_manager.queue_free()
	bounds_manager.queue_free()


func _reset_player_custom() -> void:
	if PlayerModule.instance == null:
		PlayerModule.new()
	PlayerModule.instance.custom.clear()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _node_x(root_node: Node, path: String) -> float:
	var node := root_node.get_node_or_null(path) as Node2D
	if node == null:
		return INF
	return node.global_position.x


func _node_position(root_node: Node, path: String) -> Vector2:
	var node := root_node.get_node_or_null(path) as Node2D
	if node == null:
		return Vector2(INF, INF)
	return node.global_position


func _expect_camera_frame_contains(root_node: Node, failures: Array[String], limit_rect: Rect2, focus_path: String, visible_paths: Array, label: String) -> void:
	var focus := _node_position(root_node, focus_path)
	_expect(focus.x != INF, failures, "Stage3 camera focus path should exist for %s: %s." % [label, focus_path])
	if focus.x == INF:
		return

	var frame := _camera_frame_for_target(limit_rect, focus)
	for path in visible_paths:
		var point := _node_position(root_node, path)
		_expect(point.x != INF, failures, "Stage3 camera visible path should exist for %s: %s." % [label, path])
		if point.x == INF:
			continue
		_expect(frame.has_point(point), failures, "Stage3 camera frame for %s should include %s." % [label, path])


func _camera_frame_for_target(limit_rect: Rect2, target: Vector2) -> Rect2:
	var half_size := CAMERA_VIEWPORT_SIZE / STAGE3_CAMERA_ZOOM * 0.5
	var center := Vector2(
		clampf(target.x, limit_rect.position.x + half_size.x, limit_rect.end.x - half_size.x),
		clampf(target.y, limit_rect.position.y + half_size.y, limit_rect.end.y - half_size.y)
	)
	return Rect2(center - half_size, half_size * 2.0)


func _vec2_near(value: Vector2, expected: Vector2, tolerance: float) -> bool:
	return value.distance_to(expected) <= tolerance


func _tilemap_world_bounds(layer: TileMapLayer) -> Rect2:
	var cells := layer.get_used_cells()
	if cells.is_empty():
		return Rect2()
	var min_cell := cells[0]
	var max_cell := cells[0]
	for cell in cells:
		min_cell.x = min(min_cell.x, cell.x)
		min_cell.y = min(min_cell.y, cell.y)
		max_cell.x = max(max_cell.x, cell.x)
		max_cell.y = max(max_cell.y, cell.y)
	var half_tile := Vector2(layer.tile_set.tile_size) * 0.5
	var start := layer.to_global(layer.map_to_local(min_cell) - half_tile)
	var end := layer.to_global(layer.map_to_local(max_cell) + half_tile)
	return Rect2(start, end - start)


func _find_visible_label_with_text(root_node: Node, text: String, inherited_visible: bool) -> Label:
	var node_visible := inherited_visible
	if root_node is CanvasItem:
		node_visible = inherited_visible and (root_node as CanvasItem).visible
	if root_node is Label and node_visible and (root_node as Label).text.contains(text):
		return root_node as Label
	for child in root_node.get_children():
		var found := _find_visible_label_with_text(child, text, node_visible)
		if found != null:
			return found
	return null


func _minimum_distance_between_children(root_node: Node) -> float:
	if root_node == null:
		return -INF
	var positions: Array[Vector2] = []
	for child in root_node.get_children():
		if child is Node2D:
			positions.append((child as Node2D).position)
	if positions.size() < 2:
		return INF
	var minimum := INF
	for i in range(positions.size()):
		for j in range(i + 1, positions.size()):
			minimum = min(minimum, positions[i].distance_to(positions[j]))
	return minimum


func _closed_gate_blocks_route(stage: Node, path: String) -> bool:
	var rect := _first_collision_rect(stage.get_node_or_null(path))
	return rect.size.y >= 280.0 and rect.position.y <= STAGE3_GATE_TOP_MAX_Y and rect.end.y >= STAGE3_MAIN_FLOOR_Y


func _first_collision_rect(root_node: Node) -> Rect2:
	if root_node == null:
		return Rect2()
	if root_node is CollisionShape2D:
		var shape := (root_node as CollisionShape2D).shape as RectangleShape2D
		if shape != null:
			return Rect2((root_node as CollisionShape2D).global_position - shape.size * 0.5, shape.size)
	for child in root_node.get_children():
		var rect := _first_collision_rect(child)
		if rect.size != Vector2.ZERO:
			return rect
	return Rect2()


func _flat_final_compression_floor_samples(stage: Node) -> int:
	var tile_map := stage.get_node_or_null("TileLayer/TileMapLayer") as TileMapLayer
	if tile_map == null:
		return 999
	var samples := 0
	for x in [3280.0, 3480.0, 3680.0, 3880.0, 4080.0]:
		var cell := tile_map.local_to_map(tile_map.to_local(Vector2(x, STAGE3_MAIN_FLOOR_Y)))
		if tile_map.get_cell_source_id(cell) != -1:
			samples += 1
	return samples


func _count_eye_platforms_with_id(root_node: Node, expected_id: String) -> int:
	if root_node == null:
		return 0
	var count := 0
	for child in root_node.get_children():
		if child is EyeTeleportPlatform and String(child.get("teleport_point_id")) == expected_id:
			count += 1
		count += _count_eye_platforms_with_id(child, expected_id)
	return count


func _polygon_local_bounds(polygon_node: Polygon2D) -> Rect2:
	if polygon_node == null or polygon_node.polygon.is_empty():
		return Rect2()
	var min_point := polygon_node.polygon[0]
	var max_point := polygon_node.polygon[0]
	for point in polygon_node.polygon:
		min_point.x = min(min_point.x, point.x)
		min_point.y = min(min_point.y, point.y)
		max_point.x = max(max_point.x, point.x)
		max_point.y = max(max_point.y, point.y)
	return Rect2(min_point, max_point - min_point)


func _count_descendants_of_type(root_node: Node, type_name: String) -> int:
	var count := 0
	for child in root_node.get_children():
		if child.is_class(type_name):
			count += 1
		count += _count_descendants_of_type(child, type_name)
	return count


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
