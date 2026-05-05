extends SceneTree


func _init() -> void:
	var failures: Array[String] = []
	await _test_visual_block_visibility(failures)
	await _test_window_align_target(failures)
	await _test_window_calculator_edges(failures)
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

	target.queue_free()


func _test_window_calculator_edges(failures: Array[String]) -> void:
	var manager := FakeWindowBoundsManager.new()
	var calculator := WindowCalculator.new()
	root.add_child(manager)
	manager.add_to_group("window_bounds_manager")
	root.add_child(calculator)
	await process_frame

	calculator.press_button(&"C")
	calculator.press_button(&"D")
	var edges := calculator.get_current_edges()
	_expect(int(edges.get("top", 0)) == 120 and int(edges.get("bottom", 0)) == 120, failures, "WindowCalculator should accumulate authored edge deltas from pressed buttons.")
	_expect(calculator.submit_combination(), failures, "WindowCalculator should accept the C+D default combination.")
	_expect(manager.begin_count == 1, failures, "Correct calculation should begin a temporary window edge effect.")
	calculator.expire_current_effect()
	_expect(manager.end_count == 1, failures, "Calculator timeout/expiry should restore the temporary window edge effect.")

	calculator.press_button(&"A")
	_expect(not calculator.submit_combination(), failures, "Wrong calculator combination should fail.")
	_expect(manager.end_count == 1, failures, "Wrong combination should not end an already restored effect twice.")

	manager.queue_free()
	calculator.queue_free()


class FakeWindowBoundsManager:
	extends Node

	var begin_count := 0
	var end_count := 0
	var last_edges := {}
	var last_token := 0

	func begin_temporary_edges(edges: Dictionary, token: int = 0) -> int:
		begin_count += 1
		last_edges = edges.duplicate()
		last_token = token if token != 0 else 1001
		return last_token

	func end_temporary_edges(token: int) -> void:
		if token == last_token:
			end_count += 1


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
