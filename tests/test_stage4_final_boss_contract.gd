extends SceneTree

const FINAL_BOSS_SCRIPT := "res://scripts/csharp/EntityOrgan/FinalBoss/FinalBoss.cs"
const FINAL_BOSS_SCENE := "res://scenes/EntityOrgan/FinalBoss/final_boss.tscn"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE4_SCRIPT := "res://scripts/csharp/Game/Stage/Stage4.cs"
const STAGE4_SCENE := "res://scenes/Game/Stage/stage4.tscn"
const STAGE4_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage4.dialogue"

const EXPECTED_PHASES := [
	"edge_escape",
	"window_tug",
	"camera_detach",
]

const STAGE4_TITLES := [
	"stage4_t01_arrival",
	"stage4_t02_boss_awake",
	"stage4_t03_window_tug",
	"stage4_t04_camera_detach",
	"stage4_t05_boss_defeated",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_final_boss_contract(failures)
	_test_stage4_script_and_dialogue_contract(failures)
	await _test_stage4_scene_contract(failures)
	await _test_stage3_to_stage4_route(failures)
	await _test_final_boss_runtime_phase_flow(failures)
	await process_frame

	if failures.is_empty():
		print("STAGE4_FINAL_BOSS_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_final_boss_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(FINAL_BOSS_SCRIPT), failures, "FinalBoss script should exist.")
	_expect(ResourceLoader.exists(FINAL_BOSS_SCENE), failures, "FinalBoss scene should exist.")
	_expect(ResourceLoader.exists(FINAL_BOSS_SCRIPT) and load(FINAL_BOSS_SCRIPT) != null, failures, "FinalBoss script should load.")
	_expect(ResourceLoader.exists(FINAL_BOSS_SCENE) and load(FINAL_BOSS_SCENE) != null, failures, "FinalBoss scene should load.")

	var source := _read_text(FINAL_BOSS_SCRIPT)
	_expect(source.contains("partial class FinalBoss"), failures, "FinalBoss should remain the C# authoritative implementation.")
	_expect(not source.contains("perform_ui_deception"), failures, "FinalBoss should not keep fake UI deception as a phase.")
	_expect(not source.contains("spawn_fake_error"), failures, "FinalBoss should not spawn fake error panels.")
	_expect(source.contains("PhaseEdgeEscape") and source.contains("PhaseWindowTug") and source.contains("PhaseCameraDetach"), failures, "FinalBoss should define the latest three named phases.")
	for phase in EXPECTED_PHASES:
		_expect(source.contains(phase), failures, "FinalBoss should expose phase name: %s" % phase)
	_expect(source.contains("Phase2HealthRatio = 0.70f") and source.contains("Phase3HealthRatio = 0.35f"), failures, "FinalBoss should transition at 70% and 35% health.")
	_expect(source.contains("MainViewportVisibility") and source.contains("VisibilityState"), failures, "FinalBoss should use main viewport visibility for damage/regen.")
	_expect(source.contains("visible_damage_per_second") and source.contains("offscreen_regen_per_second"), failures, "FinalBoss should take visible damage and regenerate offscreen.")
	_expect(source.contains("perform_edge_escape"), failures, "Phase 1 should keep an edge escape behavior.")
	_expect(source.contains("perform_window_tug"), failures, "Phase 2 should shrink the window through WindowBoundsManager.")
	_expect(source.contains("trigger_phase3_camera_detach"), failures, "Phase 3 should detach camera/window control.")
	_expect(source.contains("begin_temporary_edges") and source.contains("end_temporary_edges"), failures, "FinalBoss should use temporary window edges for tug attacks.")
	_expect(source.contains("restore_base_window"), failures, "FinalBoss should restore the authored game window after attacks/defeat.")


func _test_stage4_script_and_dialogue_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(STAGE4_SCRIPT), failures, "Stage4 C# script should exist.")
	_expect(ResourceLoader.exists(STAGE4_SCENE), failures, "Stage4 greybox scene should exist.")
	_expect(ResourceLoader.exists(STAGE4_DIALOGUE), failures, "Stage4 dialogue resource should exist.")
	_expect(ResourceLoader.exists(STAGE4_SCRIPT) and load(STAGE4_SCRIPT) != null, failures, "Stage4 script should load.")
	_expect(ResourceLoader.exists(STAGE4_SCENE) and load(STAGE4_SCENE) != null, failures, "Stage4 scene should load.")

	var source := _read_text(STAGE4_SCRIPT)
	_expect(source.contains("partial class Stage4"), failures, "Stage4 should be implemented in C#.")
	_expect(source.contains("StageLevelId = 4"), failures, "Stage4 should store one-shot flags under LevelModule stage 4.")
	_expect(source.contains("FinalBoss") and source.contains("phase_changed") and source.contains("defeated"), failures, "Stage4 should connect FinalBoss phase and defeat signals.")
	_expect(source.contains("trigger_phase3_camera_detach") and source.contains("restore_phase3_camera_detach"), failures, "Stage4 should own Phase3 camera detach/restore.")
	for title in STAGE4_TITLES:
		_expect(source.contains(title), failures, "Stage4.cs should reference dialogue title: %s" % title)

	var dialogue := _read_text(STAGE4_DIALOGUE)
	for title in STAGE4_TITLES:
		_expect(dialogue.contains("~ %s" % title), failures, "stage4.dialogue should expose title: %s" % title)


func _test_stage4_scene_contract(failures: Array[String]) -> void:
	var packed := load(STAGE4_SCENE) as PackedScene
	_expect(packed != null, failures, "stage4.tscn should load as a PackedScene.")
	if packed == null:
		return

	var stage := packed.instantiate()
	_expect(stage.get("dialogue_resource") != null, failures, "Stage4 root should assign stage4.dialogue as dialogue_resource.")

	var return_door := stage.get_node_or_null("ReturnDoor")
	_expect(return_door != null, failures, "Stage4 should keep a return door to Stage3.")
	if return_door != null:
		_expect(return_door.get("door_id") == &"stage4_enter", failures, "Stage4 return/entry door id should be stage4_enter.")
		_expect(int(return_door.get("target_stage_id")) == 3, failures, "Stage4 entry door should return to Stage3.")
		_expect(return_door.get("target_door_id") == &"stage3_end", failures, "Stage4 return door should target Stage3 end.")

	_expect(stage.get_node_or_null("FinalBossArena/FinalBoss") != null, failures, "Stage4 greybox should instance FinalBoss inside the arena.")
	_expect(stage.get_node_or_null("FinalBossArena/BossStartTrigger") is Area2D, failures, "Stage4 should have an authored boss start trigger.")
	_expect(stage.get_node_or_null("FinalBossArena/TileMapLayer_Terrain") is TileMapLayer, failures, "Stage4 terrain should use TileMapLayer, not StaticBody2D.")
	_expect(stage.get_node_or_null("FinalBossArena/Phase3HintLabel") is Label, failures, "Stage4 should have a Phase 3 drag-window hint label.")
	_expect(stage.get_node_or_null("FinalBossArena/VictoryBeacon") != null, failures, "Stage4 should have a victory beacon revealed after boss defeat.")

	stage.free()


func _test_stage3_to_stage4_route(failures: Array[String]) -> void:
	var packed := load(STAGE3_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage3 scene should still load.")
	if packed == null:
		return

	var stage := packed.instantiate()
	var end_door := stage.get_node_or_null("Stage4Door")
	_expect(end_door != null, failures, "Stage3 should expose a Stage4Door from the current end platform.")
	if end_door != null:
		_expect(end_door.get("door_id") == &"stage3_end", failures, "Stage3 final door id should be stage3_end.")
		_expect(int(end_door.get("target_stage_id")) == 4, failures, "Stage3 final door should target Stage4.")
		_expect(end_door.get("target_door_id") == &"stage4_enter", failures, "Stage3 final door should target Stage4 enter.")
	stage.free()


func _test_final_boss_runtime_phase_flow(failures: Array[String]) -> void:
	var packed := load(FINAL_BOSS_SCENE) as PackedScene
	_expect(packed != null, failures, "FinalBoss scene should load for runtime phase flow.")
	if packed == null:
		return

	var boss := packed.instantiate()
	root.add_child(boss)
	await process_frame

	_expect(boss.has_method("get_current_phase"), failures, "FinalBoss should expose get_current_phase for Stage4/tests.")
	_expect(boss.has_method("take_damage"), failures, "FinalBoss should expose take_damage.")
	_expect(boss.has_method("is_defeated"), failures, "FinalBoss should expose is_defeated.")
	if not boss.has_method("get_current_phase") or not boss.has_method("take_damage") or not boss.has_method("is_defeated"):
		boss.queue_free()
		return

	var phases: Array[String] = []
	var defeated_seen := [false]
	boss.connect("phase_changed", func(phase: String) -> void:
		phases.append(phase)
	)
	boss.connect("defeated", func() -> void:
		defeated_seen[0] = true
	)

	_expect(boss.call("get_current_phase") == "edge_escape", failures, "FinalBoss should start in edge_escape.")
	var max_health := int(boss.get("max_health"))
	boss.call("take_damage", int(ceil(max_health * 0.31)))
	await process_frame
	_expect(boss.call("get_current_phase") == "window_tug", failures, "FinalBoss should enter window_tug after crossing 70% health.")
	boss.call("take_damage", int(ceil(max_health * 0.36)))
	await process_frame
	_expect(boss.call("get_current_phase") == "camera_detach", failures, "FinalBoss should enter camera_detach after crossing 35% health.")
	boss.call("take_damage", max_health)
	await process_frame
	_expect(bool(boss.call("is_defeated")), failures, "FinalBoss should report defeated after health reaches zero.")
	_expect(defeated_seen[0], failures, "FinalBoss should emit defeated on zero health.")
	_expect(phases.has("window_tug") and phases.has("camera_detach"), failures, "FinalBoss should emit phase_changed for the later phases.")
	boss.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
