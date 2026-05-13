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
const VISUAL_SPIKE_SOURCE := "res://scenes/StageOrgan/Obstacles/visual_spike.gd"
const VISUAL_SPIKE_SCENE := "res://scenes/StageOrgan/Obstacles/visual_spike.tscn"
const STAGE1_SOURCE := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE4_SCENE := "res://scenes/Game/Stage/stage4.tscn"
const STAGE3_GATE_SCENE := "res://scenes/StageOrgan/Interactables/stage3_mechanism_gate.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_observation_ball_contract(failures)
	_test_player_dissolve_and_projection_contract(failures)
	_test_vignette_contract(failures)
	_test_eye_platform_light_contract(failures)
	_test_player_presence_light_contract(failures)
	_test_stage_lighting_and_foreground_contract(failures)
	await _test_visual_spike_ghost_runtime(failures)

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
	_expect(source.contains("offscreen_projection_size = new(360.0f, 184.0f)"), failures, "Offscreen projection monitor should be doubled to 360x184 at runtime.")

	var scene := _read_text(PLAYER_SCENE)
	_expect(scene.contains("[node name=\"DissolveOverlay\""), failures, "Player scene should include a dissolve overlay sprite.")
	_expect(scene.contains("[node name=\"TrackingLabel\""), failures, "Offscreen projection should include a TRACKING label.")
	_expect(scene.contains("[node name=\"ProjectionBorder\""), failures, "Offscreen projection should include a border chrome node.")
	_expect(scene.contains("offset_left = 900.0") and scene.contains("offset_right = 1260.0"), failures, "Offscreen projection scene preview should preserve top-right anchoring while doubling width.")
	_expect(scene.contains("offset_top = 18.0") and scene.contains("offset_bottom = 202.0"), failures, "Offscreen projection scene preview should preserve top anchoring while doubling height.")
	_expect(scene.contains("size = Vector2i(360, 184)"), failures, "Offscreen projection viewport should render at the doubled monitor size.")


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


func _test_player_presence_light_contract(failures: Array[String]) -> void:
	var source := _read_text(PLAYER_SOURCE)
	_expect(source.contains("UpdatePresenceLight") and source.contains("PresenceLight"), failures, "PlayerComponent should drive the authored PresenceLight from observation value.")
	_expect(source.contains("flash_white"), failures, "PlayerComponent should expose a local white flash for weapon-pickup beats.")

	var scene := _read_text(PLAYER_SCENE)
	_expect(scene.contains("[node name=\"PresenceLight\"") and scene.contains("color = Color(0.7529412, 0.9411765, 1, 1)"), failures, "Player PresenceLight should be a pale cyan-white lab glow.")


