extends SceneTree

const PLATFORM_SCENE := "res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.tscn"
const PLATFORM_SCRIPT := "res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.gd"
const SPAWNER_SCENE := "res://scenes/Game/Stage/phase3_chase_platform_spawner.tscn"
const SPAWNER_SCRIPT := "res://scenes/Game/Stage/phase3_chase_platform_spawner.gd"
const LASER_SCENE := "res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_platform_requests_teleport_from_laser(failures)
	await _test_spawner_recycles_platforms_upward(failures)
	await _test_spawner_recycles_platforms_horizontally(failures)
	await _test_spawner_recycles_platform_on_laser(failures)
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
	_expect(spawner_source.contains("HORIZONTAL_CHASE") and spawner_source.contains("spawn_right_x") and spawner_source.contains("recycle_left_x"), failures, "Phase3 spawner should recycle horizontal platforms from viewport right to viewport left.")
	_expect(spawner_source.contains("reset_all_platforms"), failures, "Phase3 spawner should expose a pool reset for pseudo-infinite chase loops.")
	_expect(platform_source.contains("HORIZONTAL_LEFT") and platform_source.contains("drift_right_speed"), failures, "Boss chase platform should support leftward drift for the redesigned Phase3.")
	_expect(platform_source.contains("laser_teleport_requested") and not platform_source.contains("is_in_stasis"), failures, "Boss chase eye platform should request teleport on laser hit and not keep the old stasis/fix behavior.")
	_expect(spawner_source.contains("_on_platform_laser_teleport_requested") and spawner_source.contains("_recycle_platform(platform)"), failures, "Phase3 spawner should recycle a chase eye platform when its laser teleport signal fires.")


func _test_platform_requests_teleport_from_laser(failures: Array[String]) -> void:
	var packed := load(PLATFORM_SCENE) as PackedScene
	_expect(packed != null, failures, "Boss chase eye platform scene should load.")
	if packed == null:
		return
	var platform := packed.instantiate()
	root.add_child(platform)
	var laser := _make_player_laser(failures)
	await process_frame

	_expect(platform.has_method("receive_hit"), failures, "Boss chase eye platform should accept laser hits.")
	_expect(platform.has_signal("laser_teleport_requested"), failures, "Boss chase eye platform should emit a teleport request when hit by player laser.")
	var requested := [false]
	platform.connect("laser_teleport_requested", func(_platform): requested[0] = true)
	platform.call("receive_hit", laser)
	_expect(requested[0], failures, "Player laser should request a chase platform teleport instead of fixing the platform in place.")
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


func _test_spawner_recycles_platform_on_laser(failures: Array[String]) -> void:
	var packed := load(SPAWNER_SCENE) as PackedScene
	_expect(packed != null, failures, "Phase3 chase platform spawner scene should load for laser teleport.")
	if packed == null:
		return
	var spawner := packed.instantiate()
	spawner.set("motion_mode", 1)
	spawner.set("spawn_right_x", 320.0)
	spawner.set("spawn_step_x", 96.0)
	spawner.set("recycle_left_x", -260.0)
	spawner.set("pool_size", 2)
	root.add_child(spawner)
	await process_frame

	spawner.call("activate")
	var platforms: Array = spawner.call("get_active_platforms")
	_expect(platforms.size() == 2, failures, "Laser teleport runtime should have active chase platforms.")
	if platforms.size() > 0:
		var platform = platforms[0]
		platform.global_position = Vector2(320.0, 260.0)
		var laser := _make_player_laser(failures)
		await process_frame
		platform.call("receive_hit", laser)
		_expect(platform.global_position.x >= 320.0, failures, "Laser hit should force the chase platform to recycle back to the right-side spawn point.")
		laser.queue_free()

	spawner.queue_free()


func _test_spawner_recycles_platforms_horizontally(failures: Array[String]) -> void:
	var packed := load(SPAWNER_SCENE) as PackedScene
	_expect(packed != null, failures, "Phase3 chase platform spawner scene should load for horizontal mode.")
	if packed == null:
		return
	var spawner := packed.instantiate()
	spawner.set("motion_mode", 1)
	spawner.set("spawn_right_x", 320.0)
	spawner.set("spawn_step_x", 96.0)
	spawner.set("recycle_left_x", -260.0)
	spawner.set("spawn_y_min", 180.0)
	spawner.set("spawn_y_max", 420.0)
	spawner.set("pool_size", 4)
	root.add_child(spawner)
	await process_frame

	spawner.call("activate")
	var platforms: Array = spawner.call("get_active_platforms")
	_expect(platforms.size() == 4, failures, "Horizontal Phase3 spawner should create its configured platform pool on activation.")
	for platform in platforms:
		_expect(platform.global_position.x >= 320.0, failures, "Horizontal chase platforms should recycle in from the right side.")
		_expect(platform.global_position.y >= 180.0 and platform.global_position.y <= 420.0, failures, "Horizontal chase platforms should spawn within the configured y band.")
		_expect(int(platform.get("motion_mode")) == 2, failures, "Horizontal spawner should put platforms into HORIZONTAL_LEFT motion.")
		platform.global_position.x = -900.0
		spawner.call("_recycle_platform", platform)
		_expect(platform.global_position.x >= 320.0, failures, "Horizontally recycled platform should move back to the right side.")

	spawner.call("reset_all_platforms")
	for platform in platforms:
		_expect(platform.global_position.x >= 320.0, failures, "reset_all_platforms should refresh the whole pool back to right-side spawn points.")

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
