extends SceneTree

const FINAL_BOSS_SCRIPT := "res://scripts/csharp/EntityOrgan/FinalBoss/FinalBoss.cs"
const FINAL_BOSS_SCENE := "res://scenes/EntityOrgan/FinalBoss/final_boss.tscn"
const POLYGON_PROJECTILE_SCENE := "res://scenes/EntityOrgan/Boss/polygon_boss_projectile_2d.tscn"
const POLYGON_PROJECTILE_SCRIPT := "res://scenes/EntityOrgan/Boss/polygon_boss_projectile_2d.gd"
const BOSS_LASER_MATERIAL := "res://scenes/EntityOrgan/Boss/boss_laser_shader.tres"
const FINAL_BOSS_PHASE_UI := "res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_ui.gd"
const FINAL_BOSS_PHASE_WINDOW := "res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_window.gd"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE4_SCRIPT := "res://scripts/csharp/Game/Stage/Stage4.cs"
const STAGE4_SCENE := "res://scenes/Game/Stage/stage4.tscn"
const STAGE4_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage4.dialogue"
const STAGE5_SCRIPT := "res://scripts/csharp/Game/Stage/Stage5.cs"
const STAGE5_SCENE := "res://scenes/Game/Stage/stage5.tscn"
const STAGE5_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage5.dialogue"
const GAME_SOURCE := "res://scripts/csharp/Game/Game.cs"
const WINDOW_BOUNDS_MANAGER_SOURCE := "res://scripts/csharp/CoreOrgan/Window/WindowBoundsManager.cs"
const WINDOW_EXPAND_PICKUP_SCENE := "res://scenes/StageOrgan/Interactables/window_expand_unlock_pickup.tscn"
const WINDOW_EXPAND_PICKUP_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/WindowExpandUnlockPickup.cs"
const WINDOW_EXPAND_PICKUP_TEXTURE := "res://assets/pickups/window_expand_unlock_core.png"

const EXPECTED_PHASES := [
	"phase1_tracking",
	"phase2_window_tug",
	"phase3_camera_detach",
]

