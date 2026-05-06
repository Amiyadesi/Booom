extends SceneTree

const POOL_SCRIPT := "res://addons/sound_manager/abstract_audio_player_pool.gd"
const EFFECTS_SCRIPT := "res://addons/sound_manager/sound_effects.gd"


func _init() -> void:
	var failures: Array[String] = []
	await _test_pool_prunes_freed_players(failures)
	_test_effects_play_guards_missing_player(failures)

	if failures.is_empty():
		print("SOUND_MANAGER_POOL_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_pool_prunes_freed_players(failures: Array[String]) -> void:
	var pool_script := load(POOL_SCRIPT)
	_expect(pool_script != null, failures, "Abstract audio player pool script should load.")
	if pool_script == null:
		return

	var pool = pool_script.new(PackedStringArray(), 1)
	root.add_child(pool)
	await process_frame

	var player: AudioStreamPlayer = pool.call("get_available_player")
	_expect(player != null and is_instance_valid(player), failures, "Audio pool should allocate an initial player.")
	if player != null:
		player.queue_free()
	await process_frame

	var recovered: AudioStreamPlayer = pool.call("get_available_player")
	_expect(recovered != null and is_instance_valid(recovered), failures, "Audio pool should prune freed players and allocate a valid replacement.")
	pool.queue_free()
	await process_frame


func _test_effects_play_guards_missing_player(failures: Array[String]) -> void:
	var source := _read_text(EFFECTS_SCRIPT)
	_expect(source.contains("if player == null"), failures, "Sound effects play() should guard a missing player instead of calling methods on Nil.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
