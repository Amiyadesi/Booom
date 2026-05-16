extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const ARENA_SCENE := "res://scenes/Game/Stage/Stage2BossArena.tscn"
const ARENA_SCRIPT := "res://scenes/Game/Stage/stage2_boss_arena.gd"
const PHASE3_COORDINATOR_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2Phase3ChaseCoordinator.cs"
const PORTAL_SCENE := "res://scenes/StageOrgan/Interactables/portal_node.tscn"
const STAGE2_RETURN_PORTAL_SCENE := "res://scenes/StageOrgan/Interactables/stage2_return_portal.tscn"
const PORTAL_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/PortalNode.cs"
const EYE_PLATFORM_SCENE := "res://scenes/StageOrgan/Interactables/eye_teleport_platform.tscn"
const EYE_STATE_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/EyeObservedState.cs"
const LASER_SCENE := "uid://dogsc4rbmfvjk"
const LASER_SCRIPT := "res://scripts/csharp/ComponentOrgan/Combat/LaserBeam2D.cs"
const PLAYER_LASER_MATERIAL := "res://scenes/EntityOrgan/Player/player_laser_shader.tres"
const BOSS_LASER_MATERIAL := "res://scenes/EntityOrgan/Boss/boss_laser_shader.tres"
const BOSS_SCENE := "uid://p3lemvo4fdsy"
const BOSS_SCRIPT := "uid://ba41i704rcudw"
const BOSS_SCRIPT_PATH := "res://scenes/EntityOrgan/Boss/polygon_boss.gd"
const BOSS_PHASE3_STATE_PATH := "res://scenes/EntityOrgan/Boss/States/phase3_state.gd"
const BOSS_MINION_SCRIPT_PATH := "res://scenes/EntityOrgan/Boss/boss_minion.gd"
const BOSS_MINION_SCENE_PATH := "res://scenes/EntityOrgan/Boss/boss_minion.tscn"
const BOSS_SCENE_PATH := "res://scenes/EntityOrgan/Boss/polygon_boss.tscn"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const PLAYER_SCRIPT := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var failures: Array[String] = []
	_test_static_contract(failures)
	_test_laser_tool_preview_contract(failures)
	await _test_arena_scene_contract(failures)
	await _test_eye_platform_runtime(failures)
	await _test_laser_stalemate_runtime(failures)
	await _test_boss_damage_visibility_runtime(failures)
	await _test_boss_phase1_laser_runtime(failures)
	await _test_boss_dash_contact_damage_runtime(failures)
	await _test_phase3_camera_pause_stuck_runtime(failures)
	await _test_boss_minion_laser_follows_minion_runtime(failures)
	await _test_phase3_external_route_runtime(failures)

	if failures.is_empty():
		print("STAGE2_BOSS_ARENA_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(ARENA_SCENE), failures, "Stage2BossArena scene should exist.")
	_expect(ResourceLoader.exists(ARENA_SCRIPT), failures, "Stage2BossArena script should exist.")
	_expect(ResourceLoader.exists(PHASE3_COORDINATOR_SCRIPT), failures, "Stage2 Phase3 chase coordinator should exist.")
	_expect(ResourceLoader.exists(PORTAL_SCENE), failures, "PortalNode scene should exist.")
	_expect(ResourceLoader.exists(STAGE2_RETURN_PORTAL_SCENE), failures, "Stage2 animated return portal scene should exist.")
	_expect(ResourceLoader.exists(PORTAL_SCRIPT), failures, "PortalNode script should exist.")
	_expect(load(STAGE2_SCRIPT) != null, failures, "Stage2 script should load while extending the C# BaseStage.")
	_expect(ResourceLoader.exists(EYE_PLATFORM_SCENE), failures, "EyeTeleportPlatform scene should exist.")
	_expect(ResourceLoader.exists(LASER_SCENE), failures, "LaserBeam2D scene should exist.")
	_expect(ResourceLoader.exists(BOSS_SCENE), failures, "PolygonBoss scene should exist.")
	_expect(load(LASER_SCRIPT) != null, failures, "LaserBeam2D script should load.")
	_expect(load(BOSS_SCRIPT) != null, failures, "PolygonBoss script should load.")

	var stage2_source := _read_text(STAGE2_SCENE)
	var stage2_script := _read_text(STAGE2_SCRIPT)
	var arena_source := _read_text(ARENA_SCENE)
	var arena_script := _read_text(ARENA_SCRIPT)
	var eye_source := _read_text(EYE_STATE_SCRIPT)
	var eye_platform_source := _read_text(EYE_PLATFORM_SCENE)
	var coordinator_source := _read_text(PHASE3_COORDINATOR_SCRIPT)
	var portal_source := _read_text(PORTAL_SCRIPT)
	var game_source := _read_text("res://scripts/csharp/Game/Game.cs")
	var boss_source := _read_text(BOSS_SCRIPT_PATH)
	var boss_scene := _read_text(BOSS_SCENE_PATH)
	var phase3_state_source := _read_text(BOSS_PHASE3_STATE_PATH)
	var minion_source := _read_text(BOSS_MINION_SCRIPT_PATH)
	var laser_source := _read_text(LASER_SCRIPT)
	var player_scene := _read_text(PLAYER_SCENE)
	var player_source := _read_text(PLAYER_SCRIPT)

	_expect(stage2_source.contains("Stage2BossArena.tscn"), failures, "Stage2 should instance the authored boss arena.")
	_expect(stage2_script.contains("Call(\"setup\", player, _phantomCamera2D)"), failures, "Stage2 should pass player and camera to the boss arena.")
	_expect(stage2_source.contains("Phase3HorizontalChaseRoute") and stage2_source.contains("PlayerChaseStart") and stage2_source.contains("BossChaseStart"), failures, "Stage2 should own the external Phase3 horizontal chase route and player/boss markers.")
	_expect(stage2_source.contains("BossFightArea2D") and stage2_source.contains("limit_target = NodePath(\"../Area2D/CollisionShape2D\")"), failures, "Stage2 should author separate normal and Boss Phase3 camera limit areas.")
	_expect(stage2_source.contains("[node name=\"EndArea\" type=\"Area2D\" parent=\"Phase3HorizontalChaseRoute\""), failures, "Stage2 should own the authored Phase3 EndArea loop trigger.")
	_expect(not stage2_source.contains("groups=[\"phase3_"), failures, "Stage2 Phase3 route should use explicit authored NodePaths, not extra phase3_* group markers.")
	_expect(stage2_script.contains("ConnectPhase3DeathZone") and stage2_script.contains("spend_observation"), failures, "Stage2 should route Phase3 fall/death-zone hits through the observation death and respawn flow.")
	_expect(stage2_script.contains("ConnectPhase3EndArea") and stage2_script.contains("loop_chase_back_to_start"), failures, "Stage2 should trigger Phase3 chase loops only through the authored EndArea.")
	_expect(stage2_script.contains("ConfigurePhase3ChaseRoute") and stage2_script.contains("GetPathTo(playerStart)") and stage2_script.contains("GetPathTo(bossStart)"), failures, "Stage2 should wire its external Phase3 route markers into the arena coordinator by explicit NodePath.")
	_expect(stage2_script.contains("set_phase3_external_return_point") and stage2_script.contains("returnPoint"), failures, "Stage2 should pass the external Phase3 return platform to the arena as the portal destination.")
	_expect(stage2_script.contains("LaserUnlockHintSeconds = 3.0f"), failures, "Stage2 laser unlock HUD should stay brief; authored demo/dialogue should carry the mechanic teaching.")
	_expect(arena_source.contains("BgLayer") and arena_source.contains("BgRect"), failures, "Boss arena should keep the authored battle background layer.")
	_expect(arena_source.contains("Color(0.95, 0.05, 0.12, 1)") and arena_source.contains("Color(0.45, 0.08, 0.9, 1)"), failures, "Boss arena background shader should use boss red and purple colors.")
	_expect(arena_source.contains("StyleBoxFlat_health_bg") and arena_source.contains("StyleBoxFlat_health_fill") and arena_source.contains("BossHealthPhase75") and arena_source.contains("BossHealthPhase40"), failures, "Polygon Boss health HUD should use authored dark/red-orange styling with phase tick marks.")
	_expect(arena_source.contains("Color(0.1, 0.95, 1") and arena_source.contains("Color(1, 0.62, 0.08"), failures, "Polygon Boss health tick marks should use cyan/amber monitor accents instead of the default white bar.")
	_expect(arena_source.contains("HorizontalChaseStart") and arena_source.contains("PlayerChaseStart") and arena_source.contains("BossChaseStart"), failures, "Boss arena should author explicit Phase3 horizontal chase start markers.")
	_expect(arena_source.contains("Phase3ChaseCoordinator") and arena_source.contains("Stage2Phase3ChaseCoordinator.cs"), failures, "Boss arena should include the C# Phase3 chase coordinator.")
	_expect(arena_source.contains("motion_mode = 1") and arena_source.contains("horizontal_platform_speed"), failures, "Boss arena Phase3 spawner should be configured for horizontal chase motion.")
	_expect(arena_source.contains("Phase3ReturnPortal") and arena_source.contains("stage2_return_portal.tscn") and arena_source.contains("target_stage_id = 2") and arena_source.contains("target_door_id = &\"stage2_boss_room_return\"") and arena_source.contains("emit_door_travel = false"), failures, "Boss arena should reveal an animated local post-defeat portal back to the Stage2 boss-room return point.")
	_expect(arena_source.contains("BossRoomReturnPoint") and arena_source.contains("BossDefeatLandingMarker") and arena_source.contains("Phase3DefeatLandingPlatform"), failures, "Boss arena should author a center-room return point and a landing platform/marker for the post-defeat portal.")
	_expect(not arena_source.contains("[node name=\"ExitDoor\""), failures, "Stage2BossArena should not contain its own stage2_end ExitDoor; the authored Stage2 root Door2 is the only forward door.")
	_expect(stage2_source.contains("[node name=\"Door2\"") and stage2_source.contains("door_id = &\"stage2_end\""), failures, "Stage2 root scene should keep the authored stage2_end forward door.")
	_expect(not arena_source.contains("BossFallTrail"), failures, "Boss arena scene should remove the old BossFallTrail fall sequence node.")
	_expect(arena_source.contains("FlashLayer") and arena_source.contains("FlashRect"), failures, "Boss arena should have an authored flash layer for the Phase3 teleport beat.")
	_expect(arena_script.contains("_set_boss_bg_visible(false, true)") and arena_script.contains("_set_boss_bg_visible(true)") and arena_script.contains("_set_boss_bg_visible(false)"), failures, "Boss arena script should hide BgLayer before/after battle and show it during battle.")
	_expect(arena_script.contains("phase3_chase_coordinator") and arena_script.contains("begin_chase") and arena_script.contains("finish_chase"), failures, "Boss arena script should delegate Phase3 teleport/camera/portal orchestration to the coordinator.")
	_expect(arena_script.contains("Bounds/Ceiling") and arena_script.contains("Bounds/LeftWall") and arena_script.contains("Bounds/RightWall"), failures, "Boss arena Phase3 opening should move all authored top/side walls, not only the ceiling.")
	_expect(arena_script.contains("_play_boss_defeat_sequence") and arena_script.contains("_resolve_boss_death_portal_position") and arena_script.contains("Vector2(defeat_position.x, _player.global_position.y)") and arena_script.contains("_place_return_portal(defeat_portal_position)"), failures, "Boss arena defeat should place the first portal at Boss X / player Y, not at the external ReturnPoint.")
	_expect(not arena_script.contains("boss_health_bar.modulate = Color"), failures, "Boss arena script should not recolor the authored health HUD back to default white/yellow/purple at runtime.")
	_expect(arena_script.contains("_play_boss_collapse_twitch") and arena_script.contains("tween_property(boss, \"scale\"") and arena_script.contains("base_scale * Vector2("), failures, "Boss arena defeat should twitch/stretch before the final collapse.")
	_expect(arena_script.contains("func set_phase3_external_return_point") and arena_script.contains("_get_phase3_return_point_position") and arena_script.contains("phase3_external_return_point.global_position"), failures, "Boss arena should keep the external Phase3 ReturnPoint only as the portal destination.")
	_expect(arena_script.contains("_teleport_player_to_return_point") and arena_script.contains("_play_arrival_portal_collapse(return_position)"), failures, "Boss arena return portal should send Chengxi to the external ReturnPoint and collapse the arrival portal there.")
	_expect(arena_script.contains("PHASE3_CAMERA_LIMIT_AREA") and arena_script.contains("NORMAL_CAMERA_LIMIT_AREA") and arena_script.contains("_set_stage2_camera_limit_area(PHASE3_CAMERA_LIMIT_AREA)") and arena_script.contains("_set_stage2_camera_limit_area(NORMAL_CAMERA_LIMIT_AREA)"), failures, "Boss arena should switch to the Boss Phase3 camera area during chase and restore the normal Stage2 area after return.")
	_expect(not arena_script.contains("_play_boss_fall_sequence") and not arena_script.contains("finish_fall_cleanup") and not arena_script.contains("fall_end"), failures, "Boss arena should not keep the old falling Boss cleanup path.")
	_expect(arena_script.contains("force_camera_pause") and arena_script.find("force_camera_pause") < arena_script.find("_play_boss_explosion"), failures, "Boss arena defeat should force any active camera pause off before the explosion/portal ending beat.")
	_expect(not arena_script.contains("_set_exit_door_enabled") and not arena_script.contains("exit_door"), failures, "Boss arena script should not enable an internal ExitDoor after defeat or portal return.")
	_expect(arena_script.contains("set_deferred(\"monitoring\"") and arena_script.contains("set_deferred(\"monitorable\""), failures, "Boss arena exit door and return portal should defer Area2D monitoring changes from portal/body signals.")
	_expect(coordinator_source.contains("begin_chase") and coordinator_source.contains("finish_chase"), failures, "Stage2Phase3ChaseCoordinator should expose begin/finish methods for the GDScript arena owner.")
	_expect(coordinator_source.contains("PlayFlash()") and coordinator_source.find("PlayFlash()") < coordinator_source.find("TeleportToMarker(player"), failures, "Phase3 coordinator should play the flash before teleporting the player and boss into the horizontal route.")
	_expect(coordinator_source.contains("PlayFlash()") and coordinator_source.contains("TweenProperty(flash, \"color\""), failures, "Phase3 coordinator should play a colorful fullscreen flash before the chase teleport.")
	_expect(not coordinator_source.contains("GetNodesInGroup") and not coordinator_source.contains("phase3_player_chase_start_group") and not coordinator_source.contains("phase3_return_point_group"), failures, "Phase3 coordinator should resolve authored route markers by NodePath instead of phase3_* groups.")
	_expect(coordinator_source.contains("get_phase3_respawn_position") and coordinator_source.contains("phase3_respawn_offset_from_boss"), failures, "Phase3 coordinator should respawn the player near the active boss during the chase.")
	_expect(coordinator_source.contains("set_camera_pause_cooldown_seconds") and coordinator_source.contains("camera_pause_cooldown_seconds = 3.0f"), failures, "Phase3 coordinator should force Q cooldown to 3 seconds during chase.")
	_expect((coordinator_source.contains("AudioCue.EyePlatformTeleport") or coordinator_source.contains("PlayEyePlatformTeleport")) and coordinator_source.contains("AudioCue.Checkpoint"), failures, "Phase3 chase loops and post-defeat return portal should have short audio feedback.")
	_expect(portal_source.contains("door_travel_requested") and portal_source.contains("emit_door_travel") and portal_source.contains("portal_activated"), failures, "PortalNode should support both normal door-signal travel and local Phase3 return handling.")
	_expect(portal_source.contains("SetDeferred(Area2D.PropertyName.Monitoring") and portal_source.contains("SetDeferred(Area2D.PropertyName.Monitorable") and portal_source.contains("SetDeferred(CollisionShape2D.PropertyName.Disabled"), failures, "PortalNode.set_enabled should defer physics state changes when called from body/portal signals.")
	_expect(portal_source.contains("play_spawn_feedback") and portal_source.contains("play_collapse_feedback"), failures, "PortalNode should expose reusable spawn/collapse feedback for the Stage2 return portal.")
	_expect(eye_source.contains("_pointPool"), failures, "EyeObservedState should keep a shuffled point pool for non-repeating preset teleports.")
	_expect(not eye_source.contains("laser_teleport_enabled") and eye_source.contains("FindNextLaserTeleportPoint"), failures, "EyeObservedState should treat every accepted laser hit as a sequential teleport request, without legacy stasis opt-out.")
	_expect(not eye_platform_source.contains("laser_teleport_enabled = false"), failures, "EyeTeleportPlatform prefab should not preserve the old laser stasis opt-out.")
	_expect(eye_source.contains("_find_teleport_point_from_pool"), failures, "EyeObservedState should choose preset teleport candidates from the shuffled pool.")
	_expect(eye_source.contains("ResolveNodePath") and eye_source.contains("StartsWith(\"/\")") and eye_source.contains("!IsInsideTree()"), failures, "EyeObservedState should not resolve absolute NodePaths while outside the active scene tree.")
	_expect(laser_source.contains("_clip_ray_to_viewport"), failures, "LaserBeam2D should clip beams to the main viewport.")
	_expect(laser_source.contains("_segment_intersection"), failures, "LaserBeam2D should stop opposing beams at an intersection.")
	_expect(laser_source.contains("SetPhysicsActiveDeferred") and laser_source.contains("SetCollisionShapeDisabledDeferred"), failures, "LaserBeam2D should defer Area2D/CollisionShape2D physics toggles so dialogue locks can stop lasers inside body-entered signals.")
	_expect(player_scene.contains("PlayerLaserBeam"), failures, "Player scene should contain an authored PlayerLaserBeam node.")
	_expect(player_source.contains("laser_observation_cost_per_second"), failures, "Player laser should consume observation value while firing.")
	_expect(boss_source.contains("set_phase3_horizontal_chase_enabled") and boss_source.contains("_phase3_horizontal_chase_enabled"), failures, "PolygonBoss Phase3 should support the horizontal chase movement mode without rewriting the whole boss.")
	_expect(boss_source.contains("phase3_boss_stuck_at_camera_border.emit") and boss_source.contains("_phase3_stuck = true") and boss_source.contains("_break_camera_pause_lock_with_shockwave"), failures, "PolygonBoss Phase3 should visibly enter stuck state before breaking camera pause with shockwave.")
	_expect(game_source.contains("is_camera_pause_active") and game_source.contains("is_camera_pause_flag = paused"), failures, "Game should expose and maintain an explicit camera pause flag for Phase3 Boss stuck detection.")
	_expect(boss_source.contains("is_camera_pause_active") and boss_source.contains("game.call(\"is_camera_pause_active\")"), failures, "PolygonBoss should detect the real Game camera pause flag, not only the PhantomCamera process mode.")
	_expect(boss_source.contains("clear_phase3_chase_minions"), failures, "PolygonBoss defeat should clear Phase3 minions.")
	_expect(boss_source.contains("_apply_contact_sweep_damage"), failures, "PolygonBoss dash/contact damage should include a swept fallback for fast movement.")
	_expect(boss_scene.contains("phase3_camera_anchor_offset = Vector2(-"), failures, "PolygonBoss Phase3 camera anchor should sit to the boss's left side.")
	_expect(minion_source.contains("LEFT_OF_BOSS") and minion_source.contains("set_guard_layout_left_of_boss"), failures, "BossMinion should support an explicit left-of-boss guard layout.")
	_expect(phase3_state_source.contains("set_guard_layout_left_of_boss") and phase3_state_source.contains("Vector2(-"), failures, "PolygonBoss Phase3 should spawn minions to the boss's left side.")
	_expect(phase3_state_source.contains("clear_minions_for_boss_death") and minion_source.contains("destroy_from_boss_death"), failures, "PolygonBoss Phase3 minions should be destroyed with the boss.")
	_expect(boss_source.contains("if phase == 1:") and boss_source.contains("_begin_laser_attack()"), failures, "PolygonBoss Phase1 attack sequence should still be able to enter the boss laser attack.")


func _test_laser_tool_preview_contract(failures: Array[String]) -> void:
	var laser_source := _read_text(LASER_SCRIPT)
	var laser_scene := _read_text("res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn")
	_expect(laser_source.contains("[Tool]"), failures, "LaserBeam2D should run as a narrow C# Tool script for editor preview.")
	_expect(laser_source.contains("ISerializationListener"), failures, "LaserBeam2D tool preview should implement ISerializationListener for assembly reload recovery.")
	_expect(laser_source.contains("Engine.IsEditorHint()"), failures, "LaserBeam2D should separate editor preview from gameplay with Engine.IsEditorHint().")
	_expect(laser_source.contains("OnBeforeSerialize") and laser_source.contains("OnAfterDeserialize"), failures, "LaserBeam2D should clean/rebuild editor preview state across C# assembly reload.")
	_expect(laser_source.contains("RefreshEditorPreview"), failures, "LaserBeam2D should expose a focused editor preview refresh path.")
	var player_laser_material := _read_text(PLAYER_LASER_MATERIAL)
	var boss_laser_material := _read_text(BOSS_LASER_MATERIAL)
	var boss_source := _read_text(BOSS_SCRIPT_PATH)
	_expect(laser_source.contains("ApplyEditorPreviewShaderParameters"), failures, "LaserBeam2D should keep a focused editor shader preview path.")
	_expect(not laser_source.contains("SetShaderParameter(\"thickness\""), failures, "LaserBeam2D must not overwrite the laser shader's authored core thickness.")
	_expect(player_laser_material.contains("shader_parameter/thickness = 0.031"), failures, "Player laser material should preserve the hand-tuned thin core thickness.")
	_expect(player_laser_material.contains("shader_parameter/fixed_edge_size = 0.127"), failures, "Player laser material should preserve the hand-tuned stable edge size.")
	_expect(boss_laser_material.contains("shader_parameter/thickness = 0.032"), failures, "Boss laser material should preserve its own hand-tuned core thickness.")
	_expect(boss_source.contains("boss_laser_shader.tres") and boss_source.contains("duplicate("), failures, "PolygonBoss should assign a duplicated boss laser material instead of mutating the shared .tres.")
	_expect(not laser_source.contains("AddChild("), failures, "LaserBeam2D editor preview must not generate nodes.")
	_expect(laser_scene.contains("width = 8.0") or laser_scene.contains("width = 12.0"), failures, "LaserBeam2D scene should preview a thin beam, not the old 200px editor-only beam.")


func _test_arena_scene_contract(failures: Array[String]) -> void:
	var packed := load(ARENA_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2BossArena scene should load.")
	if packed == null:
		return
	var arena := packed.instantiate()
	root.add_child(arena)
	await process_frame

	_expect(arena.get_node("FixedPlatforms").get_child_count() == 7, failures, "Boss arena should contain 7 authored fixed platforms.")
	_expect(arena.get_node("EyePlatforms").get_child_count() == 4, failures, "Boss arena should contain 4 authored eye platforms.")
	_expect(arena.get_node_or_null("%PolygonBoss") != null, failures, "Boss arena should contain the polygon boss.")
	_expect(arena.get_node_or_null("%BossHealthBar") != null, failures, "Boss arena should contain the boss health bar.")
	var boss_health_bar := arena.get_node_or_null("%BossHealthBar") as ProgressBar
	_expect(boss_health_bar != null and boss_health_bar.get_theme_stylebox("fill") != null and boss_health_bar.get_theme_stylebox("background") != null, failures, "Polygon Boss health bar should use custom styleboxes, not the default white ProgressBar.")
	_expect(arena.get_node_or_null("BossHud/BossHealthPhase75") is ColorRect and arena.get_node_or_null("BossHud/BossHealthPhase40") is ColorRect, failures, "Polygon Boss health bar should author phase tick marks for 75% and 40%.")
	_expect(arena.get_node_or_null("HorizontalChaseStart") is Marker2D, failures, "Boss arena should expose a horizontal chase start marker.")
	_expect(arena.get_node_or_null("PlayerChaseStart") is Marker2D, failures, "Boss arena should expose an authored player chase start marker.")
	_expect(arena.get_node_or_null("BossChaseStart") is Marker2D, failures, "Boss arena should expose an authored boss chase start marker.")
	_expect(arena.get_node_or_null("Phase3ChaseCoordinator") != null, failures, "Boss arena should contain a Phase3ChaseCoordinator node.")
	var spawner := arena.get_node_or_null("Phase3ChasePlatformSpawner")
	_expect(spawner != null and int(spawner.get("motion_mode")) == 1, failures, "Boss arena spawner should run in HORIZONTAL_CHASE mode.")
	var portal := arena.get_node_or_null("Phase3ReturnPortal") as Area2D
	_expect(portal != null, failures, "Boss arena should contain a Phase3ReturnPortal.")
	if portal != null:
		_expect(int(portal.get("target_stage_id")) == 2, failures, "Phase3ReturnPortal should route back into Stage2.")
		_expect(portal.get("target_door_id") == &"stage2_boss_room_return", failures, "Phase3ReturnPortal should describe the local boss-room return target.")
		_expect(not bool(portal.get("emit_door_travel")), failures, "Phase3ReturnPortal should use local return handling instead of direct door travel.")
		_expect(not portal.visible and not portal.monitoring, failures, "Phase3ReturnPortal should stay hidden until boss defeat.")
	_expect(arena.get_node_or_null("BossRoomReturnPoint") is Marker2D, failures, "Boss arena should expose a BossRoomReturnPoint marker for post-portal arrival.")
	_expect(arena.get_node_or_null("BossDefeatLandingMarker") is Marker2D, failures, "Boss arena should expose a BossDefeatLandingMarker for the defeat landing.")
	_expect(arena.get_node_or_null("Phase3DefeatLandingPlatform") is StaticBody2D, failures, "Boss arena should expose a real landing platform for the Boss and return portal.")
	_expect(arena.get_node_or_null("ExitDoor") == null, failures, "Boss arena should not spawn a fake middle ExitDoor after the boss dies.")
	var bg_layer := arena.get_node_or_null("BgLayer") as CanvasLayer
	var bg_rect := arena.get_node_or_null("BgLayer/BgRect") as ColorRect
	_expect(bg_layer != null, failures, "Boss arena should contain a battle BgLayer.")
	_expect(bg_layer != null and not bg_layer.visible, failures, "Boss arena BgLayer should be hidden before battle.")
	_expect(bg_rect != null and bg_rect.material != null, failures, "Boss arena BgRect should keep its shader material.")
	var boss := arena.get_node_or_null("%PolygonBoss")
	_expect(boss != null and boss.get_node_or_null("%BossLaserBeam") != null, failures, "PolygonBoss should contain an authored boss laser.")

	arena.queue_free()
	await process_frame

	var stage2_packed := load(STAGE2_SCENE) as PackedScene
	_expect(stage2_packed != null, failures, "Stage2 scene should load for external Phase3 route contract.")
	if stage2_packed != null:
		var stage2 := stage2_packed.instantiate()
		root.add_child(stage2)
		await process_frame
		var route := stage2.get_node_or_null("Phase3HorizontalChaseRoute")
		_expect(route != null, failures, "Stage2 should contain Phase3HorizontalChaseRoute.")
		if route != null:
			_expect(route.get_node_or_null("PlayerChaseStart") is Marker2D, failures, "External Phase3 route should have a player start marker.")
			_expect(route.get_node_or_null("BossChaseStart") is Marker2D, failures, "External Phase3 route should have a boss start marker.")
			_expect(route.get_node_or_null("ReturnPoint") is Marker2D, failures, "External Phase3 route should have a return marker.")
			var player_marker := route.get_node_or_null("PlayerChaseStart") as Marker2D
			var boss_marker := route.get_node_or_null("BossChaseStart") as Marker2D
			if player_marker != null and boss_marker != null:
				_expect(boss_marker.global_position.x - player_marker.global_position.x >= 220.0, failures, "External Phase3 route should place the boss to the player's right by a readable chase distance.")
				_expect(absf(boss_marker.global_position.y - player_marker.global_position.y) <= 120.0, failures, "External Phase3 route should keep player and boss in the same upper chase band.")
			var end_area := route.get_node_or_null("EndArea") as Area2D
			_expect(end_area != null, failures, "External Phase3 route should have an authored EndArea trigger.")
			if end_area != null:
				_expect(end_area.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "External Phase3 EndArea should keep an authored collision shape.")
			var death_zone := route.get_node_or_null("DeathZone") as Area2D
			if death_zone != null:
				_expect(death_zone.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "External Phase3 route death zone should keep an authored collision when present.")
			var coordinator := stage2.get_node_or_null("Stage2BossArena/Phase3ChaseCoordinator")
			if coordinator != null:
				_expect(coordinator.get("player_chase_start_path") == coordinator.get_path_to(route.get_node("PlayerChaseStart")), failures, "Stage2 should wire the coordinator player start to the external route marker.")
				_expect(coordinator.get("boss_chase_start_path") == coordinator.get_path_to(route.get_node("BossChaseStart")), failures, "Stage2 should wire the coordinator boss start to the external route marker.")
				_expect(coordinator.get("horizontal_chase_start_path") == coordinator.get_path_to(route.get_node("HorizontalChaseStart")), failures, "Stage2 should wire the coordinator chase start to the external route marker.")
		stage2.queue_free()
		await process_frame


func _test_eye_platform_runtime(failures: Array[String]) -> void:
	var target := StaticBody2D.new()
	var state := EyeObservedState.new()
	var visibility := MainViewportVisibility2D.new()
	var points_root := Node2D.new()
	var visible_point := EyeTeleportPoint.new()
	var hidden_point := EyeTeleportPoint.new()

	target.name = "EyeTargetForTest"
	state.name = "EyeObservedState"
	visibility.name = "MainViewportVisibility2D"
	state.teleport_point_id = &"eye_test"
	state.random_seed = 7
	visible_point.point_id = &"eye_test"
	hidden_point.point_id = &"eye_test"
	visible_point.global_position = Vector2(120, 120)
	hidden_point.global_position = Vector2(3000, 3000)

	root.add_child(target)
	target.add_child(state)
	state.add_child(visibility)
	root.add_child(points_root)
	points_root.add_child(visible_point)
	points_root.add_child(hidden_point)
	state.teleport_points_root_path = state.get_path_to(points_root)
	await process_frame

	state.call("_on_visibility_state_changed", MainViewportVisibility2D.VisibilityState.FULL, MainViewportVisibility2D.VisibilityState.NONE)
	state.call("_on_visibility_state_changed", MainViewportVisibility2D.VisibilityState.NONE, MainViewportVisibility2D.VisibilityState.FULL)
	_expect([visible_point.global_position, hidden_point.global_position].has(target.global_position), failures, "EyeObservedState should teleport to a shuffled authored preset point even when it is visible.")

	target.queue_free()
	points_root.queue_free()
	await process_frame

	var pending_target := StaticBody2D.new()
	var pending_state := EyeObservedState.new()
	var pending_visibility := MainViewportVisibility2D.new()
	var pending_points_root := Node2D.new()
	var pending_point := EyeTeleportPoint.new()

	pending_state.name = "EyeObservedState"
	pending_visibility.name = "MainViewportVisibility2D"
	pending_state.teleport_point_id = &"eye_pending"
	pending_point.point_id = &"eye_pending"
	pending_point.global_position = Vector2(180, 180)

	root.add_child(pending_target)
	pending_target.add_child(pending_state)
	pending_state.add_child(pending_visibility)
	root.add_child(pending_points_root)
	pending_points_root.add_child(pending_point)
	pending_state.teleport_points_root_path = pending_state.get_path_to(pending_points_root)
	await process_frame

	pending_state.call("_on_visibility_state_changed", MainViewportVisibility2D.VisibilityState.FULL, MainViewportVisibility2D.VisibilityState.NONE)
	pending_state.call("_on_visibility_state_changed", MainViewportVisibility2D.VisibilityState.NONE, MainViewportVisibility2D.VisibilityState.FULL)
	_expect(not pending_state.is_pending_teleport(), failures, "EyeObservedState should not wait for an outside-view point when authored presets are available.")
	_expect(pending_target.global_position == pending_point.global_position, failures, "EyeObservedState should accept visible preset points and let observation resume after the animation.")

	pending_target.queue_free()
	pending_points_root.queue_free()
	await process_frame


func _test_laser_stalemate_runtime(failures: Array[String]) -> void:
	var packed := load(LASER_SCENE) as PackedScene
	_expect(packed != null, failures, "LaserBeam2D scene should load.")
	if packed == null:
		return
	var player_laser := packed.instantiate() as LaserBeam2D
	var boss_laser := packed.instantiate() as LaserBeam2D
	root.add_child(player_laser)
	root.add_child(boss_laser)
	await process_frame

	var player_line := player_laser.get_node_or_null("Line2D") as Line2D
	var boss_line := boss_laser.get_node_or_null("Line2D") as Line2D
	_expect(player_line != null and boss_line != null, failures, "LaserBeam2D instances should keep authored Line2D children.")
	if player_line != null and boss_line != null:
		_expect(player_line.material != null and boss_line.material != null, failures, "LaserBeam2D Line2D nodes should keep shader materials.")
		_expect(player_line.material != boss_line.material, failures, "LaserBeam2D should duplicate line materials per instance so runtime shader params do not leak.")
		var player_material := player_line.material as ShaderMaterial
		if player_material != null:
			_expect(absf(float(player_material.get_shader_parameter("thickness")) - 0.0310000014725) < 0.0001, failures, "LaserBeam2D runtime material should keep the authored shader core thickness before firing.")

	player_laser.team = &"player"
	boss_laser.team = &"boss"
	player_laser.set_source(Vector2(100, 360), Vector2.RIGHT)
	boss_laser.set_source(Vector2(1180, 360), Vector2.LEFT)
	player_laser.set_active(true)
	boss_laser.set_active(true)
	player_laser.force_update_beam()
	boss_laser.force_update_beam()
	if player_line != null and player_line.material is ShaderMaterial:
		var player_material_after_fire := player_line.material as ShaderMaterial
		_expect(absf(float(player_material_after_fire.get_shader_parameter("thickness")) - 0.0310000014725) < 0.0001, failures, "LaserBeam2D runtime material should not rewrite shader core thickness while firing.")

	_expect(absf(player_laser.get_segment_end().x - 640.0) < 4.0, failures, "Player laser should stop at the opposing boss laser collision point.")
	_expect(absf(boss_laser.get_segment_end().x - 640.0) < 4.0, failures, "Boss laser should stop at the opposing player laser collision point.")

	boss_laser.set_active(false)
	player_laser.force_update_beam()
	_expect(player_laser.get_segment_end().x > 1200.0, failures, "Player laser should extend to the viewport edge after the opposing laser disappears.")

	player_laser.queue_free()
	boss_laser.queue_free()
	await process_frame


func _test_boss_damage_visibility_runtime(failures: Array[String]) -> void:
	var boss_packed := load(BOSS_SCENE) as PackedScene
	var laser_packed := load(LASER_SCENE) as PackedScene
	_expect(boss_packed != null, failures, "PolygonBoss scene should load.")
	_expect(laser_packed != null, failures, "LaserBeam2D scene should load for boss damage test.")
	if boss_packed == null or laser_packed == null:
		return
	var boss := boss_packed.instantiate() as PolygonBoss
	var hitbox := laser_packed.instantiate() as LaserBeam2D
	root.add_child(boss)
	root.add_child(hitbox)
	await process_frame

	hitbox.team = &"player"
	hitbox.damage = 30
	boss.force_visibility_state_for_test(MainViewportPolygonVisibility2D.VisibilityState.FULL)
	var full_health := boss.current_health
	hitbox.damage = int(ceil(float(full_health) * 0.26))
	_expect(not boss.receive_hit(hitbox), failures, "PolygonBoss should reject player damage while fully visible.")
	_expect(boss.current_health == full_health, failures, "PolygonBoss health should not change while fully visible.")

	boss.force_visibility_state_for_test(MainViewportPolygonVisibility2D.VisibilityState.PARTIAL)
	_expect(boss.receive_hit(hitbox), failures, "PolygonBoss should accept player damage while partially visible.")
	_expect(boss.current_health == full_health - hitbox.damage, failures, "PolygonBoss should subtract damage while partially visible.")
	_expect(boss.phase == 2, failures, "PolygonBoss should advance to phase 2 at the first health threshold.")

	boss.queue_free()
	hitbox.queue_free()
	await process_frame


func _test_boss_phase1_laser_runtime(failures: Array[String]) -> void:
	var boss_packed := load(BOSS_SCENE) as PackedScene
	_expect(boss_packed != null, failures, "PolygonBoss scene should load for Phase1 laser runtime.")
	if boss_packed == null:
		return
	var boss := boss_packed.instantiate() as PolygonBoss
	root.add_child(boss)
	await process_frame

	var laser_started := [false]
	boss.boss_laser_started.connect(func(): laser_started[0] = true)
	boss.phase = 1
	boss.set_activated(true)
	boss.set("_attack_sequence_index", 1)
	boss.call("_start_next_attack")
	for i in range(12):
		boss.call("_update_attack_state", 0.12)
		await process_frame
		if laser_started[0]:
			break

	_expect(laser_started[0], failures, "PolygonBoss Phase1 should be able to start its laser from the normal attack sequence.")
	var laser := boss.get_node_or_null("%BossLaserBeam")
	_expect(laser != null and bool(laser.call("is_active")), failures, "PolygonBoss Phase1 laser sequence should activate the authored BossLaserBeam.")

	boss.queue_free()
	await process_frame


func _test_boss_dash_contact_damage_runtime(failures: Array[String]) -> void:
	var boss_packed := load(BOSS_SCENE) as PackedScene
	var player_packed := load(PLAYER_SCENE) as PackedScene
	_expect(boss_packed != null, failures, "PolygonBoss scene should load for dash contact damage.")
	_expect(player_packed != null, failures, "Player scene should load for dash contact damage.")
	if boss_packed == null or player_packed == null:
		return
	var boss := boss_packed.instantiate() as PolygonBoss
	var player := player_packed.instantiate()
	root.add_child(player)
	root.add_child(boss)
	await process_frame

	player.global_position = Vector2(420, 420)
	boss.global_position = player.global_position
	boss.setup(player, null)
	boss.set_activated(true)
	boss.contact_damage = 2
	var before := float(player.call("get_observation_value"))
	boss.call("set_contact_damage_enabled", true)
	await physics_frame
	await physics_frame
	boss.call("_apply_contact_hitbox_damage")
	await process_frame
	var after := float(player.call("get_observation_value"))

	_expect(after < before, failures, "PolygonBoss dash/contact hitbox should reduce the player's observation value while enabled.")

	player.call("reset_observation")
	player.set("_hit_invulnerable_timer", 0.0)
	player.global_position = Vector2(500, 420)
	boss.global_position = Vector2(260, 420)
	boss.set("phase", 2)
	boss.set("_dash_state", 2) # DASH_MOVE
	boss.set("_dash_timer", 0.4)
	boss.set("_dash_elapsed", 0.0)
	boss.set("_dash_direction", Vector2.RIGHT)
	boss.set("_dash_velocity", Vector2(6400, 0))
	boss.call("set_contact_damage_enabled", true)
	var swept_before := float(player.call("get_observation_value"))
	boss.call("_physics_process", 0.08)
	await process_frame
	var swept_after := float(player.call("get_observation_value"))
	_expect(swept_after < swept_before, failures, "PolygonBoss dash should damage the player when it sweeps across the Hurtbox between physics overlaps.")

	boss.queue_free()
	player.queue_free()
	await process_frame


func _test_phase3_camera_pause_stuck_runtime(failures: Array[String]) -> void:
	var boss_packed := load(BOSS_SCENE) as PackedScene
	_expect(boss_packed != null, failures, "PolygonBoss scene should load for Phase3 camera pause runtime.")
	if boss_packed == null:
		return
	var boss := boss_packed.instantiate() as PolygonBoss
	var camera := Node.new()
	var fake_game := FakePausedGame.new()
	root.add_child(boss)
	root.add_child(camera)
	root.add_child(fake_game)
	await process_frame

	var stuck_count := [0]
	var shockwave_count := [0]
	var seal_seconds := [-1.0]
	boss.phase3_boss_stuck_at_camera_border.connect(func(_position: Vector2) -> void:
		stuck_count[0] += 1
	)
	boss.phase3_shockwave_fired.connect(func(_position: Vector2, _radius: float) -> void:
		shockwave_count[0] += 1
	)
	boss.camera_pause_seal_requested.connect(func(duration: float) -> void:
		seal_seconds[0] = duration
	)

	boss.set("_camera", camera)
	boss.phase = 3
	boss.phase3_stuck_grace_seconds = 0.0
	boss.phase3_camera_lock_break_seconds = 0.05
	boss.camera_pause_seal_seconds = 0.25
	boss.set("_phase3_horizontal_chase_enabled", true)
	boss.global_position = Vector2(200, 360)
	fake_game.is_paused = true

	var start_position := boss.global_position
	boss.call("_update_phase_3_escape_motion", 0.02, 1.0)
	await process_frame
	_expect(boss.global_position.x > start_position.x, failures, "PolygonBoss should keep moving while camera pause is active until it reaches the viewport edge.")
	_expect(not bool(boss.get("_phase3_stuck")), failures, "PolygonBoss should not enter Phase3 stuck state before it is half outside the paused camera view.")
	_expect(stuck_count[0] == 0, failures, "PolygonBoss should not emit the stuck signal immediately on camera pause.")

	boss.global_position = Vector2(1290, 360)
	boss.call("_update_phase_3_escape_motion", 0.02, 1.0)
	await process_frame
	_expect(bool(boss.get("_phase3_stuck")), failures, "PolygonBoss should enter Phase3 stuck state once its center crosses the paused camera right edge.")
	_expect(stuck_count[0] == 1, failures, "PolygonBoss should emit the Phase3 stuck signal once when pinned at the camera border.")
	boss.call("_update_phase_3_escape_motion", 0.05, 1.0)
	await process_frame
	_expect(shockwave_count[0] == 1, failures, "PolygonBoss should fire a shockwave after the Phase3 stuck lock-break timer.")
	_expect(absf(seal_seconds[0] - 0.25) < 0.001, failures, "PolygonBoss shockwave should request camera-pause seal duration.")
	_expect(camera.process_mode == Node.PROCESS_MODE_INHERIT, failures, "PolygonBoss shockwave should force camera processing back on.")

	boss.queue_free()
	camera.queue_free()
	fake_game.queue_free()
	await process_frame


func _test_boss_minion_laser_follows_minion_runtime(failures: Array[String]) -> void:
	var packed := load(BOSS_MINION_SCENE_PATH) as PackedScene
	_expect(packed != null, failures, "BossMinion scene should load for laser follow runtime.")
	if packed == null:
		return
	var boss := Node2D.new()
	var player := Node2D.new()
	var minion := packed.instantiate()
	boss.name = "BossForMinionLaser"
	player.name = "PlayerForMinionLaser"
	boss.add_to_group("boss")
	player.add_to_group("player")
	boss.global_position = Vector2(420, 320)
	player.global_position = Vector2(900, 320)
	root.add_child(boss)
	root.add_child(player)
	root.add_child(minion)
	await process_frame

	minion.set("laser_hold_seconds", 1.0)
	minion.call("setup_guard", boss, player, 0, 1)
	minion.global_position = Vector2(500, 320)
	minion.call("_fire_laser")
	await process_frame
	var laser := minion.get("_laser") as LaserBeam2D
	_expect(laser != null and laser.is_active(), failures, "BossMinion should fire an active laser for the follow test.")
	if laser != null:
		var moved_position := Vector2(580, 320)
		minion.global_position = moved_position
		minion.call("_tick_laser", 0.016)
		await process_frame
		_expect(laser.get_segment_start().distance_to(minion.global_position) <= 0.5, failures, "BossMinion active laser source should follow the minion while keeping its fired direction.")

	minion.queue_free()
	boss.queue_free()
	player.queue_free()
	await process_frame


class FakePausedGame:
	extends Node
	var is_paused := false

	func _init() -> void:
		add_to_group("game")

	func is_camera_pause_active() -> bool:
		return is_paused


func _test_phase3_external_route_runtime(failures: Array[String]) -> void:
	var stage2_packed := load(STAGE2_SCENE) as PackedScene
	_expect(stage2_packed != null, failures, "Stage2 scene should load for Phase3 external route runtime.")
	if stage2_packed == null:
		return
	var stage2 := stage2_packed.instantiate()
	root.add_child(stage2)
	await process_frame

	var coordinator := stage2.get_node_or_null("Stage2BossArena/Phase3ChaseCoordinator")
	var route := stage2.get_node_or_null("Phase3HorizontalChaseRoute")
	var flash := stage2.get_node_or_null("Stage2BossArena/FlashLayer/FlashRect") as ColorRect
	_expect(coordinator != null, failures, "Stage2 should expose its Phase3 coordinator for runtime chase.")
	_expect(route != null, failures, "Stage2 should expose its external Phase3 route for runtime chase.")
	if coordinator == null or route == null:
		stage2.queue_free()
		await process_frame
		return
	_expect(coordinator.has_method("begin_chase"), failures, "Stage2 Phase3 coordinator should expose begin_chase to GDScript.")

	var player := Node2D.new()
	var boss_packed := load(BOSS_SCENE) as PackedScene
	_expect(boss_packed != null, failures, "PolygonBoss scene should load for Phase3 external route runtime.")
	if boss_packed == null:
		stage2.queue_free()
		await process_frame
		return
	var boss := boss_packed.instantiate() as PolygonBoss
	var camera := Node.new()
	root.add_child(player)
	root.add_child(boss)
	root.add_child(camera)

	coordinator.call("begin_chase", player, boss, camera)
	await process_frame
	_expect(flash != null and flash.visible, failures, "Phase3 begin_chase should show the fullscreen flash before teleporting.")
	await create_timer(0.45).timeout

	_expect(player.global_position == route.get_node("PlayerChaseStart").global_position, failures, "Phase3 begin_chase should teleport the player to the external Stage2 route marker.")
	_expect(boss.global_position == route.get_node("BossChaseStart").global_position, failures, "Phase3 begin_chase should teleport the boss to the external Stage2 route marker.")
	_expect(bool(boss.get("_phase3_horizontal_chase_enabled")), failures, "Phase3 begin_chase should request horizontal boss chase mode when the boss supports it.")
	var respawn := coordinator.call("get_phase3_respawn_position", player) as Vector2
	_expect(respawn.x < boss.global_position.x, failures, "Phase3 respawn should be to the left of the active boss, not below the old arena.")
	_expect(respawn.y < boss.global_position.y, failures, "Phase3 respawn should sit above the active boss by a safe offset.")

	coordinator.call("finish_chase", player, camera)
	stage2.queue_free()
	player.queue_free()
	boss.queue_free()
	camera.queue_free()
	await process_frame


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
