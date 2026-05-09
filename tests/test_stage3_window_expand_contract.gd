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
const OBSERVATION_BLIND_ZONE_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/ObservationBlindZone.cs"
const MECHANISM_BUTTON_SCENE := "res://scenes/StageOrgan/Interactables/mechanism_button_2d.tscn"
const GAME_DOOR_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/GameDoor.cs"
const CAMERA_VIEWPORT_SIZE := Vector2(1280, 720)
const STAGE3_CAMERA_ZOOM := Vector2(2, 2)
const PHANTOM_CAMERA_SIMPLE_FOLLOW := 2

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
	_expect(source.contains("dialogue_requested") and source.contains("dialogue_finished"), failures, "Stage3 should use BaseStage dialogue_requested/dialogue_finished signals.")
	_expect(source.contains("get_stage_flag") and source.contains("set_stage_flag"), failures, "Stage3 dialogues should be one-shot LevelModule stage flags.")
	_expect(source.contains("public override void exit()") and source.contains("EndFinalCompressionTemporaryWindowEffect"), failures, "Stage3 should restore its final compression temporary effect when the stage exits or the player dies.")
	_expect(source.contains("AudioCues.Play(AudioCue.WindowAlignSuccess)") and source.contains("AudioCues.Play(AudioCue.WindowResize)"), failures, "Stage3 puzzle beats should keep short audio feedback for solved states and compression pressure.")
	_expect(source.contains("AudioCues.StartLoop(AudioCue.SqueezePressureLoop, FinalCompressionLoopKey") and source.contains("AudioCues.StopLoop(FinalCompressionLoopKey"), failures, "Stage3 final compression should use AudioCues keyed loop start/stop.")
	_expect(source.contains("final_compression_duration_seconds") and source.contains("final_compression_steps"), failures, "Stage3 final compression timing should be exported for tuning.")
	_expect(source.contains("RunFinalCompressionAsync") and source.contains("ScaleEdges"), failures, "Stage3 final compression should compress gradually instead of applying one jump.")
	_expect(source.contains("FinalCompressionSqueezeEdges") and source.contains("begin_temporary_edges") and source.contains("end_temporary_edges"), failures, "Stage3 final compression should use temporary WindowBoundsManager edges only.")
	_expect(source.contains("commit_current_edges_permanent"), failures, "Stage3 calculator alignment should commit the previewed window increase permanently for Stage3.")
	_expect(source.contains("show_alignment_zone") and source.contains("hide_alignment_zone"), failures, "Stage3 should create root-window alignment zones through WindowManager.")
	_expect(source.contains("SetDeferred(Area2D.PropertyName.Monitoring") and source.contains("SetDeferred(Area2D.PropertyName.Monitorable"), failures, "Stage3 should defer Area2D monitoring changes when enabling hazards/gates from mechanism signals.")
	_expect(not source.contains("SetMechanicPrompt") and not source.contains("FinalCompressionActivePrompt") and not source.contains("CalculatorFailedPrompt"), failures, "Stage3 should not explain puzzle state through explicit tooltips; use authored layout, feedback, and dialogue instead.")
	for title in STAGE3_TITLES:
		_expect(source.contains(title), failures, "Stage3.cs should reference dialogue title: %s" % title)

	var window_manager_source := _read_text(WINDOW_MANAGER_SOURCE)
	_expect(window_manager_source.contains("show_alignment_zone") and window_manager_source.contains("hide_alignment_zone") and window_manager_source.contains("get_alignment_zone_rect"), failures, "WindowManager should expose root-window alignment zone APIs.")
	var align_source := _read_text(WINDOW_ALIGN_SOURCE)
	_expect(align_source.contains("alignment_zone_id") and align_source.contains("get_alignment_zone_rect"), failures, "WindowAlignTarget should support WindowManager alignment zone ids.")
	var calculator_source := _read_text(WINDOW_CALCULATOR_SOURCE)
	_expect(calculator_source.contains("preview_restore_after_seconds") and calculator_source.contains("success_effect_id") and calculator_source.contains("success_edges"), failures, "WindowCalculator should export preview/permanent success tuning parameters.")
	var blind_source := _read_text(OBSERVATION_BLIND_ZONE_SOURCE)
	_expect(blind_source.contains("player_collision_mask") and blind_source.contains("set_blind_observation_source"), failures, "ObservationBlindZone should be able to affect the player observation receiver.")
	var player_source := _read_text(PLAYER_SOURCE)
	_expect(player_source.contains("set_blind_observation_source") and player_source.contains("_blindObservationSources"), failures, "PlayerComponent should expose blind observation source state for Stage3 blocked-observation areas.")
	var button_scene := _read_text(MECHANISM_BUTTON_SCENE)
	_expect(button_scene.contains("collision_layer = 0") and button_scene.contains("collision_mask = 2"), failures, "MechanismButton2D prefab should listen for the player layer so Stage3 calculator/compression buttons trigger in play.")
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
	_expect(not source.contains("stage3_entry"), failures, "Stage3 should not reintroduce the wrong stage3_entry door naming.")
	_expect(source.contains("Stage4Door") and source.contains("target_stage_id = 4"), failures, "Stage3 should now expose the Stage4 route from its current end platform.")
	_expect(source.contains("BlindObservationArea") and source.contains("observation_blind_zone.tscn"), failures, "Stage3 should include an authored blocked/blind observation area before final compression.")
	_expect(not source.contains("ProjectedObservationBridge") and not source.contains("observation_anchor.tscn"), failures, "Stage3 should not use the Stage2 projected-observation bridge pattern for its blind observation puzzle.")
	_expect(not source.contains("AbilityUnlockZone"), failures, "Stage3 should not include an authored F ability unlock area.")
	_expect(not source.contains("FExpandPrompt") and not source.contains("F：扩展窗口"), failures, "Stage3 should not present F expand prompts.")
	_expect(not source.contains("Puzzle1_WindowExpand"), failures, "Stage3 should not keep the old standalone F-window puzzle container.")
	_expect(ResourceLoader.exists(VISUAL_BLOCK_SOURCE), failures, "VisualBlock2D source should exist for Stage3 visibility block puzzle.")
	_expect(ResourceLoader.exists(WINDOW_ALIGN_SOURCE), failures, "WindowAlignTarget source should exist for Stage3 alignment puzzle.")
	_expect(ResourceLoader.exists(WINDOW_CALCULATOR_SOURCE), failures, "WindowCalculator source should exist for Stage3 calculator puzzle.")
	_expect(ResourceLoader.exists(STAGE3_GATE_SOURCE) and ResourceLoader.exists(STAGE3_GATE_SCENE), failures, "Stage3 should use an authored tscn mechanism gate instead of TileMap/StaticBody gates.")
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

	for path in ["Puzzle3_WindowAlign", "Puzzle4_WindowCalculator", "BlindObservationArea", "FinalCompression"]:
		_expect(stage.get_node_or_null("Mechanism/%s" % path) != null, failures, "Stage3 should contain authored puzzle container: %s" % path)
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
	_expect(squeeze != null, failures, "FinalCompression should keep the authored WindowSqueezePlate from the old squeeze puzzle.")
	if squeeze != null:
		_expect(int(squeeze.get("effect_mode")) == 1, failures, "WindowSqueezePlate should use ACTIVE effect_mode.")
		_expect(int(squeeze.get("activation_mode")) == 1, failures, "WindowSqueezePlate should stay active only WHILE_PRESSED.")
		_expect(int(squeeze.get("left_delta")) < 0 and int(squeeze.get("right_delta")) < 0, failures, "WindowSqueezePlate should squeeze left/right with negative deltas.")
		_expect(int(squeeze.get("top_delta")) < 0 and int(squeeze.get("bottom_delta")) < 0, failures, "WindowSqueezePlate should squeeze top/bottom with negative deltas.")

	var laser_platform := stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform")
	var laser_state := stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform/EyeObservedState")
	var laser_teleport_id: Variant = ""
	if laser_state != null:
		laser_teleport_id = laser_state.get("teleport_point_id")
	if String(laser_teleport_id).is_empty() and laser_platform != null:
		laser_teleport_id = laser_platform.get("teleport_point_id")
	_expect(String(laser_teleport_id) == "stage3_laser_seq", failures, "Stage3 laser sequence platform should be embedded inside final compression.")
	var blind_zone := stage.get_node_or_null("Mechanism/BlindObservationArea/BridgeBlindZone") as Node2D
	_expect(blind_zone != null, failures, "Stage3 blind observation area should include BridgeBlindZone.")
	if blind_zone != null and laser_platform is Node2D:
		_expect(blind_zone.global_position.x > _node_x(stage, "Mechanism/Puzzle4_WindowCalculator/CalculatorGate") and blind_zone.global_position.x < _node_x(stage, "Mechanism/FinalCompression/CompressionStartTrigger"), failures, "Stage3 blind zone should sit after calculator and before final compression.")
		_expect(blind_zone.global_position.distance_to((laser_platform as Node2D).global_position) <= 1.0, failures, "Stage3 blind zone should be centered on the laser sequence platform it suppresses.")
	for point_name in ["PointA", "PointB", "PointC"]:
		_expect(stage.get_node_or_null("Mechanism/FinalCompression/LaserSequence/LaserSequencePoints/%s" % point_name) is Marker2D, failures, "FinalCompression should include sequential laser teleport point %s." % point_name)
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/ObservationBlock") is VisualBlock2D, failures, "Puzzle3 should instance VisualBlock2D.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/ObservationBlock/CollisionBody") is AnimatableBody2D, failures, "Puzzle3 visibility block should use AnimatableBody2D instead of StaticBody2D.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget") is WindowAlignTarget, failures, "Puzzle3 should instance WindowAlignTarget inside the reusable WindowAlignmentGate scene.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowCalculator") is WindowCalculator, failures, "Puzzle4 should instance WindowCalculator.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionStartTrigger") is MechanismButton2D, failures, "FinalCompression should include a real compression start trigger.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/CompressionReleaseSwitch") is MechanismButton2D, failures, "FinalCompression should include a real release switch.")
	for mechanism_path in [
		"Mechanism/FinalCompression/CompressionStartTrigger",
		"Mechanism/FinalCompression/CompressionReleaseSwitch",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonA",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonB",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonC",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonD",
		"Mechanism/Puzzle4_WindowCalculator/Buttons/ButtonE",
	]:
		var button := stage.get_node_or_null(mechanism_path) as Area2D
		_expect(button != null and int(button.collision_layer) == 0 and int(button.collision_mask) == 2, failures, "Stage3 mechanism button should listen for player layer: %s." % mechanism_path)
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/PressureHazards/SpikeA") != null, failures, "FinalCompression should include front spike pressure.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/SidePath/VisualBlockA") is VisualBlock2D, failures, "FinalCompression should include side-path visual blocks from the old Puzzle1.")
	_expect(stage.get_node_or_null("Mechanism/FinalCompression/SidePath/VisualBlockA/CollisionBody") is AnimatableBody2D, failures, "FinalCompression visual blocks should use AnimatableBody2D instead of StaticBody2D.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate") != null, failures, "Puzzle3 alignment should use the reusable WindowAlignmentGate scene.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody") is Stage3MechanismGate, failures, "WindowAlignmentGate should own the authored Stage3 gate body.")
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2") is WindowAlignTarget, failures, "Puzzle4 should include a second alignment target.")
	for button_name in ["ButtonA", "ButtonB", "ButtonC", "ButtonD", "ButtonE"]:
		_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/Buttons/%s" % button_name) is MechanismButton2D, failures, "Puzzle4 should include mechanism %s." % button_name)
	_expect(stage.get_node_or_null("Mechanism/Puzzle4_WindowCalculator/CalculatorGate") is Stage3MechanismGate, failures, "Puzzle4 calculator should control the authored Stage3 gate scene.")

	for path in ["Mechanism/DialogueTriggers/T03_SqueezeFirst", "Mechanism/DialogueTriggers/T04_StandAgain", "Mechanism/DialogueTriggers/T05_WindowAlign", "Mechanism/DialogueTriggers/T06_Calculator"]:
		var area := stage.get_node_or_null(path) as Area2D
		_expect(area != null, failures, "%s should be an Area2D dialogue trigger." % path)
		_expect(area != null and int(area.collision_mask) == 2, failures, "%s should listen for the player collision layer." % path)
		_expect(area != null and area.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "%s should have an authored CollisionShape2D." % path)

	var align_x := _node_x(stage, "Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget")
	var calculator_x := _node_x(stage, "Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2")
	var bridge_x := _node_x(stage, "Mechanism/BlindObservationArea/BridgeBlindZone")
	var compression_x := _node_x(stage, "Mechanism/FinalCompression/CompressionStartTrigger")
	var release_x := _node_x(stage, "Mechanism/FinalCompression/CompressionReleaseSwitch")
	var door_x := _node_x(stage, "Mechanism/Stage4Door")
	_expect(align_x < calculator_x and calculator_x < compression_x and compression_x < door_x, failures, "Stage3 flow should be window align -> calculator -> final compression -> Stage4Door.")
	_expect(calculator_x - align_x >= 800.0, failures, "Stage3 should leave a readable gap between window align and calculator beats.")
	_expect(bridge_x > _node_x(stage, "Mechanism/Puzzle4_WindowCalculator/CalculatorGate") and bridge_x < compression_x, failures, "Stage3 blind observation area should sit after calculator gate and before compression.")
	_expect(compression_x - calculator_x >= 800.0, failures, "Stage3 should leave room for the blind observation area before compression.")
	_expect(release_x - compression_x >= 520.0, failures, "Stage3 final compression should have a playable pressure span before release.")
	_expect(_node_x(stage, "Mechanism/DialogueTriggers/T03_SqueezeFirst") >= compression_x, failures, "Compression dialogue should trigger in the final compression section, not at the old early squeeze.")
	_expect(_node_x(stage, "Mechanism/FinalCompression/CompressionReleaseSwitch") < door_x, failures, "Final compression release should happen before Stage4Door.")

	stage.free()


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
		"Mechanism/Puzzle3_WindowAlign/ObservationBlock",
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget",
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody",
		"Mechanism/Puzzle4_WindowCalculator/Buttons",
		"Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorGate",
		"Mechanism/BlindObservationArea/BridgeBlindZone",
		"Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform",
		"Mechanism/FinalCompression/CompressionStartTrigger",
		"Mechanism/FinalCompression/PressureHazards",
		"Mechanism/FinalCompression/CompressionReleaseSwitch",
		"Mechanism/Stage4Door",
	]:
		var point := _node_position(stage, path)
		_expect(point.x != INF and limit_rect.has_point(point), failures, "Stage3 camera limit should cover route beat: %s." % path)

	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget", [
		"Mechanism/Puzzle3_WindowAlign/ObservationBlock",
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/WindowAlignTarget",
		"Mechanism/Puzzle3_WindowAlign/WindowAlignmentGate/GateBody",
	], "window align")
	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2", [
		"Mechanism/Puzzle4_WindowCalculator/Buttons",
		"Mechanism/Puzzle4_WindowCalculator/WindowAlignTarget2",
		"Mechanism/Puzzle4_WindowCalculator/CalculatorGate",
	], "calculator")
	_expect_camera_frame_contains(stage, failures, limit_rect, "Mechanism/BlindObservationArea/BridgeBlindZone", [
		"Mechanism/BlindObservationArea/BridgeBlindZone",
		"Mechanism/FinalCompression/LaserSequence/LaserSequencePlatform",
		"Mechanism/FinalCompression/CompressionStartTrigger",
	], "blind observation area")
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


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