func _test_stage_lighting_and_foreground_contract(failures: Array[String]) -> void:
	var stage1 := _read_text(STAGE1_SCENE)
	var stage2 := _read_text(STAGE2_SCENE)
	var stage3 := _read_text(STAGE3_SCENE)
	var stage4 := _read_text(STAGE4_SCENE)
	var stage3_gate := _read_text(STAGE3_GATE_SCENE)
	var stage1_source := _read_text(STAGE1_SOURCE)
	var stage_reference_modulate := "Color(0.47108227, 0.52057844, 0.6643224, 1)"

	for pair in [[stage1, "Stage1"], [stage2, "Stage2"], [stage3, "Stage3"], [stage4, "Stage4"]]:
		var source: String = pair[0]
		var label: String = pair[1]
		_expect(source.contains("[node name=\"CanvasModulate\"") and source.contains(stage_reference_modulate), failures, "%s should keep the readable Stage1 CanvasModulate amplitude." % label)

	_expect(stage1.contains("ForegroundLayer") and stage2.contains("ForegroundLayer") and stage3.contains("ForegroundLayer"), failures, "Stage1-3 should include foreground silhouettes/rails for depth.")
	_expect(stage1.contains("0.16)") and stage1.contains("0.18)") and stage1.contains("0.14)"), failures, "Stage1 foreground should be present but light enough to preserve readability.")
	_expect(stage1.contains("Stage1LabDecor") and stage1.contains("OpeningBackWallPanel") and stage1.contains("OpeningVent") and stage1.contains("WeaponAccessBox"), failures, "Stage1 should use recognizable lab wall panels, vents, and control boxes instead of barely visible lines.")
	_expect(stage1.contains("OpeningObservationStrip") and stage1.contains("SpikeCorridorWarningStrip") and stage1.contains("WeaponDoorServiceStrip") and stage1.contains("TubeCore") and stage1.contains("EndCapLeft") and stage1.contains("FixtureLight") and stage1.contains("LD_HousingBevel") and stage1.contains("LD_BeamWash"), failures, "Stage1 strip lights should be layered fixtures with housing, end caps, glass core, beam wash, and local light.")
	_expect(stage1.contains("LD_OpeningObservationFrame") and stage1.contains("LD_WeaponDoorConduitBundle") and stage1.contains("LD_SpikeHazardStripe"), failures, "Stage1 decor should read as authored lab space: observation frame, weapon conduits, and hazard striping.")
	_expect(stage2.contains("Stage2LabDecor") and stage2.contains("EntryBackWallPanel") and stage2.contains("TunnelServicePipe") and stage2.contains("CrystalContainmentPanel") and stage2.contains("BossAccessControlBox"), failures, "Stage2 should include readable lab panels, pipework, containment panels, and control boxes.")
	_expect(not stage2.contains("CrystalWarningPlate") and not stage2.contains("CrystalWarningSlash"), failures, "Stage2 crystal route should not restore the cheap warning-plate/slash decoration over the playable read.")
	_expect(not stage2.contains("PARTIAL FIELD") and not stage2.contains("BOSS ACCESS") and not stage2.contains("text = \"PARTIAL\""), failures, "Stage2 should not use visible debug-like text labels in the authored level art.")
	_expect(stage3.contains("Stage3LabDecor") and stage3.contains("Stage3LightLayer"), failures, "Stage3 should keep editable lab decor and guide-light containers without requiring specific fake-detail nodes.")
	_expect(not stage3.contains("AlignmentWallGrid") and not stage3.contains("CalculatorRackLights") and not stage3.contains("CompressionWarningSlashA"), failures, "Stage3 should not restore dense naked Line2D/Polygon2D fake detail that reads as AI clutter.")
	_expect(stage3.contains("CompressionUnderframe") and stage3.contains("LowerServiceTrench") and stage3.contains("UnderRouteSupportB"), failures, "Stage3 final compression should fill the lower half with quiet mechanical support structure, not leave an empty gray void.")
	_expect(not stage3.contains("CompressionRouteStrip") and not stage3.contains("CompressionFrontRail"), failures, "Stage3 should not restore the old floating route strip/front rail that read like debug scaffolding.")
	_expect(not _contains_large_yellow_high_alpha(stage3), failures, "Stage3 should not use large yellow/gold blocks for calculator or compression background structure.")
	_expect(_count_occurrences(stage3, "type=\"Line2D\"") <= 26 and _count_occurrences(stage3, "type=\"Polygon2D\"") <= 24, failures, "Stage3 should keep visual guide geometry sparse enough for gameplay readability.")
	_expect(not _contains_near_black_high_alpha(stage3) and not _contains_near_black_high_alpha(stage3_gate), failures, "Stage3 mechanisms should use dark blue-gray material colors, not high-alpha near-black slabs against the gray TileMap.")
	_expect(stage2.contains("EntryCeilingStrip") and stage2.contains("CrystalContainmentStrip") and stage2.contains("TubeCore") and stage2.contains("EndCapRight") and stage2.contains("FixtureLight") and stage2.contains("LD_HousingBevel") and stage2.contains("LD_BeamWash"), failures, "Stage2 should use layered tube-light fixtures, not naked debug lines.")
	_expect(stage2.contains("LD_EntryObservationFrame") and stage2.contains("LD_TunnelPipeClamp") and stage2.contains("LD_CrystalContainmentRibs") and stage2.contains("LD_BossBulkheadFrame"), failures, "Stage2 decor should add a small amount of recognizable lab structure around each gameplay beat.")
	_expect(stage3.contains("CompressionWarningStrip") and stage3.contains("SegmentDividerA") and stage3.contains("FixtureLight"), failures, "Stage3 warning light should be a segmented tube fixture with local light.")
	_expect(stage4.contains("BossWarningBus") and stage4.contains("DimSegment") and stage4.contains("FixtureLight") and stage4.contains("LD_HousingBevel") and stage4.contains("LD_BeamWash"), failures, "Stage4 boss warning bus should be a layered segmented fixture with local light.")
	_expect(stage4.contains("modulate = Color(0.72, 0.82, 0.95, 0.24)") and stage4.contains("Stage4LabDecor") and stage4.contains("BossRoomBackPanel") and stage4.contains("UpperServicePanel") and stage4.contains("BossCoreContainmentFrame") and stage4.contains("BossAccessPanel") and stage4.contains("LowerHazardCable") and stage4.contains("LD_BossCoreHotRing") and stage4.contains("LD_BossRightPowerCableGlow"), failures, "Stage4 should keep a calm background but show readable boss-room containment, access-panel, and powered cable structure.")
	_expect(not stage4.contains("LeftWallServicePanel") and not stage4.contains("RightWallServicePanel") and not stage4.contains("BackPanelLowerSeam") and not stage4.contains("CenterServiceRibA") and not stage4.contains("CenterServiceRibB"), failures, "Stage4LabDecor should stay low density and not restore repeated side panels, lower seams, or service ribs.")
	_expect(stage1_source.contains("ObservationBurstSceneUid") and stage1_source.contains("BeginSpikeCorridorFearBeat") and stage1_source.contains("PlayWeaponPickupBeatAsync"), failures, "Stage1 should implement opening, spike-corridor, and weapon-pickup visual beats.")


