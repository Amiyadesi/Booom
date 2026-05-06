extends SceneTree

const PLAYER_SOURCE := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const OBSERVATION_SHADER := "res://reousrces/shader/circle_progress.gdshader"
const DISSOLVE_SHADER := "res://assets/shader/player_dissolve.gdshader"
const VIGNETTE_SHADER := "res://assets/shader/window_vignette.gdshader"
const GAME_SOURCE := "res://scripts/csharp/Game/Game.cs"
const GAME_SCENE := "res://scenes/Game/Game.tscn"
const EYE_PLATFORM_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/EyeTeleportPlatform.cs"
const EYE_PLATFORM_SCENE := "res://scenes/StageOrgan/Interactables/eye_teleport_platform.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_observation_ball_contract(failures)
	_test_player_dissolve_and_projection_contract(failures)
	_test_vignette_contract(failures)
	_test_eye_platform_light_contract(failures)

	if failures.is_empty():
		print("VISUAL_POLISH_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_observation_ball_contract(failures: Array[String]) -> void:
	var shader := _read_text(OBSERVATION_SHADER)
	_expect(shader.contains("danger_color"), failures, "Observation ball shader should expose a danger color.")
	_expect(shader.contains("smoothstep(0.1, 0.4, progress)"), failures, "Observation ball shader should fade into danger color below 30%.")
	_expect(shader.contains("mix(liquid_color.rgb, danger_color.rgb"), failures, "Observation ball shader should mix normal liquid with danger red.")

	var source := _read_text(PLAYER_SOURCE)
	_expect(source.contains("UpdateObservationPulse"), failures, "PlayerComponent should pulse the observation ball at low values.")
	_expect(not source.contains("UpdateObservationWarningFrame"), failures, "Low observation warnings should stay on the observation ball instead of a full-screen frame.")

	var scene := _read_text(PLAYER_SCENE)
	_expect(not scene.contains("[node name=\"ObservationWarningFrame\""), failures, "Player scene should not keep a full-screen red ObservationWarningFrame.")


func _test_player_dissolve_and_projection_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(DISSOLVE_SHADER), failures, "Player dissolve shader should exist.")
	var shader := _read_text(DISSOLVE_SHADER)
	_expect(shader.contains("dissolve_amount") and shader.contains("noise_texture"), failures, "Player dissolve shader should use a noise-driven dissolve amount.")

	var source := _read_text(PLAYER_SOURCE)
	_expect(source.contains("UpdateObservationDissolve"), failures, "PlayerComponent should drive low-observation dissolve feedback.")
	_expect(source.contains("DissolveOverlay"), failures, "PlayerComponent should use an overlay so base sprite feedback remains intact.")
	_expect(source.contains("UpdateOffscreenProjectionStyle"), failures, "PlayerComponent should recolor offscreen projection chrome from observation value.")

	var scene := _read_text(PLAYER_SCENE)
	_expect(scene.contains("[node name=\"DissolveOverlay\""), failures, "Player scene should include a dissolve overlay sprite.")
	_expect(scene.contains("[node name=\"TrackingLabel\""), failures, "Offscreen projection should include a TRACKING label.")
	_expect(scene.contains("[node name=\"ProjectionBorder\""), failures, "Offscreen projection should include a border chrome node.")


func _test_vignette_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(VIGNETTE_SHADER), failures, "Window vignette shader should exist.")
	var shader := _read_text(VIGNETTE_SHADER)
	_expect(shader.contains("uniform float strength") and shader.contains("vignette_color"), failures, "Window vignette shader should expose strength and color.")

	var source := _read_text(GAME_SOURCE)
	_expect(source.contains("set_window_vignette_strength"), failures, "Game should expose a vignette strength setter for squeeze/final-boss pressure.")
	_expect(source.contains("PulseWindowVignette"), failures, "Game should expose a tween helper for pressure spikes.")

	var scene := _read_text(GAME_SCENE)
	_expect(scene.contains("[node name=\"WindowVignette\""), failures, "Game scene should include a dedicated WindowVignette overlay.")


func _test_eye_platform_light_contract(failures: Array[String]) -> void:
	var source := _read_text(EYE_PLATFORM_SOURCE)
	_expect(source.contains("PlatformLight"), failures, "EyeTeleportPlatform should control an authored PlatformLight node.")
	_expect(source.contains("SpikePlatformLight"), failures, "EyeTeleportPlatform should spike light energy during teleport.")
	_expect(source.contains("AudioCue.EyePlatformTeleport"), failures, "EyeTeleportPlatform should play the teleport cue.")

	var scene := _read_text(EYE_PLATFORM_SCENE)
	_expect(scene.contains("[node name=\"PlatformLight\""), failures, "EyeTeleportPlatform scene should include a PlatformLight child.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
