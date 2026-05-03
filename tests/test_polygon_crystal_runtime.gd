extends SceneTree

const CRYSTAL_SCENE := "res://scenes/StageOrgan/Obstacles/polygon_crystal.tscn"
const CRYSTAL_SCRIPT := "res://scenes/StageOrgan/Obstacles/polygon_crystal.gd"
const LASER_SCENE := "res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn"
const HITBOX_SCRIPT := "res://scripts/csharp/ComponentOrgan/Combat/Hitbox2D.cs"

const VISIBILITY_NONE := 0
const VISIBILITY_PARTIAL := 1
const VISIBILITY_FULL := 2


func _init() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_visibility_gate_for_melee(failures)
	await _test_laser_requires_sustained_partial_visibility(failures)
	await process_frame

	if failures.is_empty():
		print("POLYGON_CRYSTAL_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(CRYSTAL_SCENE), failures, "Polygon crystal scene should exist.")
	_expect(ResourceLoader.exists(CRYSTAL_SCRIPT), failures, "Polygon crystal script should exist.")
	var source := _read_text(CRYSTAL_SCRIPT)
	_expect(source.contains("MainViewportVisibility2D"), failures, "Polygon crystal should use MainViewportVisibility2D.")
	_expect(source.contains("laser_break_seconds"), failures, "Polygon crystal should expose laser_break_seconds.")
	_expect(source.contains("PARTIAL"), failures, "Polygon crystal should only break while partially visible.")


func _test_visibility_gate_for_melee(failures: Array[String]) -> void:
	var full_crystal := await _instantiate_crystal(failures)
	var melee := _make_melee_hitbox()
	root.add_child(melee)
	await process_frame

	if full_crystal != null:
		full_crystal.call("force_visibility_state_for_test", VISIBILITY_FULL)
		_expect(not bool(full_crystal.call("receive_hit", melee)), failures, "Crystal should reject melee while fully visible.")
		_expect(not bool(full_crystal.call("is_destroyed")), failures, "Crystal should remain intact while fully visible.")
		full_crystal.queue_free()

	var partial_crystal := await _instantiate_crystal(failures)
	if partial_crystal != null:
		partial_crystal.call("force_visibility_state_for_test", VISIBILITY_PARTIAL)
		_expect(bool(partial_crystal.call("receive_hit", melee)), failures, "Crystal should accept melee while partially visible.")
		_expect(bool(partial_crystal.call("is_destroyed")), failures, "Crystal should break immediately from melee while partially visible.")
		partial_crystal.queue_free()

	melee.queue_free()


func _test_laser_requires_sustained_partial_visibility(failures: Array[String]) -> void:
	var crystal := await _instantiate_crystal(failures)
	var laser := _make_player_laser(failures)
	if crystal == null or laser == null:
		return

	crystal.call("force_visibility_state_for_test", VISIBILITY_NONE)
	for i in range(10):
		crystal.call("receive_hit", laser)
		crystal.call("_process", 0.1)
	_expect(not bool(crystal.call("is_destroyed")), failures, "Crystal should ignore sustained laser while outside the viewport.")

	crystal.call("force_visibility_state_for_test", VISIBILITY_PARTIAL)
	for i in range(14):
		crystal.call("receive_hit", laser)
		crystal.call("_process", 0.1)
	_expect(not bool(crystal.call("is_destroyed")), failures, "Crystal should not break before 1.5 seconds of sustained partial laser exposure.")

	crystal.call("receive_hit", laser)
	crystal.call("_process", 0.12)
	_expect(bool(crystal.call("is_destroyed")), failures, "Crystal should break after sustained partial laser exposure reaches 1.5 seconds.")

	crystal.queue_free()
	laser.queue_free()


func _instantiate_crystal(failures: Array[String]) -> Node:
	var packed := load(CRYSTAL_SCENE) as PackedScene
	_expect(packed != null, failures, "Polygon crystal scene should load.")
	if packed == null:
		return null
	var crystal := packed.instantiate()
	root.add_child(crystal)
	await process_frame
	return crystal


func _make_melee_hitbox() -> Area2D:
	var hitbox := Area2D.new()
	hitbox.set_script(load(HITBOX_SCRIPT))
	hitbox.set("damage", 1)
	return hitbox


func _make_player_laser(failures: Array[String]) -> Area2D:
	var packed := load(LASER_SCENE) as PackedScene
	_expect(packed != null, failures, "Laser scene should load.")
	if packed == null:
		return null
	var laser := packed.instantiate() as Area2D
	root.add_child(laser)
	laser.set("team", &"player")
	laser.set("damage", 1)
	return laser


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
