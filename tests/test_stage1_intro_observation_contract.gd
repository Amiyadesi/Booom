extends SceneTree

const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE1_SCRIPT := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE1_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const PLAYER_SCRIPT := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const ASYNC_OPERATION_SCRIPT := "res://scripts/csharp/CoreOrgan/Async/GodotAsyncOperation.cs"


func _init() -> void:
	var failures: Array[String] = []
	_test_intro_script_contract(failures)
	_test_stage_scene_contract(failures)
	_test_stage_scene_loads(failures)
	_test_dialogue_contract(failures)
	_test_vfx_application_contract(failures)
	_test_async_operation_contract(failures)
	_test_player_intro_observation_contract(failures)

	if failures.is_empty():
		print("STAGE1_INTRO_OBSERVATION_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_intro_script_contract(failures: Array[String]) -> void:
	_expect(load(STAGE1_SCRIPT) != null, failures, "Stage1 C# script should load.")
	var source := _read_text(STAGE1_SCRIPT)
	_expect(source.contains("play_intro_camera_sweep"), failures, "Stage1 should expose play_intro_camera_sweep for the authored intro rail.")
	_expect(source.contains("start_observation_burst"), failures, "Stage1 should keep the intro hook for future authored VFX.")
	_expect(source.contains("finish_intro_lock"), failures, "Stage1 should expose finish_intro_lock for the end of the intro lock.")
	_expect(source.contains("enter_monitor_preview"), failures, "Stage1 should expose enter_monitor_preview for the live menu background.")
	_expect(source.contains("begin_menu_intro_sequence"), failures, "Stage1 should expose begin_menu_intro_sequence for menu-start handoff.")
	_expect(source.contains("HelpDialogueTitle"), failures, "Stage1 should trigger help during the monitor sweep.")
	_expect(source.contains("SlowIntroSweepSeconds = 5.2"), failures, "Stage1 menu preview sweep should be slow enough to read as observation.")
	_expect(source.contains("_helpDialogueActive"), failures, "Stage1 should track the help dialogue gate explicitly.")
	_expect(source.contains("RequestHelpDialogueAndWaitAsync"), failures, "Stage1 should not continue into the start animation until help is finished.")
	_expect(not source.contains("HelpDialogueMaxWaitSeconds"), failures, "Stage1 should not bypass an active help dialogue with a timeout.")
	_expect(source.contains("PlayPlayerAnimationAndWaitAsync"), failures, "Stage1 should bound waiting for the start animation so the intro cannot hang.")
	_expect(source.contains("ReleasePlayerAnimationPriority"), failures, "Stage1 should release the intro animation priority before normal gameplay resumes.")
	_expect(source.contains("PreparePlayerIntroObservationAnimation"), failures, "Stage1 should prepare the observation meter before the authored start animation owns the fill.")
	_expect(source.contains("CompletePlayerIntroObservationAnimation"), failures, "Stage1 should return observation feedback to normal logic after the start animation.")
	_expect(not source.contains("PlayPlayerIntroObservationFill"), failures, "Stage1 should not run a separate observation tween beside the authored start animation.")
	_expect(source.contains("PhantomCamera2D2"), failures, "Stage1 should cache the authored path PhantomCamera2D2.")
	_expect(source.contains("Path2D"), failures, "Stage1 should use the authored CameraZone/Path2D intro rail.")
	_expect(source.contains("SetPlayerInputEnabled(false)"), failures, "Stage1 should disable player input before the intro rail completes.")
	_expect(source.contains("set_stage_intro_logic_locked"), failures, "Stage1 should disable player normal logic during menu preview and intro animation.")
	_expect(source.contains("set_player_canvas_layers_visible"), failures, "Stage1 should hide player CanvasLayers while in monitor preview.")
	_expect(source.contains("_stage1EyeStoryArmed"), failures, "Stage1 should keep the weapon eye-platform story disarmed during intro preview/sweep.")
	_expect(source.contains("ArmStage1EyePlatformStory"), failures, "Stage1 should arm weapon eye-platform teleports only after the first start dialogue releases player control.")
	_expect(source.contains("if (!_stage1EyeStoryArmed") or source.contains("if (!_stage1EyeStoryArmed)"), failures, "Stage1 should ignore eye-platform teleported signals until gameplay resumes.")


func _test_stage_scene_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE1_SCENE)
	_expect(source.contains("EyeTeleportPoints"), failures, "Stage1 should contain authored EyeTeleportPoint presets for the weapon platform.")
	_expect(source.contains("carried_node_paths"), failures, "Stage1 eye platform should carry the knife pickup during teleport.")


