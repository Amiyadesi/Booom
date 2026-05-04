extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const ARENA_SCENE := "res://scenes/Game/Stage/Stage2BossArena.tscn"
const ARENA_SCRIPT := "res://scenes/Game/Stage/stage2_boss_arena.gd"
const EYE_PLATFORM_SCENE := "res://scenes/StageOrgan/Interactables/eye_teleport_platform.tscn"
const EYE_STATE_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/EyeObservedState.cs"
const LASER_SCENE := "uid://dogsc4rbmfvjk"
const LASER_SCRIPT := "res://scripts/csharp/ComponentOrgan/Combat/LaserBeam2D.cs"
const BOSS_SCENE := "uid://p3lemvo4fdsy"
const BOSS_SCRIPT := "uid://ba41i704rcudw"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const PLAYER_SCRIPT := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"


func _init() -> void:
	root.size = Vector2i(1280, 720)
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_arena_scene_contract(failures)
	await _test_eye_platform_runtime(failures)
	await _test_laser_stalemate_runtime(failures)
	await _test_boss_damage_visibility_runtime(failures)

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
	var laser_source := _read_text(LASER_SCRIPT)
	var player_scene := _read_text(PLAYER_SCENE)
	var player_source := _read_text(PLAYER_SCRIPT)

	_expect(stage2_source.contains("Stage2BossArena.tscn"), failures, "Stage2 should instance the authored boss arena.")
	_expect(stage2_script.contains("Call(\"setup\", player, _phantomCamera2D)"), failures, "Stage2 should pass player and camera to the boss arena.")
	_expect(arena_source.contains("BgLayer") and arena_source.contains("BgRect"), failures, "Boss arena should keep the authored battle background layer.")
	_expect(arena_source.contains("Color(0.95, 0.05, 0.12, 1)") and arena_source.contains("Color(0.45, 0.08, 0.9, 1)"), failures, "Boss arena background shader should use boss red and purple colors.")
	_expect(arena_script.contains("_set_boss_bg_visible(false, true)") and arena_script.contains("_set_boss_bg_visible(true)") and arena_script.contains("_set_boss_bg_visible(false)"), failures, "Boss arena script should hide BgLayer before/after battle and show it during battle.")
	_expect(eye_source.contains("_pointPool"), failures, "EyeObservedState should keep a shuffled point pool for non-repeating preset teleports.")
	_expect(eye_source.contains("_find_teleport_point_from_pool"), failures, "EyeObservedState should choose preset teleport candidates from the shuffled pool.")
	_expect(eye_source.contains("ResolveNodePath") and eye_source.contains("StartsWith(\"/\")") and eye_source.contains("!IsInsideTree()"), failures, "EyeObservedState should not resolve absolute NodePaths while outside the active scene tree.")
	_expect(laser_source.contains("_clip_ray_to_viewport"), failures, "LaserBeam2D should clip beams to the main viewport.")
	_expect(laser_source.contains("_segment_intersection"), failures, "LaserBeam2D should stop opposing beams at an intersection.")
	_expect(player_scene.contains("PlayerLaserBeam"), failures, "Player scene should contain an authored PlayerLaserBeam node.")
	_expect(player_source.contains("laser_observation_cost_per_second"), failures, "Player laser should consume observation value while firing.")


func _test_arena_scene_contract(failures: Array[String]) -> void:
	var packed := load(ARENA_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2BossArena scene should load.")
	if packed == null:
		return
	var arena := packed.instantiate()
	root.add_child(arena)
	await process_frame

	_expect(arena.get_node("FixedPlatforms").get_child_count() == 7, failures, "Boss arena should contain 7 authored fixed platforms.")
	_expect(arena.get_node("EyePlatforms").get_child_count() == 7, failures, "Boss arena should contain 7 authored eye platforms.")
	_expect(arena.get_node_or_null("%PolygonBoss") != null, failures, "Boss arena should contain the polygon boss.")
	_expect(arena.get_node_or_null("%BossHealthBar") != null, failures, "Boss arena should contain the boss health bar.")
	var bg_layer := arena.get_node_or_null("BgLayer") as CanvasLayer
	var bg_rect := arena.get_node_or_null("BgLayer/BgRect") as ColorRect
	_expect(bg_layer != null, failures, "Boss arena should contain a battle BgLayer.")
	_expect(bg_layer != null and not bg_layer.visible, failures, "Boss arena BgLayer should be hidden before battle.")
	_expect(bg_rect != null and bg_rect.material != null, failures, "Boss arena BgRect should keep its shader material.")
	var boss := arena.get_node_or_null("%PolygonBoss")
	_expect(boss != null and boss.get_node_or_null("%BossLaserBeam") != null, failures, "PolygonBoss should contain an authored boss laser.")

	arena.queue_free()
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

	player_laser.team = &"player"
	boss_laser.team = &"boss"
	player_laser.set_source(Vector2(100, 360), Vector2.RIGHT)
	boss_laser.set_source(Vector2(1180, 360), Vector2.LEFT)
	player_laser.set_active(true)
	boss_laser.set_active(true)
	player_laser.force_update_beam()
	boss_laser.force_update_beam()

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
	_expect(not boss.receive_hit(hitbox), failures, "PolygonBoss should reject player damage while fully visible.")
	_expect(boss.current_health == full_health, failures, "PolygonBoss health should not change while fully visible.")

	boss.force_visibility_state_for_test(MainViewportPolygonVisibility2D.VisibilityState.PARTIAL)
	_expect(boss.receive_hit(hitbox), failures, "PolygonBoss should accept player damage while partially visible.")
	_expect(boss.current_health == full_health - 30, failures, "PolygonBoss should subtract damage while partially visible.")
	_expect(boss.phase == 2, failures, "PolygonBoss should advance to phase 2 at the first health threshold.")

	boss.queue_free()
	hitbox.queue_free()
	await process_frame


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
