extends SceneTree

const BASE_STAGE_SOURCE := "res://scripts/csharp/Game/BaseStage.cs"
const GAME_SOURCE := "res://scripts/csharp/Game/Game.cs"
const PLAYER_SOURCE := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const STAGE1_SOURCE := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE2_SOURCE := "res://scripts/csharp/Game/Stage/Stage2.cs"
const STAGE3_SOURCE := "res://scripts/csharp/Game/Stage/Stage3.cs"
const STAGE4_SOURCE := "res://scripts/csharp/Game/Stage/Stage4.cs"
const WINDOW_EXPAND_PICKUP_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowExpandUnlockPickup.cs"
const WINDOW_ALIGN_TARGET_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowAlignTarget.cs"
const WINDOW_CALCULATOR_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowCalculator.cs"
const MECHANISM_BUTTON_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/MechanismButton2D.cs"
const WINDOW_RESIZE_BUTTON_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/WindowResizeButton2D.cs"


func _init() -> void:
	var failures: Array[String] = []
	_test_player_boundary(failures)
	_test_stage_boundaries(failures)
	_test_window_calculator_boundary(failures)

	if failures.is_empty():
		print("CSHARP_TYPE_BOUNDARIES_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_player_boundary(failures: Array[String]) -> void:
	var base_stage := _read_text(BASE_STAGE_SOURCE)
	var game := _read_text(GAME_SOURCE)
	var player := _read_text(PLAYER_SOURCE)

	_expect(base_stage.contains("public PlayerComponent? player;"), failures, "BaseStage.player should be strongly typed as PlayerComponent.")
	_expect(game.contains("current_stage.player = _player;"), failures, "Game should assign the typed PlayerComponent directly to stages.")
	_expect(not game.contains("_player.Call(\"play_death_and_revive\"") and not game.contains("_player.Call(\"can_use_camera_pause\"") and not game.contains("_player.Call(\"seal_camera_pause\""), failures, "Game should call PlayerComponent methods directly.")
	_expect(player.contains("private LaserBeam2D? _playerLaser;"), failures, "PlayerComponent should keep the authored laser as LaserBeam2D, not Node.")
	_expect(not player.contains("_playerLaser.Call(\"set_source\""), failures, "PlayerComponent should call LaserBeam2D.set_source directly.")
	_expect(not player.contains("_playerLaser?.Call(\"set_active\""), failures, "PlayerComponent should call LaserBeam2D.set_active directly.")
	_expect(player.contains("private WindowBoundsManager? ResolveWindowBoundsManager()"), failures, "PlayerComponent should resolve WindowBoundsManager as a concrete C# type.")
	_expect(not player.contains("Call(\"begin_temporary_edges\"") and not player.contains("Call(\"end_temporary_edges\""), failures, "PlayerComponent window-expand should call WindowBoundsManager directly.")


func _test_stage_boundaries(failures: Array[String]) -> void:
	var stage1 := _read_text(STAGE1_SOURCE)
	var stage2 := _read_text(STAGE2_SOURCE)
	var stage3 := _read_text(STAGE3_SOURCE)
	var stage4 := _read_text(STAGE4_SOURCE)
	var window_expand_pickup := _read_text(WINDOW_EXPAND_PICKUP_SOURCE)

	_expect(not stage1.contains("player?.Call(\"freeze\"") and not stage1.contains("player?.Call(\"set_paused\""), failures, "Stage1 should call PlayerComponent gameplay lock methods directly.")
	_expect(not stage1.contains("player?.HasMethod(\"set_stage_intro_logic_locked\"") and not stage1.contains("player.Call(\"set_stage_intro_logic_locked\""), failures, "Stage1 intro should call PlayerComponent intro methods directly.")
	_expect(not stage1.contains("player.HasMethod(\"prepare_intro_observation_animation\"") and not stage1.contains("player.Call(\"prepare_intro_observation_animation\""), failures, "Stage1 intro observation should use typed PlayerComponent methods.")

	_expect(stage2.contains("private LaserUnlockPickup? _laserUnlockPickup;"), failures, "Stage2 should type its laser pickup as LaserUnlockPickup.")
	_expect(stage2.contains("_laserUnlockPickup.LaserUnlocked += OnLaserUnlocked"), failures, "Stage2 should subscribe to the C# laser pickup event directly.")
	_expect(not stage2.contains("player.Call(\"spend_observation\""), failures, "Stage2 should call PlayerComponent.spend_observation directly.")
	_expect(not stage2.contains("player?.Call(\"freeze\"") and not stage2.contains("player?.Call(\"set_paused\""), failures, "Stage2 should call PlayerComponent/CharacterComponent methods directly for gameplay locks.")

	_expect(not stage3.contains("unlock_window_expand"), failures, "Stage3 should not unlock F; Stage4 owns PlayerComponent.unlock_window_expand.")
	_expect(not stage4.contains("player?.HasMethod(\"unlock_window_expand\"") and not window_expand_pickup.contains("player?.HasMethod(\"unlock_window_expand\""), failures, "Stage4 window-expand path should not use HasMethod for PlayerComponent.unlock_window_expand.")
	_expect(not stage4.contains("player.Call(\"unlock_window_expand\"") and not stage4.contains("player?.Call(\"unlock_window_expand\"") and not window_expand_pickup.contains("player.Call(\"unlock_window_expand\"") and not window_expand_pickup.contains("player?.Call(\"unlock_window_expand\""), failures, "Stage4 window-expand path should call PlayerComponent.unlock_window_expand directly.")
	_expect(window_expand_pickup.contains("player.unlock_window_expand()"), failures, "WindowExpandUnlockPickup should directly call PlayerComponent.unlock_window_expand for the opening ability pickup.")
	_expect(stage3.contains("private WindowBoundsManager? ResolveWindowBoundsManager()"), failures, "Stage3 should resolve WindowBoundsManager as a concrete C# type.")
	_expect(not stage3.contains("manager.Call(\"begin_temporary_edges\"") and not stage3.contains("manager.Call(\"end_temporary_edges\""), failures, "Stage3 should call WindowBoundsManager temporary edge methods directly.")
	_expect(stage3.contains("button.TriggeredEvent +=") and not stage3.contains("button.triggered +="), failures, "Stage3 should subscribe to mechanism buttons through pure C# events.")


func _test_window_calculator_boundary(failures: Array[String]) -> void:
	var align_target := _read_text(WINDOW_ALIGN_TARGET_SOURCE)
	var calculator := _read_text(WINDOW_CALCULATOR_SOURCE)
	var mechanism_button := _read_text(MECHANISM_BUTTON_SOURCE)
	var resize_button := _read_text(WINDOW_RESIZE_BUTTON_SOURCE)
	_expect(mechanism_button.contains("public event Action<MechanismButton2D, int>? TriggeredEvent;"), failures, "MechanismButton2D should expose pure C# events for C# consumers while retaining Godot signals.")
	_expect(align_target.contains("private WindowBoundsManager? ResolveWindowBoundsManager()"), failures, "WindowAlignTarget should resolve WindowBoundsManager as a concrete C# type.")
	_expect(not align_target.contains("HasMethod(\"get_target_rect\"") and not align_target.contains("Call(\"get_target_rect\"") and not align_target.contains("Call(\"capture_base_window\""), failures, "WindowAlignTarget should call WindowBoundsManager directly.")
	_expect(calculator.contains("private WindowBoundsManager? ResolveManager()"), failures, "WindowCalculator should resolve WindowBoundsManager as a concrete C# type.")
	_expect(not calculator.contains("manager.Call(\"begin_temporary_edges\"") and not calculator.contains("manager.Call(\"end_temporary_edges\""), failures, "WindowCalculator should call WindowBoundsManager methods directly.")
	_expect(resize_button.contains("private WindowBoundsManager? _resolve_manager()"), failures, "WindowResizeButton2D should resolve WindowBoundsManager as a concrete C# type.")
	_expect(resize_button.contains("TriggeredEvent += _on_triggered") and resize_button.contains("ActivationStartedEvent += _on_activation_started"), failures, "WindowResizeButton2D should subscribe through pure C# events instead of Connect.")
	_expect(not resize_button.contains("manager.Call(\"apply_permanent_edges\"") and not resize_button.contains("manager.Call(\"begin_temporary_edges\"") and not resize_button.contains("Call(\"end_temporary_edges\""), failures, "WindowResizeButton2D should call WindowBoundsManager methods directly.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	return "" if file == null else file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