const STAGE4_TITLES := [
	"stage4_t01_arrival",
	"stage4_t02_window_expand_unlock",
	"stage4_t06_boss_defeated",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_final_boss_contract(failures)
	_test_stage4_script_and_dialogue_contract(failures)
	await _test_stage4_scene_contract(failures)
	await _test_stage3_to_stage4_route(failures)
	await _test_stage4_to_stage5_ending_contract(failures)
	await _test_stage5_runtime_ending_trigger(failures)
	await _test_projectile_vfx_parent_contract(failures)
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
	_expect(not FileAccess.file_exists(FINAL_BOSS_PHASE_UI), failures, "Unused FinalBoss phase UI GDScript placeholder should be deleted.")
	_expect(not FileAccess.file_exists(FINAL_BOSS_PHASE_WINDOW), failures, "Unused FinalBoss phase window GDScript placeholder should be deleted.")
	_expect(not source.contains("perform_ui_deception"), failures, "FinalBoss should not keep fake UI deception as a phase.")
	_expect(not source.contains("spawn_fake_error"), failures, "FinalBoss should not spawn fake error panels.")
	_expect(source.contains("Phase1Tracking") and source.contains("Phase2WindowTug") and source.contains("Phase3CameraDetach"), failures, "FinalBoss should define the complete three named phases.")
	for phase in EXPECTED_PHASES:
		_expect(source.contains(phase), failures, "FinalBoss should expose phase name: %s" % phase)
	_expect(source.contains("Phase2HealthRatio = 0.70f") and source.contains("Phase3HealthRatio = 0.35f"), failures, "FinalBoss should transition at 70% and 35% health.")
	_expect(source.contains("MainViewportVisibility") and source.contains("VisibilityState"), failures, "FinalBoss should use main viewport visibility for damage/regen.")
	_expect(source.contains("visible_damage_per_second") and source.contains("offscreen_regen_per_second"), failures, "FinalBoss should take visible damage and regenerate offscreen.")
	_expect(source.contains("phase_health_cap_ratio") or source.contains("GetPhaseHealthCap"), failures, "Offscreen regen should cap at the current phase health ceiling.")
	_expect(source.contains("spawn_points_path") and source.contains("SpawnPoints"), failures, "FinalBoss should read authored SpawnPoints instead of moving them with the boss.")
	_expect(source.contains("FireSpreadBullets") and source.contains("SpawnProjectile"), failures, "Phase 1/2 should fire aimed spread projectiles.")
	_expect(source.contains("BossLaserBeam") and source.contains("BeginLaserSweep"), failures, "FinalBoss should own a reusable BossLaserBeam sweep.")
	_expect(source.contains("LaserWarningLine") and source.contains("laser_warning_seconds"), failures, "FinalBoss laser sweeps should have an authored pre-fire warning line and windup duration.")
	_expect(source.contains("BeginLaserWarning") and source.contains("TickLaserWarning") and source.contains("_laserWarningActive"), failures, "FinalBoss should wind up laser attacks before enabling the damaging beam.")
	_expect(source.contains("AudioCue.BossPreAttack") and source.find("AudioCue.BossPreAttack") < source.find("AudioCue.BossLaser"), failures, "FinalBoss should play a pre-attack cue before the laser cue.")
	_expect(source.contains("boss_laser_shader.tres") and source.contains("ApplyBossLaserMaterial") and source.contains("Duplicate(true)"), failures, "FinalBoss should use a duplicated boss laser material, not the player laser .tres.")
	_expect(source.contains("PerformPhase1Tracking"), failures, "Phase 1 should run fixed-point tracking attacks.")
	_expect(source.contains("PerformPhase2WindowTug"), failures, "Phase 2 should shrink the window and apply gravity pressure.")
	_expect(source.contains("apply_timed_edges"), failures, "Phase 2 window crush should use WindowBoundsManager.apply_timed_edges.")
	_expect(source.contains("apply_external_force"), failures, "Phase 2 gravity should call PlayerComponent.apply_external_force.")
	_expect(source.contains("_windowCrushHoldRemaining") and source.contains("CanStartGravityPressure"), failures, "Phase 2 should keep timed window crush and gravity pressure in a readable non-overlapping rhythm.")
	_expect(source.contains("is_phase2_pressure_active") and source.contains("counter_phase2_pressure"), failures, "Phase 2 should expose an explicit active-pressure counter for Stage4 F feedback.")
	_expect(source.contains("trigger_phase3_camera_detach"), failures, "Phase 3 should detach camera/window control.")
	_expect(source.contains("PerformPhase3CameraDetach"), failures, "Phase 3 should run flee/still camera-detach behavior.")
	_expect(source.contains("StartPhase3Still") and source.contains("AudioCue.WindowAlignSuccess"), failures, "Phase 3 still windows should provide an audible vulnerability cue.")
	_expect(source.contains("restore_base_window"), failures, "FinalBoss should restore the authored game window after attacks/defeat.")
	_expect(source.contains("SpawnPhase3BoundaryAttack") and source.contains("TickPhase3BoundaryAttacks") and source.contains("Phase3FinalBossLayer"), failures, "Phase 3 should use main-window boundary attacks against the subwindow rect.")
	_expect(source.contains("TeleportPhase3BossOutsideSubWindow") and source.contains("GetPhase3SubWindowWorldRect"), failures, "Phase 3 catch loop should damage the boss while contained, then make it escape outside the broken subwindow view.")
	_expect(source.contains("TeleportToHiddenSpawnPoint") and source.contains("IsSpawnPointVisibleToMainViewport"), failures, "Phase 1 observed damage should teleport FinalBoss to a spawn point outside the current viewport when possible.")
	_expect(source.contains("SelectFallbackPhase3EscapePosition") and not source.contains("bestPosition = roamBounds.Position + new Vector2(_rng.Randf() * roamBounds.Size.X"), failures, "Phase 3 escape fallback should choose a position outside the subwindow instead of randomly landing back inside it.")
	_expect(not source.contains("MoveBossToMainWindowLayer") and not source.contains("ReturnBossToStageWindowLayer"), failures, "Phase 3 should keep FinalBoss in the Stage4 subwindow world instead of reparenting it into the main-window overlay.")
	_expect(not source.contains("MouseDefenseLine") and not source.contains("TickPhase3MouseDefense") and not source.contains("IsPhase3LaserBlockedByMouse"), failures, "Phase 3 should delete the old mouse defense line and laser blocking mechanic.")
	_expect(not source.contains("DestroyPhase3ProjectileNearMouse") and not source.contains("phase3_mouse_"), failures, "Phase 3 should not keep click-to-delete projectile mouse defense exports or handlers.")
	var window_source := _read_text(WINDOW_BOUNDS_MANAGER_SOURCE)
	_expect(window_source.contains("public void end_timed_edges"), failures, "WindowBoundsManager should expose cancellable timed edges so FinalBoss counters do not restore unrelated temporary F effects.")
	_expect(window_source.contains("ClampRectToScreen") and window_source.contains("public Rect2I clamp_rect_to_screen"), failures, "WindowBoundsManager should expose a shared screen-safe rect clamp for Phase3 forced/restore window rects.")

	var scene_source := _read_text(FINAL_BOSS_SCENE)
	_expect(scene_source.contains("BossLaserBeam"), failures, "FinalBoss scene should contain a BossLaserBeam child.")
	_expect(scene_source.contains("LaserWarningLine") and scene_source.contains("visible = false"), failures, "FinalBoss scene should author a hidden LaserWarningLine child.")
	_expect(scene_source.contains("polygon_boss_projectile_2d.tscn"), failures, "FinalBoss scene should reference the reusable polygon projectile scene.")
	_expect(scene_source.contains("receiver_path = NodePath(\"..\")"), failures, "FinalBoss Hurtbox should explicitly forward hits to the FinalBoss root receiver.")
	_expect(scene_source.contains("rect = Rect2(-96") or scene_source.contains("rect = Rect2(-100"), failures, "FinalBoss MainViewportVisibility should cover the boss body instead of using the tiny default rect.")
	var material_source := _read_text(BOSS_LASER_MATERIAL)
	_expect(material_source.contains("shader_parameter/thickness = 0.032"), failures, "Boss laser material should keep the authored thin core thickness.")


func _test_stage4_script_and_dialogue_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(STAGE4_SCRIPT), failures, "Stage4 C# script should exist.")
	_expect(ResourceLoader.exists(STAGE4_SCENE), failures, "Stage4 scene should exist.")
	_expect(ResourceLoader.exists(STAGE4_DIALOGUE), failures, "Stage4 dialogue resource should exist.")
	_expect(ResourceLoader.exists(STAGE4_SCRIPT) and load(STAGE4_SCRIPT) != null, failures, "Stage4 script should load.")
	_expect(ResourceLoader.exists(STAGE4_SCENE) and load(STAGE4_SCENE) != null, failures, "Stage4 scene should load.")

	var source := _read_text(STAGE4_SCRIPT)
	var game_source := _read_text(GAME_SOURCE)
	var pickup_source := _read_text(WINDOW_EXPAND_PICKUP_SCRIPT)
	_expect(source.contains("partial class Stage4"), failures, "Stage4 should be implemented in C#.")
	_expect(source.contains("StageLevelId = 4"), failures, "Stage4 should store one-shot flags under LevelModule stage 4.")
	_expect(source.contains("FinalBoss") and source.contains("phase_changed") and source.contains("defeated"), failures, "Stage4 should connect FinalBoss phase and defeat signals.")
	_expect(source.contains("health_changed") and source.contains("BossHealthBar"), failures, "Stage4 should connect FinalBoss health changes to an authored boss health HUD.")
	_expect(ResourceLoader.exists(WINDOW_EXPAND_PICKUP_SCRIPT), failures, "Stage4 should add a C# WindowExpandUnlockPickup script.")
	_expect(ResourceLoader.exists(WINDOW_EXPAND_PICKUP_SCENE), failures, "Stage4 should add an authored WindowExpandUnlockPickup scene.")
	_expect(ResourceLoader.exists(WINDOW_EXPAND_PICKUP_TEXTURE), failures, "Stage4 should keep the generated window-expand pickup texture imported as a project asset.")
	_expect(source.contains("WindowExpandUnlockPickup") and source.contains("WindowExpandUnlocked += OnWindowExpandUnlocked"), failures, "Stage4 should listen to the authored window-expand pickup instead of unlocking F from the boss trigger.")
	_expect(pickup_source.contains("unlock_window_expand") and pickup_source.contains("window_expand_unlocked"), failures, "WindowExpandUnlockPickup should unlock and persist the player's F window-expand ability.")
	var pickup_scene_source := _read_text(WINDOW_EXPAND_PICKUP_SCENE)
	_expect(pickup_scene_source.contains("window_expand_unlock_core.png") and pickup_scene_source.contains("CoreSprite"), failures, "WindowExpandUnlockPickup should use the generated pickup image, not only fallback vector shapes.")
	_expect(source.contains("trigger_phase3_camera_detach") and source.contains("restore_phase3_camera_detach"), failures, "Stage4 should own Phase3 camera detach/restore.")
	_expect(source.contains("SetStage4CameraFollowTarget") and source.contains("CameraZone/PhantomCamera2D"), failures, "Stage4 should bind the authored Stage4 PhantomCamera to the player on enter/restore.")
	_expect(not source.contains("_bossStartTrigger") and not source.contains("OnBossStartTriggerEntered") and not source.contains("StartFinalBossFromLegacyGate"), failures, "Stage4 should not keep the deleted BossStartTrigger activation path.")
	_expect(source.contains("start_final_boss_if_window_expand_already_unlocked") and source.contains("player?.is_window_expand_unlocked()"), failures, "Stage4 should auto-start from an already-unlocked F state without relying on a trigger area.")
	_expect(not source.contains("GdAccess.PlayerModule"), failures, "Stage4 should not read PlayerModule.custom directly; PlayerComponent is the window-expand unlock authority.")
	_expect(source.contains("StartFinalBossAfterWindowExpandUnlock") and pickup_source.find("unlock_window_expand") < pickup_source.find("EmitSignal"), failures, "Stage4 should unlock F from the pickup before starting the FinalBoss encounter.")
	_expect(not source.contains("UnlockWindowExpandAndQueueBossStart();"), failures, "BossStartTrigger should not be the normal first-time F unlock entrypoint.")
	_expect(source.contains("OnDialogueFinished") and source.contains("T02WindowExpandUnlock"), failures, "Stage4 should wait for the unlock dialogue before starting Boss when the dialogue is shown.")
	_expect(source.contains("SetFinalBossPresentationVisible(false)") and source.contains("SetFinalBossPresentationVisible(true)"), failures, "Stage4 should hide FinalBoss before pickup and reveal it when the encounter starts.")
	_expect(source.contains("WindowExpandBossCheckpoint") and source.contains("RecordWindowExpandBossCheckpoint") and source.contains("record_checkpoint"), failures, "Stage4 should record a post-unlock checkpoint before starting the FinalBoss encounter.")
	_expect(source.contains("get_phase3_respawn_position") and source.contains("get_save_progress_position") and source.contains("RegisterStage4RespawnProvider"), failures, "Stage4 should respawn/save from the post-unlock checkpoint during the FinalBoss fight.")
	_expect(source.contains("FinalBossDefeatedFlag = \"final_boss_defeated\"") and source.contains("ApplyFinalBossDefeatedState"), failures, "Stage4 should persist FinalBoss victory and re-enter with the victory exit already available.")
	_expect(source.contains("SetStageFlag(new StringName(FinalBossDefeatedFlag), true)") and source.contains("complete_level") and source.contains("quick_save"), failures, "Stage4 FinalBoss defeat should set the defeated flag, complete Stage4, and quick-save.")
	_expect(game_source.contains("get_save_progress_position") and game_source.contains("overridePosition"), failures, "Game.save_progress should let Stage4 prevent boss-fight exits from saving unsafe combat positions.")
	_expect(game_source.contains("MarkActiveGameplayCloseForResume") and not game_source.contains("save_progress();\n        GdAccess.StatsModule?.Set(\"clean_exit\", false);\n        GdAccess.StatsModule?.Set(\"is_in_game_flag\", false);"), failures, "Active gameplay close should keep is_in_game_flag true so next boot resumes instead of loading a menu with polluted slot state.")
	_expect(game_source.contains("StartNewGameFromMenu") and game_source.contains("new_game") and game_source.contains("set_laser_unlocked(false)") and game_source.contains("set_window_expand_unlocked(false)"), failures, "Menu Start should create a fresh slot state and clear any instantiated player ability flags.")
	_expect(source.contains("RequestStage4PlayableDialogueOnce") and source.contains("T06BossDefeated"), failures, "Stage4 should only use playable dialogue for the post-victory line now that combat barks are removed.")
	_expect(game_source.contains("request_playable_stage_dialogue") and game_source.contains("will_block_other_input") and game_source.contains("auto_advance"), failures, "Game should expose a playable dialogue path that auto-advances without swallowing gameplay input.")
	_expect(source.contains("is_phase2_pressure_active()") and source.contains("counter_phase2_pressure()"), failures, "Stage4 F counter should only spend when FinalBoss has an active Phase2 pressure beat.")
	_expect(source.contains("VictoryDoor") and source.contains("SetVictoryExitDoorAvailable"), failures, "Stage4 should reveal a normal exit door to Stage5 after FinalBoss defeat.")
	_expect(source.contains("SetDeferred(Area2D.PropertyName.Monitoring") and source.contains("SetDeferred(Area2D.PropertyName.Monitorable"), failures, "Stage4 VictoryDoor availability should defer Area2D monitoring changes for signal-safe scene transitions.")
	_expect(source.contains("BreakWindow") and source.contains("PlayPhase3BreakWindowSequence") and source.contains("ResetBreakWindowMaterial"), failures, "Stage4 should drive the authored BreakWindow black-window sequence when FinalBoss enters Phase3.")
	_expect(source.contains("phase3_forced_window_size = new(320, 180)") and source.contains("ApplyPhase3BrokenWindowStart"), failures, "Stage4 Phase3 should force the game subwindow to a 320x180 broken view.")
	_expect(source.contains("clamp_rect_to_screen") and source.contains("ClampPhase3WindowRect"), failures, "Stage4 Phase3 forced and restored window rects should be clamped through WindowBoundsManager.")
	_expect(source.contains("ForceStage4CameraPauseOn") and source.contains("ForceStage4CameraPauseOff"), failures, "Stage4 Phase3 should freeze the GameCamera, then restore it on retry/exit/defeat.")
	_expect(source.contains("shader_parameter/impact_point") and source.contains("shader_parameter/crack_width") and source.contains("shader_parameter/transparency"), failures, "Stage4 should set BreakWindow impact point, crack width, and transparency shader parameters.")
	_expect(source.contains("shader_parameter/break_progress") and source.contains("shader_parameter/point_jitter"), failures, "Stage4 should animate BreakWindow break progress and point jitter shader parameters.")
	_expect(not source.contains("shader_parameter/blackout_alpha") and not source.contains("shader_parameter/deep_black_alpha"), failures, "Stage4 should not require removed BreakWindow shader parameters; the restored shader only owns the original crack/break parameters.")
	_expect(source.contains("Duplicate(true)"), failures, "Stage4 should duplicate the BreakWindow ShaderMaterial before animating runtime shader parameters.")
	_expect(not source.contains("Phase3ChaseHintText") and not source.contains("VictoryExitHintText") and not source.contains("_phase3HintLabel.Text"), failures, "Stage4 should not rewrite authored flow into explicit dynamic tooltips; Phase3 teaching belongs to boss behavior/dialogue.")
	for title in STAGE4_TITLES:
		_expect(source.contains(title), failures, "Stage4.cs should reference dialogue title: %s" % title)

	var dialogue := _read_text(STAGE4_DIALOGUE)
	for title in STAGE4_TITLES:
		_expect(dialogue.contains("~ %s" % title), failures, "stage4.dialogue should expose title: %s" % title)
	for removed_title in ["stage4_t03_boss_awake", "stage4_t04_window_tug", "stage4_t05_camera_detach"]:
		_expect(not source.contains(removed_title), failures, "Stage4.cs should not request removed combat bark title: %s" % removed_title)
		_expect(not dialogue.contains("~ %s" % removed_title), failures, "stage4.dialogue should only expose the final approved Stage4 titles, not: %s" % removed_title)
	_expect(not dialogue.contains("F ") and not dialogue.contains("用 F") and not dialogue.contains("观测本身"), failures, "Stage4 combat dialogue should not read like control/mechanic tutorial text.")