func _test_visual_spike_ghost_runtime(failures: Array[String]) -> void:
	var source := _read_text(VISUAL_SPIKE_SOURCE)
	_expect(source.contains("GHOST_ALPHA") and source.contains("sprite.visible = true"), failures, "VisualSpike should keep a translucent ghost instead of disappearing at NONE.")

	var packed := load(VISUAL_SPIKE_SCENE) as PackedScene
	_expect(packed != null, failures, "VisualSpike scene should load.")
	if packed == null:
		return

	var spike := packed.instantiate()
	root.add_child(spike)
	await process_frame
	spike.call("_apply_main_viewport_visibility", 0)
	await process_frame
	var sprite := spike.get_node_or_null("Sprite2D") as CanvasItem
	var shape := spike.get_node_or_null("Hitbox/CollisionShape2D") as CollisionShape2D
	_expect(sprite != null and sprite.visible and sprite.modulate.a <= 0.31, failures, "VisualSpike NONE should remain visible as a 30% ghost.")
	_expect(shape != null and shape.disabled, failures, "VisualSpike NONE should still disable collision.")
	spike.call("_apply_main_viewport_visibility", 1)
	await process_frame
	_expect(sprite != null and sprite.visible and sprite.modulate.a > 0.95, failures, "VisualSpike PARTIAL/FULL should restore full visual opacity.")
	_expect(shape != null and not shape.disabled, failures, "VisualSpike PARTIAL/FULL should enable collision.")
	spike.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _count_occurrences(source: String, needle: String) -> int:
	var count := 0
	var offset := 0
	while true:
		var index := source.find(needle, offset)
		if index == -1:
			return count
		count += 1
		offset = index + needle.length()
	return count


func _contains_near_black_high_alpha(source: String) -> bool:
	var regex := RegEx.new()
	regex.compile("Color\\(([^\\)]*)\\)")
	for result in regex.search_all(source):
		var parts := result.get_string(1).split(",", false)
		if parts.size() < 4:
			continue
		var r := float(parts[0].strip_edges())
		var g := float(parts[1].strip_edges())
		var b := float(parts[2].strip_edges())
		var a := float(parts[3].strip_edges())
		if r <= 0.05 and g <= 0.05 and b <= 0.05 and a >= 0.5:
			return true
	return false


func _contains_large_yellow_high_alpha(source: String) -> bool:
	var regex := RegEx.new()
	regex.compile("Color\\(([^\\)]*)\\)")
	for result in regex.search_all(source):
		var parts := result.get_string(1).split(",", false)
		if parts.size() < 4:
			continue
		var r := float(parts[0].strip_edges())
		var g := float(parts[1].strip_edges())
		var b := float(parts[2].strip_edges())
		var a := float(parts[3].strip_edges())
		if r >= 0.75 and g >= 0.55 and b <= 0.25 and a >= 0.4:
			return true
	return false


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
