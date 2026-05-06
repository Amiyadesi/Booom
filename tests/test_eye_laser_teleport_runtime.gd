extends SceneTree


func _init() -> void:
	var failures: Array[String] = []
	await _test_laser_hit_teleports_in_sequence(failures)
	await _test_laser_hit_plays_platform_animation_and_gold_visual(failures)
	await process_frame

	if failures.is_empty():
		print("EYE_LASER_TELEPORT_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_laser_hit_teleports_in_sequence(failures: Array[String]) -> void:
	var target := StaticBody2D.new()
	var state := EyeObservedState.new()
	var points_root := Node2D.new()
	var point_a := EyeTeleportPoint.new()
	var point_b := EyeTeleportPoint.new()
	var point_c := EyeTeleportPoint.new()
	var laser := Area2D.new()

	target.name = "LaserTeleportTarget"
	state.name = "EyeObservedState"
	state.teleport_point_id = &"laser_seq"
	state.teleport_points_root_path = NodePath("")
	state.laser_teleport_cooldown_seconds = 0.18

	point_a.point_id = &"laser_seq"
	point_b.point_id = &"laser_seq"
	point_c.point_id = &"laser_seq"
	point_a.global_position = Vector2(120, 120)
	point_b.global_position = Vector2(240, 120)
	point_c.global_position = Vector2(360, 120)

	root.add_child(target)
	target.add_child(state)
	root.add_child(points_root)
	points_root.add_child(point_a)
	points_root.add_child(point_b)
	points_root.add_child(point_c)
	root.add_child(laser)
	state.teleport_points_root_path = state.get_path_to(points_root)
	await process_frame

	_expect(state.receive_hit(laser), failures, "EyeObservedState should accept a laser hit.")
	_expect(target.global_position == point_a.global_position, failures, "First laser hit should force the platform to the first authored point.")

	var after_first := target.global_position
	state.receive_hit(laser)
	_expect(target.global_position == after_first, failures, "Immediate repeated laser hits should be cooldown-gated instead of spamming teleports.")

	await create_timer(0.22).timeout
	state.receive_hit(laser)
	_expect(target.global_position == point_b.global_position, failures, "After cooldown, laser hit should advance to the next authored point.")

	await create_timer(0.22).timeout
	state.receive_hit(laser)
	_expect(target.global_position == point_c.global_position, failures, "Laser hits should always advance to the next authored point; legacy stasis opt-out is removed.")

	target.queue_free()
	points_root.queue_free()
	laser.queue_free()


func _test_laser_hit_plays_platform_animation_and_gold_visual(failures: Array[String]) -> void:
	var platform_scene := load("res://scenes/StageOrgan/Interactables/eye_teleport_platform.tscn") as PackedScene
	_expect(platform_scene != null, failures, "EyeTeleportPlatform scene should load for laser animation runtime test.")
	if platform_scene == null:
		return

	var platform := platform_scene.instantiate()
	var points_root := Node2D.new()
	var point := EyeTeleportPoint.new()
	var laser := LaserBeam2D.new()
	root.add_child(platform)
	root.add_child(points_root)
	root.add_child(laser)
	await process_frame

	var state := platform.get_node_or_null("EyeObservedState") as EyeObservedState
	var glow := platform.get_node_or_null("Glow") as Sprite2D
	_expect(state != null, failures, "EyeTeleportPlatform should expose its EyeObservedState child.")
	_expect(glow != null, failures, "EyeTeleportPlatform should expose its Glow child.")
	if state == null:
		platform.queue_free()
		points_root.queue_free()
		laser.queue_free()
		return

	point.point_id = state.teleport_point_id
	point.global_position = Vector2(480, 96)
	points_root.add_child(point)
	state.teleport_points_root_path = state.get_path_to(points_root)
	laser.beam_color = Color(0.15, 0.3, 1.0, 0.95)
	await process_frame

	var start_position: Vector2 = platform.global_position
	_expect(state.receive_hit(laser), failures, "EyeObservedState should accept laser hits for animated teleport.")
	_expect(platform.call("is_teleporting"), failures, "Laser hits should put the platform into the authored teleport animation before moving it.")
	_expect(platform.global_position == start_position, failures, "Laser teleport should not instantly move before the disappear animation starts.")
	if glow != null:
		_expect(glow.visible, failures, "Laser hits should force the eye platform glow visible during teleport.")
		_expect(glow.modulate.r > glow.modulate.b and glow.modulate.g > glow.modulate.b, failures, "Laser hit glow should turn gold instead of inheriting the raw beam color.")

	await create_timer(0.45).timeout
	_expect(platform.global_position == point.global_position, failures, "Laser teleport should land on the next point after the animation.")

	platform.queue_free()
	points_root.queue_free()
	laser.queue_free()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