func _test_stage4_scene_contract(failures: Array[String]) -> void:
	var packed := load(STAGE4_SCENE) as PackedScene
	_expect(packed != null, failures, "stage4.tscn should load as a PackedScene.")
	if packed == null:
		return

	var stage := packed.instantiate()
	_expect(stage.get("dialogue_resource") != null, failures, "Stage4 root should assign stage4.dialogue as dialogue_resource.")

	_expect(stage.get_node_or_null("TileLayer") is Node2D, failures, "Stage4 should group authored terrain/background under TileLayer.")
	_expect(stage.get_node_or_null("Mechanism") is Node2D, failures, "Stage4 should group doors and boss mechanisms under Mechanism.")
	var terrain_tilemap := stage.get_node_or_null("TileLayer/TileMapLayer") as TileMapLayer
	var bg_layer := stage.get_node_or_null("TileLayer/BgLayer") as TileMapLayer
	_expect(terrain_tilemap != null and terrain_tilemap.collision_enabled, failures, "Stage4 terrain should use a root TileLayer/TileMapLayer with collision enabled.")
	_expect(bg_layer != null and not bg_layer.collision_enabled, failures, "Stage4 background should use a root TileLayer/BgLayer without collision.")
	_expect(terrain_tilemap != null and terrain_tilemap.get_used_cells().size() >= 300, failures, "Stage4 TileMap terrain should be a complete authored boss-room shell, not scattered platform pieces.")
	_expect(bg_layer != null and bg_layer.get_used_cells().size() >= 300, failures, "Stage4 TileMap background should keep authored wall coverage behind the shader backdrop.")
	if terrain_tilemap != null and bg_layer != null:
		var terrain_bounds := _tilemap_world_bounds(terrain_tilemap)
		var bg_bounds := _tilemap_world_bounds(bg_layer)
		_expect(terrain_bounds.position.x <= 32.0 and terrain_bounds.end.x >= 1280.0, failures, "Stage4 terrain shell should span the full boss-room width.")
		_expect(terrain_bounds.position.y <= 32.0 and terrain_bounds.end.y >= 704.0, failures, "Stage4 terrain shell should include ceiling and floor bounds.")
		_expect(bg_bounds.position.y <= 96.0 and bg_bounds.end.y >= 608.0, failures, "Stage4 background should fill the boss-room wall height.")
	_expect(stage.get_node_or_null("Mechanism/FinalBossArena/TileMapLayer_Terrain") == null, failures, "FinalBossArena should no longer own terrain TileMaps.")
	_expect(stage.get_node_or_null("Mechanism/FinalBossArena/TileMapLayer_Background") == null, failures, "FinalBossArena should no longer own background TileMaps.")
	for removed_path in ["Mechanism/FinalBossArena/ArenaFloorVisual", "Mechanism/FinalBossArena/FrameGuideLeft", "Mechanism/FinalBossArena/FrameGuideRight", "Mechanism/FinalBossArena/PhaseGuideLabels"]:
		_expect(stage.get_node_or_null(removed_path) == null, failures, "Stage4 should remove greybox/debug boss arena node: %s" % removed_path)
	_expect(_find_visible_phase_label(stage) == null, failures, "Stage4 should not show permanent Phase1/Phase2/Phase3 debug labels at scene start.")

	var camera := stage.get_node_or_null("CameraZone/PhantomCamera2D") as Node2D
	var camera_shape := stage.get_node_or_null("CameraZone/Area2D/CollisionShape2D") as CollisionShape2D
	_expect(camera != null, failures, "Stage4 should author a CameraZone/PhantomCamera2D for the final room.")
	_expect(camera_shape != null and camera_shape.shape is RectangleShape2D, failures, "Stage4 camera zone should provide a rectangular limit area.")
	if camera != null:
		_expect(bool(camera.get("top_level")), failures, "Stage4 PhantomCamera should be top_level like the other stages.")
		_expect(int(camera.get("follow_mode")) == 2, failures, "Stage4 PhantomCamera should start in follow-target mode.")
		_expect(camera.get("limit_target") == NodePath("../Area2D/CollisionShape2D"), failures, "Stage4 PhantomCamera should limit against its authored CameraZone area.")
		_expect(camera.get("zoom") == Vector2(2, 2), failures, "Stage4 PhantomCamera should use the same authored zoom scale as the other route cameras.")
	if camera_shape != null and camera_shape.shape is RectangleShape2D:
		var camera_rect := _collision_shape_world_rect(camera_shape)
		for framed_path in [
			"Mechanism/ReturnDoor",
			"Mechanism/WindowExpandUnlockPickup",
			"Mechanism/FinalBossArena/FinalBoss",
			"Mechanism/FinalBossArena/SpawnPoints/SpawnPoint1",
			"Mechanism/FinalBossArena/SpawnPoints/SpawnPoint2",
			"Mechanism/FinalBossArena/SpawnPoints/SpawnPoint3",
			"Mechanism/FinalBossArena/SpawnPoints/SpawnPoint4",
			"Mechanism/FinalBossArena/VictoryDoor",
		]:
			var framed_node := stage.get_node_or_null(framed_path) as Node2D
			_expect(framed_node != null and camera_rect.has_point(framed_node.global_position), failures, "Stage4 camera limit should frame %s." % framed_path)

	var return_door := stage.get_node_or_null("Mechanism/ReturnDoor")
	_expect(return_door != null, failures, "Stage4 should keep a return door to Stage3.")
	if return_door != null:
		_expect(return_door.get("door_id") == &"stage4_enter", failures, "Stage4 return/entry door id should be stage4_enter.")
		_expect(int(return_door.get("target_stage_id")) == 3, failures, "Stage4 entry door should return to Stage3.")
		_expect(return_door.get("target_door_id") == &"stage3_end", failures, "Stage4 return door should target Stage3 end.")
		_expect(return_door.get("show_door_art") == false, failures, "Stage4 return/spawn anchor door should hide the large elevator art.")

	var final_boss := stage.get_node_or_null("Mechanism/FinalBossArena/FinalBoss") as Node2D
	_expect(final_boss != null, failures, "Stage4 should instance FinalBoss inside the arena.")
	if terrain_tilemap != null and bg_layer != null and final_boss != null:
		var boss_terrain_bounds := _tilemap_world_bounds(terrain_tilemap)
		var boss_bg_bounds := _tilemap_world_bounds(bg_layer)
		_expect(boss_terrain_bounds.end.x >= final_boss.global_position.x + 160.0, failures, "Stage4 terrain shell should extend past FinalBoss, not stop at a platform edge.")
		_expect(boss_bg_bounds.end.x >= final_boss.global_position.x + 96.0, failures, "Stage4 background wall should cover behind FinalBoss.")
	var spawn_points := stage.get_node_or_null("Mechanism/FinalBossArena/SpawnPoints")
	_expect(spawn_points != null, failures, "Stage4 should author FinalBossArena/SpawnPoints outside the moving boss.")
	if spawn_points != null:
		for index in range(1, 5):
			_expect(spawn_points.get_node_or_null("SpawnPoint%d" % index) is Marker2D, failures, "Stage4 should author SpawnPoint%d as Marker2D." % index)
	_expect(stage.get_node_or_null("Mechanism/FinalBossArena/BossStartTrigger") == null, failures, "Stage4 should not require a BossStartTrigger; pickup dialogue starts the encounter.")
	_expect(stage.get_node_or_null("Mechanism/WindowExpandUnlockPickup") is Area2D, failures, "Stage4 should place an authored window-expand pickup as the encounter activation point.")
	_expect(stage.get_node_or_null("Mechanism/WindowExpandBossCheckpoint") is Marker2D, failures, "Stage4 should author a post-unlock checkpoint marker for boss-fight retry and re-entry.")
	_expect(stage.get_node_or_null("Mechanism/FinalBossArena/Phase3HintLabel") is Label, failures, "Stage4 should have a hidden Phase 3 drag-window hint label.")
	_expect(stage.get_node_or_null("Mechanism/FinalBossArena/VictoryBeacon") != null, failures, "Stage4 should have a victory beacon revealed after boss defeat.")
	var victory_door := stage.get_node_or_null("Mechanism/FinalBossArena/VictoryDoor")
	_expect(victory_door != null, failures, "Stage4 should place a hidden VictoryDoor beside the victory beacon.")
	if victory_door != null:
		_expect(victory_door.get("door_id") == &"stage4_exit", failures, "Stage4 VictoryDoor id should be stage4_exit.")
		_expect(int(victory_door.get("target_stage_id")) == 5, failures, "Stage4 VictoryDoor should target Stage5.")
		_expect(victory_door.get("target_door_id") == &"stage5_enter", failures, "Stage4 VictoryDoor should target Stage5 entry door.")
		_expect(not bool(victory_door.get("visible")), failures, "Stage4 VictoryDoor should start hidden until FinalBoss is defeated.")
		_expect(not bool(victory_door.get("monitoring")), failures, "Stage4 VictoryDoor should start non-monitoring until FinalBoss is defeated.")
		_expect(victory_door.get("show_door_art") == true, failures, "Stage4 VictoryDoor should keep visible elevator art when revealed.")
	var boss_health_bar := stage.get_node_or_null("StageUI/BossHealthBar") as ProgressBar
	_expect(boss_health_bar != null, failures, "Stage4 should author a BossHealthBar HUD for the FinalBoss encounter.")
	if boss_health_bar != null:
		_expect(not boss_health_bar.visible, failures, "Stage4 BossHealthBar should start hidden before the encounter.")
		_expect(boss_health_bar.get_theme_stylebox("fill") != null and boss_health_bar.get_theme_stylebox("background") != null, failures, "Stage4 BossHealthBar should use authored non-default styleboxes.")
	_expect(stage.get_node_or_null("StageUI/BossHealthPhase70") is ColorRect and stage.get_node_or_null("StageUI/BossHealthPhase35") is ColorRect, failures, "Stage4 BossHealthBar should show 70% and 35% phase tick marks.")
	var break_window := stage.get_node_or_null("StageUI/BreakWindow") as ColorRect
	_expect(break_window != null, failures, "Stage4 should author a BreakWindow ColorRect overlay for the Phase3 black-window sequence.")
	if break_window != null:
		_expect(not break_window.visible, failures, "Stage4 BreakWindow should start hidden before Phase3.")
		var break_material := break_window.material as ShaderMaterial
		_expect(break_material != null, failures, "Stage4 BreakWindow should use the authored break_window ShaderMaterial.")
		if break_material != null:
			_expect(is_equal_approx(float(break_material.get_shader_parameter("break_progress")), 0.0), failures, "BreakWindow break_progress should start at 0.")
			_expect(is_equal_approx(float(break_material.get_shader_parameter("crack_width")), 0.0), failures, "BreakWindow crack_width should start at 0.")
			_expect(is_equal_approx(float(break_material.get_shader_parameter("transparency")), 0.0), failures, "BreakWindow transparency should start at 0.")
			_expect(is_equal_approx(float(break_material.get_shader_parameter("point_jitter")), 0.0), failures, "BreakWindow point_jitter should start at 0.")

	stage.free()


