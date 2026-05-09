extends SceneTree


func _init() -> void:
	var failures: Array[String] = []
	await _test_visual_block_visibility(failures)
	await _test_stage3_gate_runtime(failures)
	await _test_window_manager_alignment_zone(failures)
	await _test_window_align_target(failures)
	await _test_window_calculator_edges(failures)
	await _test_player_blind_observation_source(failures)
	await process_frame

	if failures.is_empty():
		print("WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_visual_block_visibility(failures: Array[String]) -> void:
	var block := VisualBlock2D.new()
	var visual := Polygon2D.new()
	var collision_root := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	visual.name = "BlockVisual"
	collision_root.name = "CollisionRoot"
	block.name = "VisualBlock2D"
	block.visual_root_path = NodePath("BlockVisual")
	block.collision_root_path = NodePath("CollisionRoot")
	block.active_when_partial = true
	block.active_when_full = false

	root.add_child(block)
	block.add_child(visual)
	block.add_child(collision_root)
	collision_root.add_child(shape)
	await process_frame

	block.apply_visibility_state(0)
	_expect(not visual.visible and shape.disabled, failures, "VisualBlock2D should hide visuals and disable collision at NONE.")
	block.apply_visibility_state(1)
	_expect(visual.visible and not shape.disabled, failures, "VisualBlock2D should enable the block at PARTIAL when configured.")
	block.apply_visibility_state(2)
	_expect(not visual.visible and shape.disabled, failures, "VisualBlock2D should support FULL-hidden blocks for alignment puzzles.")

	block.queue_free()


func _test_stage3_gate_runtime(failures: Array[String]) -> void:
	var gate := Stage3MechanismGate.new()
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	gate.name = "Stage3MechanismGate"
	gate.add_child(shape)
	root.add_child(gate)
	await process_frame

	_expect(gate.visible and not shape.disabled and gate.is_closed(), failures, "Stage3MechanismGate should start as a visible closed authored door.")
	gate.open()
	await process_frame
	_expect(not gate.visible and shape.disabled and not gate.is_closed(), failures, "Stage3MechanismGate.open should hide and disable collision.")
	gate.close()
	await process_frame
	_expect(gate.visible and not shape.disabled and gate.is_closed(), failures, "Stage3MechanismGate.close should restore collision and visibility.")

	gate.queue_free()


func _test_window_align_target(failures: Array[String]) -> void:
	var target := WindowAlignTarget.new()
	var aligned_count := [0]
	target.target_rect = Rect2i(Vector2i(100, 100), Vector2i(1280, 720))
	target.position_tolerance = 10
	target.size_tolerance = 10
	target.aligned.connect(func() -> void:
		aligned_count[0] += 1
	)
	root.add_child(target)
	await process_frame

	target.set_test_window_rect(Rect2i(Vector2i(105, 96), Vector2i(1274, 728)))
	_expect(target.is_aligned(), failures, "WindowAlignTarget should accept rects within position/size tolerance.")
	_expect(aligned_count[0] == 1, failures, "WindowAlignTarget should emit aligned when entering the aligned state.")
	target.set_test_window_rect(Rect2i(Vector2i(180, 96), Vector2i(1274, 728)))
	_expect(not target.is_aligned(), failures, "WindowAlignTarget should leave aligned state when the window drifts beyond tolerance.")

	var manager := WindowManager.new()
	root.add_child(manager)
	await process_frame
	var overlay_rect := Rect2i(Vector2i(260, 190), Vector2i(920, 540))
	manager.call("show_alignment_zone", &"target_runtime_zone", overlay_rect)
	target.set("alignment_zone_id", &"target_runtime_zone")
	target.set_test_window_rect(Rect2i(Vector2i(263, 188), Vector2i(918, 542)))
	_expect(target.is_aligned(), failures, "WindowAlignTarget should read target rects from WindowManager root-window alignment zones.")
	manager.queue_free()
	target.queue_free()


func _test_window_manager_alignment_zone(failures: Array[String]) -> void:
	var manager := WindowManager.new()
	root.add_child(manager)
	await process_frame

	var rect := Rect2i(Vector2i(48, 64), Vector2i(320, 180))
	var zone: Variant = manager.call("show_alignment_zone", &"runtime_test_zone", rect)
	_expect(zone != null, failures, "WindowManager.show_alignment_zone should return the root-window overlay Control.")
	_expect(manager.call("get_alignment_zone_rect", &"runtime_test_zone") == rect, failures, "WindowManager should remember alignment zone rects by id.")
	manager.call("hide_alignment_zone", &"runtime_test_zone")
	_expect(manager.call("get_alignment_zone_rect", &"runtime_test_zone") == Rect2i(), failures, "WindowManager.hide_alignment_zone should clear the target rect.")

	manager.queue_free()


func _test_window_calculator_edges(failures: Array[String]) -> void:
	for existing in get_nodes_in_group("window_bounds_manager"):
		existing.remove_from_group("window_bounds_manager")

	var manager := WindowBoundsManager.new()
	var calculator := WindowCalculator.new()
	manager.animation_duration = 0.0
	root.add_child(manager)
	root.add_child(calculator)
	await process_frame
	manager.capture_base_window(Vector2i(100, 100), Vector2i(640, 360))
	var base_rect := manager.get_target_rect()

	calculator.press_button(&"C")
	calculator.press_button(&"D")
	var edges := calculator.get_current_edges()
	_expect(int(edges.get("top", 0)) == 120 and int(edges.get("bottom", 0)) == 120, failures, "WindowCalculator should accumulate authored edge deltas from pressed buttons.")
	_expect(calculator.submit_combination(), failures, "WindowCalculator should accept the C+D default combination.")
	var applied_rect := manager.get_target_rect()
	_expect(applied_rect != base_rect and applied_rect.size.y == base_rect.size.y + 240, failures, "Correct calculation should begin a temporary window edge effect. base=%s applied=%s" % [base_rect, applied_rect])
	calculator.expire_current_effect()
	_expect(manager.get_target_rect() == base_rect, failures, "Calculator timeout/expiry should restore the temporary window edge effect.")

	calculator.press_button(&"C")
	calculator.press_button(&"D")
	_expect(calculator.submit_combination(), failures, "WindowCalculator should accept C+D before committing permanently.")
	_expect(calculator.call("commit_current_edges_permanent"), failures, "WindowCalculator should expose a permanent commit after alignment succeeds.")
	var committed_rect := manager.get_target_rect()
	_expect(committed_rect != base_rect and committed_rect.size.y == base_rect.size.y + 240, failures, "Calculator permanent commit should keep the successful window increase.")
	calculator.expire_current_effect()
	_expect(manager.get_target_rect() == committed_rect, failures, "Calculator expiry should not undo a committed permanent effect.")

	calculator.press_button(&"A")
	_expect(not calculator.submit_combination(), failures, "Wrong calculator combination should fail.")
	_expect(manager.get_target_rect() == committed_rect, failures, "Wrong combination should not undo an already committed permanent effect.")

	manager.queue_free()
	calculator.queue_free()


func _test_player_blind_observation_source(failures: Array[String]) -> void:
	var player_packed := load("res://scenes/EntityOrgan/Player/player_component.tscn") as PackedScene
	_expect(player_packed != null, failures, "Player scene should load for blind observation runtime test.")
	if player_packed == null:
		return

	var player := player_packed.instantiate()
	root.add_child(player)
	await process_frame
	player.set("observation_zero_kills_player", false)
	player.set("offscreen_survival_seconds", 4.0)
	player.set("observation_recover_seconds", 4.0)
	player.call("reset_observation")
	player.call("spend_observation", 0.2)
	player.call("set_observed", true)
	player.call("tick_observation", 0.5)
	var observed_value := float(player.call("get_observation_value"))

	player.call("set_blind_observation_source", 77, true)
	player.call("tick_observation", 0.5)
	var blind_value := float(player.call("get_observation_value"))
	_expect(blind_value < observed_value, failures, "Blind observation source should make the player drain observation while still in the main viewport.")

	player.call("set_blind_observation_source", 77, false)
	player.call("tick_observation", 0.5)
	var recovered_value := float(player.call("get_observation_value"))
	_expect(recovered_value > blind_value, failures, "Clearing blind observation source should let the player recover while observed again.")

	player.queue_free()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
