extends SceneTree


func _init() -> void:
	root.size = Vector2i(1280, 720)
	print("ROOT_SIZE=", root.size, " RECT=", root.get_visible_rect())

	var laser_scene := load("uid://dogsc4rbmfvjk") as PackedScene
	var player_laser := laser_scene.instantiate()
	var boss_laser := laser_scene.instantiate()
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
	print("PLAYER_BASE=", player_laser.get_base_segment_end(), " PLAYER_END=", player_laser.get_segment_end())
	print("BOSS_BASE=", boss_laser.get_base_segment_end(), " BOSS_END=", boss_laser.get_segment_end())
	boss_laser.set_active(false)
	player_laser.force_update_beam()
	print("PLAYER_AFTER=", player_laser.get_segment_end())

	var target := StaticBody2D.new()
	var state := EyeObservedState.new()
	var visibility := MainViewportVisibility2D.new()
	var points_root := Node2D.new()
	var visible_point := EyeTeleportPoint.new()
	target.name = "Target"
	state.name = "State"
	visibility.name = "MainViewportVisibility2D"
	state.teleport_point_id = &"eye"
	visible_point.point_id = &"eye"
	visible_point.global_position = Vector2(180, 180)
	root.add_child(target)
	target.add_child(state)
	state.add_child(visibility)
	root.add_child(points_root)
	points_root.add_child(visible_point)
	state.teleport_points_root_path = state.get_path_to(points_root)
	await process_frame
	print("POINT_OUTSIDE_BEFORE=", state.call("_is_point_fully_outside_main_viewport", visible_point))
	state.call("_on_visibility_state_changed", MainViewportVisibility2D.VisibilityState.FULL, MainViewportVisibility2D.VisibilityState.NONE)
	state.call("_on_visibility_state_changed", MainViewportVisibility2D.VisibilityState.NONE, MainViewportVisibility2D.VisibilityState.FULL)
	print("PENDING=", state.is_pending_teleport(), " TARGET=", target.global_position)
	quit(0)