func _test_stage_scene_loads(failures: Array[String]) -> void:
	_expect(load(STAGE1_SCENE) != null, failures, "Stage1 should load with the intro and eye-platform wiring.")


func _test_dialogue_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE1_DIALOGUE)
	_expect(source.contains("观测") and source.contains("小刀"), failures, "Stage1 dialogue should hint that observing the eye platform can refresh the knife.")
	_expect(source.contains("砍") or source.contains("切开"), failures, "Stage1 dialogue should point the player back to breaking the fragile door/wall.")


func _test_vfx_application_contract(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE1_SCENE)
	var player_scene_source := _read_text("res://scenes/EntityOrgan/Player/player_component.tscn")
	_expect(not stage_source.contains("ElectricFlicker2D"), failures, "Stage1 should not keep the generated electric flicker node.")
	_expect(not stage_source.contains("electric_burst_particles.tscn"), failures, "Stage1 should not keep the generated electric particle scene.")
	_expect(not stage_source.contains("stage_foreground_dust_particles.tscn"), failures, "Stage1 should not keep the generated foreground dust scene.")
	_expect(stage_source.contains("pixel_slice_burst_2d.tscn"), failures, "Stage1 fragile obstacle should use the fixed pixel slice VFX scene when the door breaks.")
	_expect(not player_scene_source.contains("player_movement_particles_2d.tscn"), failures, "Player should not keep the generated movement particle scene.")


func _test_async_operation_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(ASYNC_OPERATION_SCRIPT), failures, "GodotAsyncOperation C# script should exist.")
	var source := _read_text(ASYNC_OPERATION_SCRIPT)
	_expect(source.contains("IsCompleted"), failures, "GodotAsyncOperation should remember whether completion already happened.")
	_expect(source.contains("return;") and source.contains("EmitSignal(SignalName.completed)"), failures, "GodotAsyncOperation should emit completed at most once.")


func _test_player_intro_observation_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(PLAYER_SCRIPT), failures, "PlayerComponent C# script should exist.")
	var source := _read_text(PLAYER_SCRIPT)
	_expect(source.contains("set_stage_intro_logic_locked"), failures, "PlayerComponent should expose a stage intro logic lock.")
	_expect(source.contains("_stageIntroLogicLocked"), failures, "PlayerComponent should skip normal process/physics while intro-locked.")
	_expect(source.contains("_introObservationAnimationActive"), failures, "PlayerComponent should suppress normal observation feedback while the start animation owns it.")
	_expect(source.contains("set_player_canvas_layers_visible"), failures, "PlayerComponent should expose a CanvasLayer visibility API for authored player HUD layers.")
	_expect(source.contains("show_intro_observation_meter"), failures, "PlayerComponent should expose the observation meter before the intro fill.")
	_expect(source.contains("prepare_intro_observation_animation"), failures, "PlayerComponent should expose an intro animation mode for the authored start animation.")
	_expect(source.contains("complete_intro_observation_animation"), failures, "PlayerComponent should restore normal observation feedback after the authored start animation.")
	_expect(source.contains("restore_player_canvas_layers"), failures, "PlayerComponent should restore normal player HUD layers after the intro animation.")
	var scene_source := _read_text(PLAYER_SCENE)
	_expect(scene_source.contains("resource_name = \"start\""), failures, "Player scene should keep the authored start animation.")
	_expect(scene_source.contains("CanvasLayer/ProgressBar:material:shader_parameter/progress"), failures, "The authored start animation should fill the observation ball itself.")
	_expect(scene_source.contains("\"values\": [0.0, 1.0]"), failures, "The authored start animation should drive observation progress from 0 to 1.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
