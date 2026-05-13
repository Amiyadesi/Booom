extends SceneTree


func _init() -> void:
	var failures: Array[String] = []
	await _test_visual_block_visibility(failures)
	await _test_stage3_gate_runtime(failures)
	await _test_stage3_gate_visual_contract(failures)
	await _test_mechanism_button_visual_feedback(failures)
	await _test_window_manager_alignment_zone(failures)
	await _test_alignment_zone_visual_contract(failures)
	await _test_window_align_target(failures)
	await _test_window_calculator_edges(failures)
	await _test_window_bounds_manager_clears_transient_edges_on_level_change(failures)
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
	_expect(gate.visible and shape.disabled and not gate.is_closed(), failures, "Stage3MechanismGate.open should keep authored art visible while disabling the physical blocker.")
	gate.close()
	await process_frame
	_expect(gate.visible and not shape.disabled and gate.is_closed(), failures, "Stage3MechanismGate.close should restore collision and visibility.")

	gate.queue_free()


func _test_stage3_gate_visual_contract(failures: Array[String]) -> void:
	var packed := load("res://scenes/StageOrgan/Interactables/stage3_mechanism_gate.tscn") as PackedScene
	_expect(packed != null, failures, "Stage3 mechanism gate scene should load.")
	if packed == null:
		return

	var gate := packed.instantiate()
	root.add_child(gate)
	await process_frame

	for path in [
		"RailLeft",
		"RailRight",
		"PanelGroup",
		"PanelGroup/PanelUpper",
		"PanelGroup/PanelLower",
		"LockCore",
		"LightStripLeft",
		"LightStripRight",
	]:
		_expect(gate.get_node_or_null(path) != null, failures, "Stage3 mechanism gate should expose authored mechanical visual part: %s." % path)
	var open_offset_value: Variant = gate.get("open_offset")
	var open_duration_value: Variant = gate.get("open_duration")
	_expect(open_offset_value is Vector2, failures, "Stage3MechanismGate should export open_offset for editor tuning.")
	_expect((typeof(open_duration_value) == TYPE_FLOAT or typeof(open_duration_value) == TYPE_INT) and float(open_duration_value) > 0.0, failures, "Stage3MechanismGate should export a nonzero open_duration.")
	_expect(gate.get("light_paths") is Array, failures, "Stage3MechanismGate should export light_paths for solved/warning feedback.")
	var shape := gate.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var rect_shape := shape.shape as RectangleShape2D if shape != null else null
	_expect(rect_shape != null and rect_shape.size.y >= 280.0, failures, "Stage3MechanismGate should be a tall route-blocking gate, not a short cabinet players can jump over.")

	gate.call("open")
	await process_frame
	var panel_group := gate.get_node_or_null("PanelGroup") as Node2D
	_expect(panel_group != null and panel_group.position != Vector2.ZERO, failures, "Stage3 mechanism gate panels should visibly move when opened instead of disappearing.")

	gate.queue_free()


