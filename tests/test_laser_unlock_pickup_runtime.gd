extends SceneTree

const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const PLAYER_SOURCE := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const PICKUP_SCENE := "res://scenes/StageOrgan/Interactables/laser_unlock_pickup.tscn"
const PICKUP_SCRIPT := "res://scripts/csharp/StageOrgan/Interactables/LaserUnlockPickup.cs"
const AUDIO_CUES_SOURCE := "res://scripts/csharp/CoreOrgan/Audio/AudioCues.cs"
const STAGE2_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage2.dialogue"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_player_laser_unlock_persistence(failures)
	await _test_pickup_unlocks_player_laser(failures)
	await _test_pickup_hides_when_laser_is_already_unlocked(failures)
	await process_frame

	if failures.is_empty():
		print("LASER_UNLOCK_PICKUP_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(PICKUP_SCENE), failures, "Laser unlock pickup scene should exist.")
	_expect(ResourceLoader.exists(PICKUP_SCRIPT), failures, "Laser unlock pickup script should exist.")

	var player_source := _read_text(PLAYER_SOURCE)
	_expect(player_source.contains("can_laser"), failures, "PlayerComponent should expose a can_laser gate.")
	_expect(player_source.contains("unlock_laser"), failures, "PlayerComponent should expose unlock_laser().")
	_expect(player_source.contains("is_laser_unlocked"), failures, "PlayerComponent should expose is_laser_unlocked().")
	_expect(player_source.contains("laser_unlocked"), failures, "PlayerComponent should persist the laser_unlocked flag.")

	var pickup_source := _read_text(PICKUP_SCRIPT)
	_expect(pickup_source.contains("AudioCue.LaserUnlock"), failures, "Laser unlock pickup should play the laser unlock cue.")
	_expect(pickup_source.contains("unlock_laser"), failures, "Laser unlock pickup should call unlock_laser on the player.")
	_expect(pickup_source.contains("IsLaserAlreadyUnlocked"), failures, "Laser unlock pickup should remove itself when laser_unlocked was already saved.")
	_expect(not ResourceLoader.exists("res://scenes/StageOrgan/Interactables/laser_unlock_pickup.gd"), failures, "Laser unlock pickup should use the C# script directly, not the old GDScript global class.")

	var audio_source := _read_text(AUDIO_CUES_SOURCE)
	_expect(audio_source.contains("LaserUnlock"), failures, "AudioCues should include the laser unlock cue.")

	var dialogue_source := _read_text(STAGE2_DIALOGUE)
	_expect(dialogue_source.contains("~ stage2_t02_laser_memory"), failures, "Stage2 dialogue should expose the laser memory title used by the pickup event.")


func _test_player_laser_unlock_persistence(failures: Array[String]) -> void:
	_reset_laser_unlock_flag()
	var player := await _instantiate_player(failures)
	if player == null:
		return
	_expect(player.has_method("is_laser_unlocked"), failures, "Player should expose is_laser_unlocked at runtime.")
	_expect(not bool(player.call("is_laser_unlocked")), failures, "Player laser should start locked when PlayerModule custom flag is absent.")

	player.call("unlock_laser")
	_expect(bool(player.call("is_laser_unlocked")), failures, "unlock_laser should enable player laser immediately.")
	_expect(bool(PlayerModule.instance.custom.get("laser_unlocked", false)), failures, "unlock_laser should persist PlayerModule.custom.laser_unlocked.")
	player.queue_free()


func _test_pickup_unlocks_player_laser(failures: Array[String]) -> void:
	_reset_laser_unlock_flag()
	var player := await _instantiate_player(failures)
	var pickup_packed := load(PICKUP_SCENE) as PackedScene
	_expect(pickup_packed != null, failures, "Laser unlock pickup scene should load.")
	if player == null or pickup_packed == null:
		return

	var pickup := pickup_packed.instantiate()
	root.add_child(pickup)
	await process_frame

	pickup.call("_on_body_entered", player)
	pickup.call("_collect")
	_expect(bool(player.call("is_laser_unlocked")), failures, "Collecting the laser unlock pickup should unlock the player's laser.")
	_expect(bool(PlayerModule.instance.custom.get("laser_unlocked", false)), failures, "Collecting the pickup should persist the laser unlock flag.")
	_expect(pickup.is_queued_for_deletion(), failures, "Laser unlock pickup should remove itself after collection.")

	player.queue_free()
	pickup.queue_free()


func _test_pickup_hides_when_laser_is_already_unlocked(failures: Array[String]) -> void:
	_reset_laser_unlock_flag()
	PlayerModule.instance.custom["laser_unlocked"] = true
	var pickup_packed := load(PICKUP_SCENE) as PackedScene
	_expect(pickup_packed != null, failures, "Laser unlock pickup scene should load for persistence test.")
	if pickup_packed == null:
		return

	var pickup := pickup_packed.instantiate()
	root.add_child(pickup)
	await process_frame

	_expect(not is_instance_valid(pickup) or pickup.is_queued_for_deletion(), failures, "Laser unlock pickup should not reappear after the laser ability was saved.")
	if is_instance_valid(pickup):
		pickup.queue_free()


func _instantiate_player(failures: Array[String]) -> Node:
	var player_packed := load(PLAYER_SCENE) as PackedScene
	_expect(player_packed != null, failures, "Player scene should load.")
	if player_packed == null:
		return null
	var player := player_packed.instantiate()
	root.add_child(player)
	await process_frame
	return player


func _reset_laser_unlock_flag() -> void:
	if PlayerModule.instance == null:
		PlayerModule.new()
	PlayerModule.instance.custom.clear()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