func _test_projectile_vfx_parent_contract(failures: Array[String]) -> void:
	var source := _read_text(POLYGON_PROJECTILE_SCRIPT)
	_expect(not source.contains("get_tree().current_scene") and not source.contains("reparent(get_tree().current_scene)"), failures, "Projectile pop particles should stay under the gameplay parent instead of reparenting into the root/current scene shell.")

	var packed := load(POLYGON_PROJECTILE_SCENE) as PackedScene
	_expect(packed != null, failures, "PolygonBoss projectile scene should load for VFX parent runtime.")
	if packed == null:
		return
	var shell := Node2D.new()
	shell.name = "RootShellForProjectileTest"
	root.add_child(shell)
	current_scene = shell
	var gameplay_parent := Node2D.new()
	gameplay_parent.name = "GameplayParentForProjectileTest"
	shell.add_child(gameplay_parent)
	var projectile := packed.instantiate()
	gameplay_parent.add_child(projectile)
	await process_frame
	var pop_particles := projectile.get_node_or_null("PopParticles")
	if projectile.has_method("_destroy"):
		projectile.call("_destroy", true)
	await process_frame
	_expect(pop_particles != null and pop_particles.get_parent() == gameplay_parent, failures, "Projectile PopParticles should remain under the same gameplay parent after destruction.")
	shell.queue_free()
	current_scene = null


