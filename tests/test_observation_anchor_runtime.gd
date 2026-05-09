extends SceneTree

const OBSERVATION_ANCHOR_SCENE := "res://scenes/StageOrgan/Interactables/observation_anchor.tscn"
const PROJECTED_FIELD_SCENE := "res://scenes/StageOrgan/Interactables/projected_observation_field.tscn"
const BLIND_ZONE_SCENE := "res://scenes/StageOrgan/Obstacles/observation_blind_zone.tscn"
const EYE_STATE_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/EyeObservedState.cs"
const ANCHOR_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/ObservationAnchor.cs"
const FIELD_SOURCE := "res://scripts/csharp/StageOrgan/Interactables/ProjectedObservationField.cs"
const PLAYER_SOURCE := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const PROJECT_FILE := "res://project.godot"
const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE4_SCENE := "res://scenes/Game/Stage/stage4.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_anchor_accepts_player_laser_only(failures)
	await _test_projected_field_applies_and_expires(failures)
	_test_blind_zone_observation_priority(failures)
	await process_frame

	if failures.is_empty():
		print("OBSERVATION_ANCHOR_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(OBSERVATION_ANCHOR_SCENE), failures, "ObservationAnchor scene should exist.")
	_expect(ResourceLoader.exists(PROJECTED_FIELD_SCENE), failures, "ProjectedObservationField scene should exist.")
	_expect(ResourceLoader.exists(BLIND_ZONE_SCENE), failures, "ObservationBlindZone scene should exist.")

	var eye_source := _read_text(EYE_STATE_SOURCE)
	_expect(eye_source.contains("set_projected_observation_source") and eye_source.contains("set_blind_observation_source"), failures, "EyeObservedState should expose projected and blind observation source contracts.")
	_expect(eye_source.contains("_projectedObservationSources") and eye_source.contains("_blindObservationSources"), failures, "EyeObservedState should track projected and environmental blind observation as source sets.")

	var anchor_source := _read_text(ANCHOR_SOURCE)
	_expect(anchor_source.contains("PLAYER_TEAM") and anchor_source.contains("BOSS_TEAM") == false, failures, "ObservationAnchor should key acceptance on player laser team, not boss-specific branching.")
	_expect(anchor_source.contains("ProjectedObservationField") and anchor_source.contains("receive_hit"), failures, "ObservationAnchor should receive laser hits and activate a fixed child projected field.")

	var field_source := _read_text(FIELD_SOURCE)
	_expect(not field_source.contains("receive_hit(") and not field_source.contains("take_damage") and not field_source.contains("apply_damage"), failures, "ProjectedObservationField should not be a damage source or boss-hit shortcut.")

	var player_source := _read_text(PLAYER_SOURCE)
	var project_source := _read_text(PROJECT_FILE)
	_expect(not player_source.contains("ProjectedObservationField") and not player_source.contains("ObservationAnchor"), failures, "PlayerComponent should not free-place projected observation fields.")
	_expect(not project_source.contains("observation_place") and not project_source.contains("place_observation") and not project_source.contains("blind_zone_place"), failures, "Project input map should not add free placement actions for observation fields or blind zones.")

	var stage2_source := _read_text(STAGE2_SCENE)
	var stage3_source := _read_text(STAGE3_SCENE)
	var stage4_source := _read_text(STAGE4_SCENE)
	_expect(stage2_source.contains("ObservationAnchorDemo"), failures, "Stage2 should introduce projected observation through an authored anchor.")
	_expect(stage3_source.contains("BlindObservationArea") and stage3_source.contains("BridgeBlindZone") and stage3_source.contains("observation_blind_zone.tscn"), failures, "Stage3 should use an authored blind observation area for its observation puzzle.")
	_expect(not stage3_source.contains("ProjectedObservationBridge") and not stage3_source.contains("observation_anchor.tscn"), failures, "Stage3 should not reuse the Stage2 projected-observation bridge pattern.")
	_expect(not stage4_source.contains("observation_anchor.tscn") and not stage4_source.contains("ObservationAnchor"), failures, "Stage4 boss body should not become an observation anchor.")
	_expect(not stage2_source.contains("右键激光："), failures, "Stage2 observation-anchor teaching should not rely on explicit right-click laser tooltip copy.")


func _test_anchor_accepts_player_laser_only(failures: Array[String]) -> void:
	var packed := load(OBSERVATION_ANCHOR_SCENE) as PackedScene
	_expect(packed != null, failures, "ObservationAnchor scene should load.")
	if packed == null:
		return

	var boss_anchor := packed.instantiate()
	boss_anchor.set("charge_seconds", 0.08)
	root.add_child(boss_anchor)
	var boss_laser := LaserBeam2D.new()
	boss_laser.team = &"boss"
	root.add_child(boss_laser)
	await process_frame
	_expect(not bool(boss_anchor.call("receive_hit", boss_laser)), failures, "ObservationAnchor should reject boss-team lasers.")
	await create_timer(0.12).timeout
	_expect(not bool(boss_anchor.call("is_charged")), failures, "Boss laser contact should not charge an observation anchor.")
	boss_anchor.queue_free()
	boss_laser.queue_free()

	var player_anchor := packed.instantiate()
	player_anchor.set("charge_seconds", 0.08)
	player_anchor.set("field_duration_seconds", 0.24)
	player_anchor.set("field_radius", 128.0)
	root.add_child(player_anchor)
	var player_laser := LaserBeam2D.new()
	player_laser.team = &"player"
	root.add_child(player_laser)
	await process_frame
	_expect(bool(player_anchor.call("receive_hit", player_laser)), failures, "ObservationAnchor should accept player-team laser contact.")
	await create_timer(0.12).timeout
	var field := player_anchor.get_node_or_null("ProjectedObservationField")
	_expect(bool(player_anchor.call("is_charged")), failures, "Player laser contact should charge the observation anchor.")
	_expect(field != null and bool(field.call("is_active")), failures, "Charged observation anchor should activate its fixed projected field child.")
	_expect(field != null and absf(float(field.call("get_field_radius")) - 128.0) <= 0.1, failures, "Anchor should pass its authored field radius to the projected field.")
	player_anchor.queue_free()
	player_laser.queue_free()


func _test_projected_field_applies_and_expires(failures: Array[String]) -> void:
	var packed := load(PROJECTED_FIELD_SCENE) as PackedScene
	_expect(packed != null, failures, "ProjectedObservationField scene should load.")
	if packed == null:
		return

	var platform := StaticBody2D.new()
	var state := EyeObservedState.new()
	state.name = "EyeObservedState"
	root.add_child(platform)
	platform.add_child(state)
	await process_frame
	state.call("_on_visibility_state_changed", 0, 0)
	_expect(not bool(state.call("is_observed")), failures, "Unobserved receiver should start unobserved before projected field activation.")

	var field := packed.instantiate()
	root.add_child(field)
	await process_frame
	field.call("activate", 0.12, 96.0)
	field.call("apply_to_receiver", platform)
	_expect(bool(state.call("is_projected_observed")), failures, "Projected field should mark overlapping eye receivers as projected observed.")
	_expect(bool(state.call("is_observed")), failures, "Projected observation should make an otherwise unobserved eye receiver effectively observed.")
	await create_timer(0.18).timeout
	_expect(not bool(state.call("is_projected_observed")), failures, "Projected observation source should clear when the field expires.")
	_expect(not bool(state.call("is_observed")), failures, "Receiver should return to unobserved after the projected field expires.")

	platform.queue_free()
	field.queue_free()


func _test_blind_zone_observation_priority(failures: Array[String]) -> void:
	var state := EyeObservedState.new()
	root.add_child(state)
	state.call("_on_visibility_state_changed", 1, 0)
	_expect(bool(state.call("is_observed")), failures, "Viewport-observed receiver should start observed.")

	state.call("set_blind_observation_source", 101, true)
	_expect(bool(state.call("is_environment_blinded")), failures, "Environmental blind source should mark the receiver blinded.")
	_expect(not bool(state.call("is_observed")), failures, "Environmental blind zones should suppress ordinary viewport observation.")

	state.call("set_projected_observation_source", 202, true)
	_expect(bool(state.call("is_projected_observed")), failures, "Projected source should be tracked separately from blind-zone pressure.")
	_expect(bool(state.call("is_observed")), failures, "Projected observation should create a local observation island inside an environmental blind zone.")

	state.call("set_projected_observation_source", 202, false)
	_expect(not bool(state.call("is_observed")), failures, "Removing projected observation should reveal that the blind zone is still suppressing viewport observation.")
	state.call("set_blind_observation_source", 101, false)
	_expect(bool(state.call("is_observed")), failures, "Clearing the environmental blind source should restore ordinary viewport observation.")

	state.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