func _test_mechanism_button_visual_feedback(failures: Array[String]) -> void:
	var source := _read_text("res://scripts/csharp/StageOrgan/Interactables/MechanismButton2D.cs")
	_expect(source.contains("pressed_offset") and source.contains("press_duration"), failures, "MechanismButton2D should expose press motion tuning.")
	_expect(source.contains("set_latched") and source.contains("flash_error"), failures, "MechanismButton2D should expose latched and error visual feedback methods.")

	var packed := load("res://scenes/StageOrgan/Interactables/mechanism_button_2d.tscn") as PackedScene
	_expect(packed != null, failures, "MechanismButton2D scene should load.")
	if packed == null:
		return

	var button := packed.instantiate() as MechanismButton2D
	root.add_child(button)
	await process_frame

	for path in [
		"Visual/Base",
		"Visual/Plate",
		"Visual/StatusLight",
		"Visual/HazardChevronLeft",
		"Visual/HazardChevronRight",
	]:
		_expect(button.get_node_or_null(path) != null, failures, "MechanismButton2D should expose authored pressure-plate visual part: %s." % path)
	_expect(button.get_node_or_null("Visual/CableGlow") == null, failures, "MechanismButton2D should not restore the removed CableGlow visual; the authored button shell owns readability.")

	var plate := button.get_node_or_null("Visual/Plate") as Node2D
	var shape := button.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var rect_shape := shape.shape as RectangleShape2D if shape != null else null
	_expect(rect_shape != null and rect_shape.size.x >= 96.0 and rect_shape.size.y >= 32.0, failures, "MechanismButton2D should have a generous foot trigger area so stage buttons can be stepped on reliably.")
	var normal_y := plate.position.y if plate != null else 0.0
	var body := CharacterBody2D.new()
	body.add_to_group("player")
	root.add_child(body)
	button.call("_on_body_entered", body)
	await process_frame
	_expect(plate != null and plate.position.y > normal_y, failures, "MechanismButton2D plate should depress when pressed.")
	var status_light := button.get_node_or_null("Visual/StatusLight") as Polygon2D
	if button.has_method("set_latched"):
		button.call("set_latched", true)
		await process_frame
	_expect(button.has_method("set_latched") and status_light != null and status_light.color.g > status_light.color.r, failures, "Latched MechanismButton2D should switch its light toward cyan/green success.")
	if button.has_method("flash_error"):
		button.call("flash_error")
		await process_frame
	_expect(button.has_method("flash_error") and status_light != null and status_light.color.r > status_light.color.g, failures, "MechanismButton2D.flash_error should show a red failure light.")

	body.queue_free()
	button.queue_free()


func _test_window_align_target(failures: Array[String]) -> void:
	var target := WindowAlignTarget.new()
	var aligned_count := [0]
	target.target_rect = Rect2i(Vector2i(100, 100), Vector2i(1280, 720))
	target.position_tolerance = 10
	target.size_tolerance = 10
	target.stable_alignment_seconds = 0.0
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


func _test_alignment_zone_visual_contract(failures: Array[String]) -> void:
	var source := _read_text("res://scripts/csharp/CoreOrgan/Window/WindowAlignmentZone.cs")
	_expect(source.contains("corner_length") and source.contains("scanline_spacing"), failures, "WindowAlignmentZone should expose surveillance-frame corner and scanline tuning.")
	_expect(source.contains("DrawLine") and source.contains("scan"), failures, "WindowAlignmentZone should draw monitor-style corner/scan graphics, not only one debug rectangle.")

	var zone := WindowAlignmentZone.new()
	root.add_child(zone)
	await process_frame
	zone.configure(Rect2i(Vector2i(16, 24), Vector2i(320, 180)), {})
	var corner_length_value: Variant = zone.get("corner_length")
	var scanline_spacing_value: Variant = zone.get("scanline_spacing")
	_expect((typeof(corner_length_value) == TYPE_FLOAT or typeof(corner_length_value) == TYPE_INT) and float(corner_length_value) > 0.0, failures, "WindowAlignmentZone corner_length should default to a visible bracket length.")
	_expect((typeof(scanline_spacing_value) == TYPE_FLOAT or typeof(scanline_spacing_value) == TYPE_INT) and float(scanline_spacing_value) > 0.0, failures, "WindowAlignmentZone scanline_spacing should default to visible scanlines.")
	zone.queue_free()


