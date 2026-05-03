extends SceneTree

const PLATFORM_SCENE := "res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.tscn"
const PLATFORM_SCRIPT := "res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.gd"
const SPAWNER_SCENE := "res://scenes/Game/Stage/phase3_chase_platform_spawner.tscn"
const SPAWNER_SCRIPT := "res://scenes/Game/Stage/phase3_chase_platform_spawner.gd"
const LASER_SCENE := "res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_platform_stasis_from_laser(failures)
	await _test_spawner_recycles_platforms_upward(failures)
	await process_frame

	if failures.is_empty():
		print("PHASE3_CHASE_PLATFORM_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(PLATFORM_SCENE), failures, "Boss chase eye platform scene should exist.")
	_expect(ResourceLoader.exists(PLATFORM_SCRIPT), failures, "Boss chase eye platform script should exist.")
	_expect(ResourceLoader.exists(SPAWNER_SCENE), failures, "Phase3 chase platform spawner scene should exist.")
	_expect(ResourceLoader.exists(SPAWNER_SCRIPT), failures, "Phase3 chase platform spawner script should exist.")

	var platform_source := _read_text(PLATFORM_SCRIPT)
	var spawner_source := _read_text(SPAWNER_SCRIPT)
	_expect(not platform_source.contains("EyeTeleportPoint"), failures, "Boss chase platform must not depend on EyeTeleportPoint.")
	_expect(not spawner_source.contains("EyeTeleportPoint"), failures, "Phase3 spawner must not depend on EyeTeleportPoint.")
	_expect(spawner_source.contains("arena_x_min"), failures, "Phase3 spawner should constrain platforms to arena x range.")
	_expect(spawner_source.contains("recycle_below_y"), failures, "Phase3 spawner should recycle platforms after they fall below the view.")


func _test_platform_stasis_from_laser(failures: Array[String]) -> void:
	var packed := load(PLATFORM_SCENE) as PackedScene
	_expect(packed != null, failures, "Boss chase eye platform scene should load.")
	if packed == null:
		return
	var platform := packed.instantiate()
	root.add_child(platform)
	var laser := _make_player_laser(failures)
	await process_frame

	_expect(platform.has_method("receive_hit"), failures, "Boss chase eye platform should accept laser hits.")
	_expect(platform.has_method("is_in_stasis"), failures, "Boss chase eye platform should expose is_in_stasis().")
	platform.call("receive_hit", laser)
	_expect(bool(platform.call("is_in_stasis")), failures, "Player laser should put the chase platform into stasis.")
	platform.queue_free()
	laser.queue_free()


func _test_spawner_recycles_platforms_upward(failures: Array[String]) -> void:
	var packed := load(SPAWNER_SCENE) as PackedScene
	_expect(packed != null, failures, "Phase3 chase platform spawner scene should load.")
	if packed == null:
		return
	var spawner := packed.instantiate()
	spawner.set("arena_x_min", 100.0)
	spawner.set("arena_x_max", 900.0)
	spawner.set("spawn_top_y", -420.0)
	spawner.set("spawn_step_y", 96.0)
	spawner.set("recycle_below_y", 760.0)
	spawner.set("pool_size", 4)
	root.add_child(spawner)
	await process_frame

	spawner.call("activate")
	var platforms: Array = spawner.call("get_active_platforms")
	_expect(platforms.size() == 4, failures, "Phase3 spawner should create its configured platform pool on activation.")
	for platform in platforms:
		_expect(platform.global_position.x >= 100.0 and platform.global_position.x <= 900.0, failures, "Spawned chase platform should stay inside arena x range.")
		platform.global_position.y = 900.0
		spawner.call("_recycle_platform", platform)
		_expect(platform.global_position.y <= -420.0, failures, "Recycled chase platform should move back above the chase area.")

	spawner.queue_free()


func _make_player_laser(failures: Array[String]) -> Area2D:
	var packed := load(LASER_SCENE) as PackedScene
	_expect(packed != null, failures, "Laser scene should load.")
	if packed == null:
		return null
	var laser := packed.instantiate() as Area2D
	root.add_child(laser)
	laser.set("team", &"player")
	return laser


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