func _test_stage3_to_stage4_route(failures: Array[String]) -> void:
	var packed := load(STAGE3_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage3 scene should still load.")
	if packed == null:
		return

	var stage := packed.instantiate()
	var end_door := stage.get_node_or_null("Mechanism/Stage4Door")
	_expect(end_door != null, failures, "Stage3 should expose a Stage4Door from the current end platform.")
	if end_door != null:
		_expect(end_door.get("door_id") == &"stage3_end", failures, "Stage3 final door id should be stage3_end.")
		_expect(int(end_door.get("target_stage_id")) == 4, failures, "Stage3 final door should target Stage4.")
		_expect(end_door.get("target_door_id") == &"stage4_enter", failures, "Stage3 final door should target Stage4 enter.")
	stage.free()


func _test_stage4_to_stage5_ending_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(STAGE5_SCRIPT), failures, "Stage5 C# script should exist for the minimal ending room.")
	_expect(ResourceLoader.exists(STAGE5_SCENE), failures, "stage5.tscn should exist for the Stage4 victory route.")
	_expect(ResourceLoader.exists(STAGE5_DIALOGUE), failures, "stage5.dialogue should exist in the DialogueManager dialogue_file folder.")
	_expect(ResourceLoader.exists(STAGE5_SCRIPT) and load(STAGE5_SCRIPT) != null, failures, "Stage5 script should load.")
	_expect(ResourceLoader.exists(STAGE5_SCENE) and load(STAGE5_SCENE) != null, failures, "Stage5 scene should load.")

	var stage5_source := _read_text(STAGE5_SCRIPT)
	_expect(stage5_source.contains("partial class Stage5"), failures, "Stage5 should be implemented in C#.")
	_expect(stage5_source.contains("StageLevelId = 5"), failures, "Stage5 should store its one-shot ending flag under LevelModule stage 5.")
	_expect(stage5_source.contains("stage5_t01_ending"), failures, "Stage5 should request the authored non-death ending dialogue.")
	_expect(stage5_source.contains("ChengxiRestPoint") and stage5_source.contains("MovePlayerToRestPointAsync"), failures, "Stage5 should settle the player at ChengxiRestPoint before showing the ending.")
	_expect(stage5_source.contains("SetPlayerControlEnabled"), failures, "Stage5 should briefly lock player control for the ending beat.")
	_expect(stage5_source.contains("complete_level") and stage5_source.contains("ending_completed"), failures, "Stage5 should mark the minimal ending complete through existing LevelModule state.")
	_expect(stage5_source.contains("return_to_main_menu_from_ending"), failures, "Stage5 return button should call Game's main-menu return hook.")
	_expect(not stage5_source.contains("death") and not stage5_source.contains("revive"), failures, "Stage5 should not add death encouragement or revive dialogue handling.")

	var game_source := _read_text(GAME_SOURCE)
	_expect(game_source.contains("return_to_main_menu_from_ending"), failures, "Game should expose a return-to-menu hook for the ending button.")
	_expect(game_source.contains("is_in_game_flag") and game_source.contains("BootStrapScenePath"), failures, "Game ending return should mark the session as menu-bound before reloading boot strap.")

	var dialogue := _read_text(STAGE5_DIALOGUE)
	_expect(dialogue.contains("~ stage5_t01_ending"), failures, "stage5.dialogue should expose the ending title.")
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
		_expect(dialogue.contains(line), failures, "Stage5 ending dialogue should keep the humanized Chengxi line: %s" % line)
	_expect(not dialogue.contains("death") and not dialogue.contains("revive") and not dialogue.contains("encourage"), failures, "stage5.dialogue should not add death encouragement titles.")

	var packed := load(STAGE5_SCENE) as PackedScene
	_expect(packed != null, failures, "stage5.tscn should load as a PackedScene.")
	if packed == null:
		return

	var stage := packed.instantiate()
	_expect(stage.get("dialogue_resource") != null, failures, "Stage5 root should assign stage5.dialogue as dialogue_resource.")
	_expect(stage.get_node_or_null("TileLayer") is Node2D, failures, "Stage5 should group authored terrain/background under TileLayer.")
	_expect(stage.get_node_or_null("Mechanism") is Node2D, failures, "Stage5 should keep doors/triggers under Mechanism.")
	var terrain_tilemap := stage.get_node_or_null("TileLayer/TileMapLayer") as TileMapLayer
	var bg_layer := stage.get_node_or_null("TileLayer/BgLayer") as TileMapLayer
	_expect(terrain_tilemap != null and terrain_tilemap.collision_enabled, failures, "Stage5 terrain should use TileLayer/TileMapLayer with collision enabled.")
	_expect(bg_layer != null and not bg_layer.collision_enabled, failures, "Stage5 background should use TileLayer/BgLayer without collision.")
	_expect(terrain_tilemap != null and terrain_tilemap.get_used_cells().size() >= 160, failures, "Stage5 terrain TileMap should form a complete authored ending-room shell.")
	_expect(bg_layer != null and bg_layer.get_used_cells().size() >= 300, failures, "Stage5 background TileMap should fill the ending-room laboratory wall.")
	for removed_path in ["TileLayer/RoomBackdrop", "TileLayer/Floor", "TileLayer/LeftWall", "TileLayer/RightWall", "TileLayer/Ceiling"]:
		_expect(stage.get_node_or_null(removed_path) == null, failures, "Stage5 should not use greybox terrain node: %s" % removed_path)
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
	var entry_door := stage.get_node_or_null("Mechanism/EntryDoor")
	_expect(entry_door != null, failures, "Stage5 should expose an entry door for Stage4 -> Stage5 spawning.")
	if entry_door != null:
		_expect(entry_door.get("door_id") == &"stage5_enter", failures, "Stage5 entry door id should be stage5_enter.")
		_expect(int(entry_door.get("target_stage_id")) == 4, failures, "Stage5 entry door should allow returning to Stage4 if interacted with.")
		_expect(entry_door.get("target_door_id") == &"stage4_exit", failures, "Stage5 entry door should target Stage4 victory exit when returning.")
		_expect(entry_door.get("show_door_art") == false, failures, "Stage5 entry/spawn anchor door should hide the large elevator art.")
	_expect(stage.get_node_or_null("Mechanism/ChengxiRestPoint") is Marker2D, failures, "Stage5 should include a Chengxi rest marker for the ending beat.")
	_expect(stage.get_node_or_null("Mechanism/EndingTrigger") is Area2D, failures, "Stage5 should include an authored ending trigger.")
	_expect(stage.get_node_or_null("EndingCanvas/Panel/Center/TheEndLabel") is Label, failures, "Stage5 should include a THE END label.")
	_expect(stage.get_node_or_null("EndingCanvas/Panel/Center/ReturnMenuButton") is Button, failures, "Stage5 should include a return-to-main-menu button.")
	var ending_canvas := stage.get_node_or_null("EndingCanvas")
	_expect(ending_canvas != null and not bool(ending_canvas.get("visible")), failures, "Stage5 THE END canvas should start hidden until the ending trigger fires.")
	stage.free()


