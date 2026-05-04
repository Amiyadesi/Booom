extends SceneTree

const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE1_SCRIPT := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE1_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"
const ELECTRIC_FLICKER_SCRIPT := "res://scripts/csharp/VfxOrgan/Electric/ElectricFlicker2D.cs"
const ELECTRIC_BURST_SCRIPT := "res://scripts/csharp/VfxOrgan/Electric/ElectricBurst2D.cs"
const PLAYER_SCRIPT := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const ELECTRIC_SPARK_SCENE := "res://scenes/VfxOrgan/Electric/electric_spark_particles.tscn"
const ELECTRIC_BURST_SCENE := "res://scenes/VfxOrgan/Electric/electric_burst_particles.tscn"
const ELECTRIC_OBSERVATION_SCENE := "res://scenes/VfxOrgan/Electric/observation_burst_particles.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_intro_script_contract(failures)
	_test_stage_scene_contract(failures)
	_test_stage_scene_loads(failures)
	_test_dialogue_contract(failures)
	_test_electric_vfx_contract(failures)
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
	_expect(source.contains("start_observation_burst"), failures, "Stage1 should expose start_observation_burst for lights and electric particles.")
	_expect(source.contains("finish_intro_lock"), failures, "Stage1 should expose finish_intro_lock for the end of the intro lock.")
	_expect(source.contains("enter_monitor_preview"), failures, "Stage1 should expose enter_monitor_preview for the live menu background.")
	_expect(source.contains("begin_menu_intro_sequence"), failures, "Stage1 should expose begin_menu_intro_sequence for menu-start handoff.")
	_expect(source.contains("HelpDialogueTitle"), failures, "Stage1 should trigger help during the monitor sweep.")
	_expect(source.contains("SlowIntroSweepSeconds = 5.2"), failures, "Stage1 menu preview sweep should be slow enough to read as observation.")
	_expect(source.contains("_helpDialogueActive"), failures, "Stage1 should track the help dialogue gate explicitly.")
	_expect(source.contains("RequestHelpDialogueAndWaitAsync"), failures, "Stage1 should not continue into the burst/start animation until help is finished or times out.")
	_expect(source.contains("PlayPlayerAnimationAndWaitAsync"), failures, "Stage1 should bound waiting for the start animation so the intro cannot hang.")
	_expect(source.contains("ReleasePlayerAnimationPriority"), failures, "Stage1 should release the intro animation priority before normal gameplay resumes.")
	_expect(source.contains("PhantomCamera2D2"), failures, "Stage1 should cache the authored path PhantomCamera2D2.")
	_expect(source.contains("Path2D"), failures, "Stage1 should use the authored CameraZone/Path2D intro rail.")
	_expect(source.contains("SetPlayerInputEnabled(false)"), failures, "Stage1 should disable player input before the intro rail completes.")
	_expect(source.contains("set_stage_intro_logic_locked"), failures, "Stage1 should disable player normal logic during menu preview and intro animation.")
	_expect(source.contains("set_player_canvas_layers_visible"), failures, "Stage1 should hide player CanvasLayers while in monitor preview.")
	_expect(source.contains("play_intro_observation_fill"), failures, "Stage1 should let the player observation meter fill through animation logic.")


func _test_stage_scene_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE1_SCENE)
	_expect(source.contains("ElectricFlicker2D"), failures, "Stage1 should contain an ElectricFlicker2D node for intro lights.")
	_expect(source.contains("electric_burst_particles.tscn"), failures, "Stage1 should reference electric burst particles.")
	_expect(source.contains("observation_burst_particles.tscn"), failures, "Stage1 should reference observation burst particles.")
	_expect(source.contains("observation_anchor_path"), failures, "Stage1 should anchor the observation burst near the authored player intro mark.")
	_expect(source.contains("stage_foreground_dust_particles.tscn"), failures, "Stage1 should reference foreground dust particles.")
	_expect(source.contains("pixel_slice_burst_scene"), failures, "Stage1 fragile obstacle should reference the pixel slice burst VFX.")
	_expect(source.contains("EyeTeleportPoints"), failures, "Stage1 should contain authored EyeTeleportPoint presets for the weapon platform.")
	_expect(source.contains("carried_node_paths"), failures, "Stage1 eye platform should carry the knife pickup during teleport.")


func _test_stage_scene_loads(failures: Array[String]) -> void:
	_expect(load(STAGE1_SCENE) != null, failures, "Stage1 should load with the intro/VFX/eye-platform wiring.")


func _test_dialogue_contract(failures: Array[String]) -> void:
	var source := _read_text(STAGE1_DIALOGUE)
	_expect(source.contains("观测") and source.contains("小刀"), failures, "Stage1 dialogue should hint that observing the eye platform can refresh the knife.")
	_expect(source.contains("砍") or source.contains("切开"), failures, "Stage1 dialogue should point the player back to breaking the fragile door/wall.")


func _test_electric_vfx_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(ELECTRIC_FLICKER_SCRIPT), failures, "ElectricFlicker2D script should exist.")
	_expect(ResourceLoader.exists(ELECTRIC_BURST_SCRIPT), failures, "ElectricBurst2D script should exist.")
	_expect(ResourceLoader.exists(ELECTRIC_SPARK_SCENE), failures, "Electric spark particle scene should exist.")
	_expect(ResourceLoader.exists(ELECTRIC_BURST_SCENE), failures, "Electric burst particle scene should exist.")
	_expect(ResourceLoader.exists(ELECTRIC_OBSERVATION_SCENE), failures, "Observation burst particle scene should exist.")


func _test_player_intro_observation_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(PLAYER_SCRIPT), failures, "PlayerComponent C# script should exist.")
	var source := _read_text(PLAYER_SCRIPT)
	_expect(source.contains("set_stage_intro_logic_locked"), failures, "PlayerComponent should expose a stage intro logic lock.")
	_expect(source.contains("_stageIntroLogicLocked"), failures, "PlayerComponent should skip normal process/physics while intro-locked.")
	_expect(source.contains("set_player_canvas_layers_visible"), failures, "PlayerComponent should expose a CanvasLayer visibility API for authored player HUD layers.")
	_expect(source.contains("show_intro_observation_meter"), failures, "PlayerComponent should expose the observation meter before the intro fill.")
	_expect(source.contains("play_intro_observation_fill"), failures, "PlayerComponent should animate the observation value instead of using normal observation ticking.")
	_expect(source.contains("restore_player_canvas_layers"), failures, "PlayerComponent should restore normal player HUD layers after the intro animation.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
