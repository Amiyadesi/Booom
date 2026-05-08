extends SceneTree

const COORDINATOR_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2Phase3ChaseCoordinator.cs"
const SPAWNER_SCRIPT := "res://scenes/Game/Stage/phase3_chase_platform_spawner.gd"
const PLATFORM_SCRIPT := "res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.gd"
const BOSS_SCRIPT := "res://scenes/EntityOrgan/Boss/polygon_boss.gd"
const PHASE3_STATE_SCRIPT := "res://scenes/EntityOrgan/Boss/States/phase3_state.gd"
const MINION_SCRIPT := "res://scenes/EntityOrgan/Boss/boss_minion.gd"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"


func _init() -> void:
	var failures: Array[String] = []
	_test_phase3_loop_contract(failures)

	if failures.is_empty():
		print("PHASE3_CHASE_LOOP_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_phase3_loop_contract(failures: Array[String]) -> void:
	var coordinator := _read_text(COORDINATOR_SCRIPT)
	var spawner := _read_text(SPAWNER_SCRIPT)
	var platform := _read_text(PLATFORM_SCRIPT)
	var boss := _read_text(BOSS_SCRIPT)
	var phase3_state := _read_text(PHASE3_STATE_SCRIPT)
	var minion := _read_text(MINION_SCRIPT)
	var stage2 := _read_text(STAGE2_SCRIPT)

	_expect(not coordinator.contains("TryLoopChaseAtViewportEdge"), failures, "Phase3 coordinator should not auto-loop from viewport edges; Stage2 EndArea owns the loop trigger.")
	_expect(coordinator.contains("loop_chase_back_to_start") and coordinator.contains("LoopChaseBackToStartAsync") and coordinator.contains("PlayFlash()"), failures, "Phase3 loop should expose an explicit EndArea-triggered reset and flash before resetting the chase actors.")
	_expect(coordinator.contains("reset_all_platforms"), failures, "Phase3 edge loops should refresh the dynamic chase platform pool.")
	_expect(coordinator.contains("reset_phase3_chase_minions"), failures, "Phase3 edge loops should teleport/refresh boss minions with the boss.")
	_expect(coordinator.contains("return_point_path") and coordinator.contains("return_player_to_return_point"), failures, "Phase3 return portal should send the player back to the authored Stage2 boss-room return point.")
	_expect(coordinator.contains("ResetBodyVelocity"), failures, "Phase3 loop should clear stale player velocity after teleporting back.")
	_expect(not coordinator.contains("GetNodesInGroup"), failures, "Phase3 loop should keep using explicit NodePaths instead of group lookups.")

	_expect(spawner.contains("spawn_right_x") and spawner.contains("recycle_left_x"), failures, "Phase3 spawner should model right-entry and left-exit horizontal platforms.")
	_expect(spawner.contains("reset_all_platforms"), failures, "Phase3 spawner should expose a whole-pool reset method.")
	_expect(spawner.contains("_get_horizontal_spawn_x") and spawner.contains("_get_horizontal_recycle_x"), failures, "Phase3 spawner should derive horizontal spawn/recycle edges in one place.")
	_expect(platform.contains("HORIZONTAL_LEFT"), failures, "Boss chase platform should support leftward horizontal motion.")

	_expect(boss.contains("reset_phase3_chase_minions"), failures, "PolygonBoss should expose a Phase3 minion reset hook for pseudo-infinite chase loops.")
	_expect(boss.contains("clear_phase3_chase_minions"), failures, "PolygonBoss should expose a Phase3 minion cleanup hook for defeat.")
	_expect(phase3_state.contains("reset_minions_for_chase_loop") and phase3_state.contains("clear_minions_for_boss_death"), failures, "PolygonBoss Phase3 state should snap minions on loops and destroy them on boss death.")
	_expect(minion.contains("force_guard_position") and minion.contains("destroy_from_boss_death"), failures, "BossMinion should expose guard-position snap and boss-death cleanup hooks.")
	_expect(stage2.contains("ConnectPhase3EndArea") and stage2.contains("Phase3HorizontalChaseRoute/EndArea"), failures, "Stage2 should wire the authored Phase3 EndArea as the only chase-loop trigger.")
	_expect(stage2.contains("loop_chase_back_to_start"), failures, "Stage2 EndArea should call the coordinator loop method when the player enters it.")
	_expect(stage2.contains("return_point_path") and stage2.contains("ReturnPoint"), failures, "Stage2 should wire the external chase route ReturnPoint into the coordinator.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