func _test_stage5_runtime_ending_trigger(failures: Array[String]) -> void:
	var packed := load(STAGE5_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage5 scene should load for runtime ending trigger.")
	if packed == null:
		return

	var stage := packed.instantiate()
	root.add_child(stage)
	var player_body := CharacterBody2D.new()
	player_body.name = "PlayerComponent"
	player_body.add_to_group("player")
	root.add_child(player_body)
	await process_frame

	var trigger := stage.get_node_or_null("Mechanism/EndingTrigger")
	var ending_canvas := stage.get_node_or_null("EndingCanvas")
	_expect(trigger is Area2D, failures, "Stage5 runtime should expose EndingTrigger as an Area2D.")
	_expect(ending_canvas != null and not bool(ending_canvas.get("visible")), failures, "Stage5 runtime ending canvas should start hidden.")
	if trigger is Area2D and ending_canvas != null:
		trigger.emit_signal("body_entered", player_body)
		await process_frame
		stage.emit_signal("dialogue_finished", "stage5_t01_ending")
		await process_frame
		_expect(bool(ending_canvas.get("visible")), failures, "Stage5 should show THE END after its ending dialogue completes.")

	stage.queue_free()
	player_body.queue_free()
	await process_frame


func _test_final_boss_runtime_phase_flow(failures: Array[String]) -> void:
	var packed := load(FINAL_BOSS_SCENE) as PackedScene
	_expect(packed != null, failures, "FinalBoss scene should load for runtime phase flow.")
	if packed == null:
		return

	var arena := Node2D.new()
	var spawn_points := Node2D.new()
	spawn_points.name = "SpawnPoints"
	arena.add_child(spawn_points)
	var authored_positions := [
		Vector2(0, 0),
		Vector2(240, 0),
		Vector2(0, 180),
		Vector2(240, 180),
	]
	for index in range(authored_positions.size()):
		var marker := Marker2D.new()
		marker.name = "SpawnPoint%d" % (index + 1)
		marker.position = authored_positions[index]
		spawn_points.add_child(marker)
	var boss := packed.instantiate()
	arena.add_child(boss)
	root.add_child(arena)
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

	_expect(boss.has_method("force_visibility_state_for_test"), failures, "FinalBoss should expose a visibility override for deterministic runtime tests.")
	_expect(boss.has_method("debug_physics_tick"), failures, "FinalBoss should expose debug_physics_tick for deterministic runtime tests.")
	_expect(boss.call("get_current_phase") == "phase1_tracking", failures, "FinalBoss should start in phase1_tracking.")
	if boss.has_method("force_visibility_state_for_test") and boss.has_method("debug_physics_tick"):
		var first_position := (boss as Node2D).global_position
		boss.call("force_visibility_state_for_test", 1)
		boss.call("debug_physics_tick", 0.6)
		_expect((boss as Node2D).global_position != first_position, failures, "Phase 1 should teleport to a different authored SpawnPoint after 0.5s of observed damage.")
	var max_health := int(boss.get("max_health"))
	boss.call("take_damage", int(ceil(max_health * 0.31)))
	await process_frame
	_expect(boss.call("get_current_phase") == "phase2_window_tug", failures, "FinalBoss should enter phase2_window_tug after crossing 70% health.")
	boss.call("take_damage", int(ceil(max_health * 0.36)))
	await process_frame
	_expect(boss.call("get_current_phase") == "phase3_camera_detach", failures, "FinalBoss should enter phase3_camera_detach after crossing 35% health.")
	if boss.has_method("force_visibility_state_for_test") and boss.has_method("debug_physics_tick"):
		boss.call("force_visibility_state_for_test", 0)
		boss.set("current_health", int(max_health * 0.2))
		boss.call("debug_physics_tick", 3.0)
		_expect(int(boss.get("current_health")) <= int(ceil(max_health * 0.35)), failures, "Phase 3 offscreen regen should not exceed the 35% phase cap.")
	boss.call("take_damage", max_health)
	await process_frame
	_expect(bool(boss.call("is_defeated")), failures, "FinalBoss should report defeated after health reaches zero.")
	_expect(defeated_seen[0], failures, "FinalBoss should emit defeated on zero health.")
	_expect(phases.has("phase2_window_tug") and phases.has("phase3_camera_detach"), failures, "FinalBoss should emit phase_changed for the later phases.")
	arena.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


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


func _find_visible_phase_label(root_node: Node) -> Label:
	if root_node is Label:
		var label := root_node as Label
		if label.visible and (label.text.contains("Phase1") or label.text.contains("Phase2") or label.text.contains("Phase3")):
			return label
	for child in root_node.get_children():
		var found := _find_visible_phase_label(child)
		if found != null:
			return found
	return null


func _collision_shape_world_rect(shape: CollisionShape2D) -> Rect2:
	if shape == null or not (shape.shape is RectangleShape2D):
		return Rect2()
	var rectangle := shape.shape as RectangleShape2D
	var half_size := rectangle.size * 0.5
	return Rect2(shape.global_position - half_size, rectangle.size)


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