func _test_window_calculator_edges(failures: Array[String]) -> void:
	for existing in get_nodes_in_group("window_bounds_manager"):
		existing.remove_from_group("window_bounds_manager")

	var manager := WindowBoundsManager.new()
	var calculator := WindowCalculator.new()
	var input_changed_count := [0]
	manager.animation_duration = 0.0
	calculator.required_combination = [&"B", &"C", &"E"]
	calculator.input_changed.connect(func(edges: Dictionary, pressed_buttons: Array) -> void:
		input_changed_count[0] += 1
	)
	root.add_child(manager)
	root.add_child(calculator)
	await process_frame
	manager.capture_base_window(Vector2i(100, 100), Vector2i(640, 360))
	var base_rect := manager.get_target_rect()

	calculator.press_button(&"A")
	_expect(input_changed_count[0] == 1, failures, "WindowCalculator should emit input_changed after the first button so scene readouts can update immediately.")
	calculator.press_button(&"D")
	calculator.press_button(&"E")
	var wrong_rect := manager.get_target_rect()
	_expect(wrong_rect != base_rect, failures, "Wrong WindowCalculator submissions should still preview their accumulated temporary window edges.")
	_expect(wrong_rect.size == Vector2i(base_rect.size.x + 320, base_rect.size.y + 80), failures, "Wrong A+D+E calculation should preview its actual edge result until the next calculation starts.")
	_expect(calculator.has_uncommitted_preview(), failures, "Wrong WindowCalculator preview should remain pending so death/next calculation can restore it.")
	calculator.press_button(&"B")
	_expect(manager.get_target_rect() == base_rect, failures, "Starting the next WindowCalculator input should first restore the previous wrong preview.")
	_expect(input_changed_count[0] >= 4, failures, "WindowCalculator should emit input_changed when a new attempt starts after restoring a wrong preview.")
	var after_restart_edges := calculator.get_current_edges()
	_expect(int(after_restart_edges.get("top", 0)) == 80 and int(after_restart_edges.get("bottom", 0)) == 0, failures, "After restoring a wrong preview, the new button press should become the first input of the next calculation.")
	calculator.press_button(&"C")
	calculator.press_button(&"E")
	var edges := calculator.get_current_edges()
	_expect(int(edges.get("left", 0)) == 0 and int(edges.get("right", 0)) == 0 and int(edges.get("top", 0)) == 120 and int(edges.get("bottom", 0)) == 120, failures, "WindowCalculator should accumulate B+C+E as a pure +240px height expansion.")
	_expect(calculator.submit_combination(), failures, "WindowCalculator should accept the authored B+C+E combination.")
	var applied_rect := manager.get_target_rect()
	_expect(applied_rect != base_rect, failures, "Correct calculation should begin a temporary window edge effect. base=%s applied=%s" % [base_rect, applied_rect])
	_expect(applied_rect.size == Vector2i(base_rect.size.x, base_rect.size.y + 240), failures, "Correct B+C+E calculation should preview a taller same-width window.")
	calculator.press_button(&"A")
	_expect(manager.get_target_rect() == applied_rect, failures, "WindowCalculator should ignore extra button presses while a correct preview is awaiting alignment.")
	calculator.expire_current_effect()
	_expect(manager.get_target_rect() == base_rect, failures, "Calculator timeout/expiry should restore the temporary window edge effect.")

	calculator.press_button(&"B")
	calculator.press_button(&"C")
	calculator.press_button(&"E")
	_expect(calculator.submit_combination(), failures, "WindowCalculator should accept B+C+E before committing permanently.")
	_expect(calculator.call("commit_current_edges_permanent"), failures, "WindowCalculator should expose a permanent commit after alignment succeeds.")
	var committed_rect := manager.get_target_rect()
	_expect(committed_rect != base_rect, failures, "Calculator permanent commit should keep the successful window adjustment.")
	calculator.expire_current_effect()
	_expect(manager.get_target_rect() == committed_rect, failures, "Calculator expiry should not undo a committed permanent effect.")

	calculator.press_button(&"A")
	_expect(manager.get_target_rect() == committed_rect, failures, "Committed WindowCalculator should ignore later button presses instead of resetting the permanent result.")

	manager.queue_free()
	calculator.queue_free()


func _test_window_bounds_manager_clears_transient_edges_on_level_change(failures: Array[String]) -> void:
	for existing in get_nodes_in_group("window_bounds_manager"):
		existing.remove_from_group("window_bounds_manager")

	var manager := WindowBoundsManager.new()
	manager.animation_duration = 0.0
	root.add_child(manager)
	await process_frame
	manager.set_level_id(9099)
	manager.capture_base_window(Vector2i(100, 100), Vector2i(640, 360))
	var base_rect := manager.get_target_rect()
	manager.begin_temporary_edges({"left": 40, "top": 40, "right": 40, "bottom": 40}, 77)
	_expect(manager.get_target_rect() != base_rect, failures, "Temporary window edge should affect the current level before transition.")
	manager.set_level_id(99)
	_expect(manager.get_target_rect() == base_rect, failures, "WindowBoundsManager should clear temporary/timed edge effects when the level id changes.")

	manager.queue_free()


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


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
