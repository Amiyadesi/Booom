extends SceneTree

const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const PLAYER_MOVEMENT_PARTICLES_SCRIPT := "res://scripts/csharp/VfxOrgan/PlayerMovementParticles2D.cs"
const PLAYER_MOVEMENT_PARTICLES_SCENE := "res://scenes/VfxOrgan/player_movement_particles_2d.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_resources_exist_and_load(failures)
	_test_player_scene_wiring(failures)
	_test_script_contract(failures)

	if failures.is_empty():
		print("PLAYER_MOVEMENT_PARTICLES_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_resources_exist_and_load(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(PLAYER_MOVEMENT_PARTICLES_SCRIPT), failures, "PlayerMovementParticles2D C# script should exist.")
	_expect(ResourceLoader.exists(PLAYER_MOVEMENT_PARTICLES_SCENE), failures, "Player movement particle scene should exist.")
	_expect(ResourceLoader.exists(PLAYER_MOVEMENT_PARTICLES_SCRIPT) and load(PLAYER_MOVEMENT_PARTICLES_SCRIPT) != null, failures, "PlayerMovementParticles2D script should load.")
	_expect(ResourceLoader.exists(PLAYER_MOVEMENT_PARTICLES_SCENE) and load(PLAYER_MOVEMENT_PARTICLES_SCENE) != null, failures, "Player movement particle scene should load.")


func _test_player_scene_wiring(failures: Array[String]) -> void:
	var source := _read_text(PLAYER_SCENE)
	_expect(source.contains("player_movement_particles_2d.tscn"), failures, "Player scene should instance the fixed movement particle scene.")
	_expect(source.contains("MovementParticles"), failures, "Player scene should expose a named MovementParticles node.")


func _test_script_contract(failures: Array[String]) -> void:
	var source := _read_text(PLAYER_MOVEMENT_PARTICLES_SCRIPT)
	_expect(source.contains("partial class PlayerMovementParticles2D"), failures, "PlayerMovementParticles2D should be a C# Godot class.")
	_expect(source.contains("CharacterBody2D"), failures, "PlayerMovementParticles2D should read the parent CharacterBody2D.")
	_expect(source.contains("IsOnFloor()"), failures, "Movement particles should only emit when the player is grounded.")
	_expect(source.contains("Velocity"), failures, "Movement particles should react to player velocity.")
	_expect(source.contains("Emitting"), failures, "Movement particles should toggle GPUParticles2D.Emitting.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
