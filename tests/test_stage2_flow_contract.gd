extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE3_SCRIPT := "res://scripts/csharp/Game/Stage/Stage3.cs"
const ARENA_SCENE := "res://scenes/Game/Stage/Stage2BossArena.tscn"
const LASER_DEATH_ZONE_SCRIPT := "res://scenes/StageOrgan/Obstacles/laser_death_zone.gd"
const FALL_TRAIL_SCENE := "res://scenes/VfxOrgan/boss_fall_trail.tscn"
const OBSERVATION_ANCHOR_SCENE := "res://scenes/StageOrgan/Interactables/observation_anchor.tscn"
const PROJECTED_OBSERVATION_FIELD_SCENE := "res://scenes/StageOrgan/Interactables/projected_observation_field.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_stage2_scene_contract(failures)
	await _test_boss_arena_scene_contract(failures)
	await process_frame

	if failures.is_empty():
		print("STAGE2_FLOW_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(STAGE2_SCENE), failures, "Stage2 scene should exist.")
	_expect(ResourceLoader.exists(STAGE2_SCRIPT), failures, "Stage2 C# script should exist.")
	_expect(ResourceLoader.exists(STAGE3_SCENE), failures, "Minimal Stage3 scene should exist so Stage2 exit can load it.")
	_expect(ResourceLoader.exists(STAGE3_SCRIPT), failures, "Minimal Stage3 script should exist.")
	_expect(ResourceLoader.exists(LASER_DEATH_ZONE_SCRIPT), failures, "Laser death zone script should exist.")
	_expect(ResourceLoader.exists(FALL_TRAIL_SCENE), failures, "Boss fall trail scene should exist.")
	_expect(ResourceLoader.exists(OBSERVATION_ANCHOR_SCENE), failures, "Observation anchor scene should exist for the Stage2 laser-memory follow-up.")
	_expect(ResourceLoader.exists(PROJECTED_OBSERVATION_FIELD_SCENE), failures, "Projected observation field scene should exist for authored anchor fields.")

	var stage2_source := _read_text(STAGE2_SCENE)
	_expect(stage2_source.contains("LaserDeathZone"), failures, "Stage2 should include a visible bottom LaserDeathZone.")
	_expect(stage2_source.contains("doors = [NodePath(\"Door\"), NodePath(\"Door2\")]"), failures, "Stage2 exported doors should include both enter and end doors.")
	_expect(stage2_source.contains("LaserUnlockPickup"), failures, "Stage2 should include the laser unlock pickup.")
	_expect(stage2_source.contains("ObservationAnchorDemo") and stage2_source.contains("observation_anchor.tscn"), failures, "Stage2 should place the first authored observation anchor after laser unlock.")
	_expect(stage2_source.contains("CheckpointAfterEyeSpikes"), failures, "Stage2 should include the first checkpoint after eye/spike play.")
	_expect(stage2_source.contains("CheckpointAfterCrystalPuzzle"), failures, "Stage2 should include the second checkpoint after crystal puzzle.")
	_expect(stage2_source.contains("PolygonCrystal01") and stage2_source.contains("PolygonCrystal02"), failures, "Stage2 should include two authored polygon crystals.")
	_expect(not stage2_source.contains("FloatingPlatforms"), failures, "Stage2 should no longer use static floating platform terrain.")
	_expect(stage2_source.contains("CanvasModulate"), failures, "Stage2 should include authored lighting modulation.")
	_expect(stage2_source.contains("TileLayer") and stage2_source.contains("BgLayer") and stage2_source.contains("BgLayer2"), failures, "Stage2 should use Stage1-style TileLayer background layers.")
	_expect(not stage2_source.contains("Stage2BackgroundTileMap"), failures, "Stage2 should not keep the temporary background TileMapLayer.")
	_expect(not stage2_source.contains("Stage2BackgroundTilePanels"), failures, "Stage2 should not keep the temporary polygon background panels.")
	_expect(not stage2_source.contains("Stage2PipeEnclosure"), failures, "Stage2 should build the pipe shape with TileMap terrain instead of polygon shells.")
	_expect(stage2_source.contains("Stage2LightLayer"), failures, "Stage2 should include authored environment lights.")
	_expect(not stage2_source.contains("PipeSpikeTrapBottom"), failures, "Stage2 pipe floor should stay open instead of filled with bottom spikes.")
	_expect(stage2_source.contains("Stage2BossArena.tscn"), failures, "Stage2 should instance the Stage2 boss arena.")
	_expect(not stage2_source.contains("右键激光：") and not stage2_source.contains("让眼睛平台顺序传送"), failures, "Stage2 should not use explicit laser tooltip copy for the observation anchor beat.")

	var stage2_script := _read_text(STAGE2_SCRIPT)
	_expect(stage2_script.contains("LaserUnlockPickup"), failures, "Stage2 script should wire the laser unlock pickup.")
	_expect(stage2_script.contains("register_phase3_respawn_provider"), failures, "Stage2 script should register the boss arena as the Phase3 respawn provider.")
	_expect(not stage2_script.contains("door_id") and not stage2_script.contains("target_door_id") and not stage2_script.contains("target_stage_id"), failures, "Stage2 script should not assign door routing; exported door fields own routing.")
	_test_regular_door_names(failures)


func _test_stage2_scene_contract(failures: Array[String]) -> void:
	var packed := load(STAGE2_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2 scene should load.")
	if packed == null:
		return
	var stage := packed.instantiate()

	_expect(stage.get_node_or_null("Hazards/LaserDeathZone") != null, failures, "Stage2 should have Hazards/LaserDeathZone.")
	_expect(stage.get_node_or_null("Mechanism/LaserUnlockPickup") != null, failures, "Stage2 should have Mechanism/LaserUnlockPickup.")
	var laser_unlock := stage.get_node_or_null("Mechanism/LaserUnlockPickup") as Node2D
	var observation_anchor := stage.get_node_or_null("Mechanism/ObservationAnchorDemo") as Node2D
	var first_tunnel_platform := stage.get_node_or_null("Mechanism/Stage2EyePlatforms/EyePlatformTunnel01") as Node2D
	_expect(observation_anchor != null, failures, "Stage2 should have Mechanism/ObservationAnchorDemo.")
	_expect(observation_anchor != null and observation_anchor.get_node_or_null("ProjectedObservationField") != null, failures, "Stage2 observation anchor should own its projected field child.")
	if laser_unlock != null and observation_anchor != null and first_tunnel_platform != null:
		var anchor_radius := float(observation_anchor.get("field_radius"))
		var anchor_to_tunnel := observation_anchor.global_position.distance_to(first_tunnel_platform.global_position)
		_expect(observation_anchor.global_position.x > laser_unlock.global_position.x and observation_anchor.global_position.x < first_tunnel_platform.global_position.x, failures, "Stage2 observation anchor should sit between the laser pickup and the first tunnel eye platform.")
		_expect(observation_anchor.global_position.y < laser_unlock.global_position.y and absf(observation_anchor.global_position.y - first_tunnel_platform.global_position.y) <= 40.0, failures, "Stage2 observation anchor should sit on the visible demo laser line near the first tunnel platform height.")
		_expect(anchor_radius >= anchor_to_tunnel + 46.0, failures, "Stage2 projected field radius should cover the first tunnel eye platform's 88x24 footprint, not only its center.")
	_expect(stage.get_node_or_null("Mechanism/CheckpointAfterEyeSpikes") != null, failures, "Stage2 should have Mechanism/CheckpointAfterEyeSpikes.")
	_expect(stage.get_node_or_null("Mechanism/CheckpointAfterCrystalPuzzle") != null, failures, "Stage2 should have Mechanism/CheckpointAfterCrystalPuzzle.")
	_expect(stage.get_node_or_null("Mechanism/PolygonCrystal01") != null, failures, "Stage2 should have Mechanism/PolygonCrystal01.")
	_expect(stage.get_node_or_null("Mechanism/PolygonCrystal02") != null, failures, "Stage2 should have Mechanism/PolygonCrystal02.")
	_expect(stage.get_node_or_null("FloatingPlatforms") == null, failures, "Stage2 should not have static floating-platform terrain.")
	_expect(stage.get_node_or_null("CanvasModulate") != null, failures, "Stage2 should have a CanvasModulate.")
	var terrain_layer := stage.get_node_or_null("TileMapLayer") as TileMapLayer
	var bg_layer := stage.get_node_or_null("TileLayer/BgLayer") as TileMapLayer
	var bg_layer2 := stage.get_node_or_null("TileLayer/BgLayer2") as TileMapLayer
	_expect(terrain_layer != null and terrain_layer.get_used_cells().size() > 1000, failures, "Stage2 should have substantial TileMap collision terrain.")
	_expect(bg_layer != null and bg_layer.get_used_cells().size() > 1000 and not bg_layer.collision_enabled, failures, "Stage2 should have a non-collision Stage1-style background TileMapLayer.")
	_expect(bg_layer2 != null and bg_layer2.get_used_cells().size() > 0 and not bg_layer2.collision_enabled, failures, "Stage2 should have non-collision background highlight tiles.")
	if terrain_layer != null:
		_expect(terrain_layer.get_cell_source_id(Vector2i(40, 2)) != -1, failures, "Stage2 pipe should have a TileMap ceiling.")
		_expect(terrain_layer.get_cell_source_id(Vector2i(40, 18)) == -1, failures, "Stage2 pipe floor should remain empty.")
		_expect(terrain_layer.get_cell_source_id(Vector2i(90, 18)) != -1, failures, "Stage2 should restore floor after the pipe.")
		_expect(terrain_layer.get_cell_source_id(Vector2i(112, 1)) != -1, failures, "Stage2 boss room should have a TileMap top boundary.")
		_expect(terrain_layer.get_cell_source_id(Vector2i(112, 20)) != -1, failures, "Stage2 boss room should have a TileMap lower boundary.")
	_expect(stage.get_node_or_null("Stage2LightLayer") != null, failures, "Stage2 should have an environment light layer.")
	_expect(stage.get_node_or_null("Hazards/PipeSpikeTrapBottom01") == null, failures, "Stage2 should not have bottom spike traps in the pipe.")
	_expect(stage.get_node_or_null("BossArenaTrigger") != null, failures, "Stage2 should keep a BossArenaTrigger.")

	stage.free()


func _test_boss_arena_scene_contract(failures: Array[String]) -> void:
	var packed := load(ARENA_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2 boss arena scene should load.")
	if packed == null:
		return
	var arena := packed.instantiate()

	_expect(arena.get_node_or_null("Phase3ChasePlatformSpawner") != null, failures, "Boss arena should include the Phase3 chase platform spawner.")
	_expect(arena.get_node_or_null("BossFallTrail") != null, failures, "Boss arena should include the boss fall trail.")
	_expect(arena.get_node_or_null("ExitDoor") != null, failures, "Boss arena should include an ExitDoor.")
	var exit_door := arena.get_node_or_null("ExitDoor")
	_expect(exit_door != null and int(exit_door.get("target_stage_id")) == 3, failures, "Boss arena exit should lead to Stage3.")
	_expect(exit_door != null and exit_door.get("door_id") == &"stage2_end" and exit_door.get("target_door_id") == &"stage3_enter", failures, "Boss arena exit should use regular stageN_end -> stageN+1_enter naming.")

	arena.free()


func _test_regular_door_names(failures: Array[String]) -> void:
	var stage1_source := _read_text(STAGE1_SCENE)
	var stage2_source := _read_text(STAGE2_SCENE)
	var stage3_source := _read_text(STAGE3_SCENE)
	var arena_source := _read_text(ARENA_SCENE)
	var all_stage_sources := stage1_source + "\n" + stage2_source + "\n" + stage3_source + "\n" + arena_source

	_expect(not all_stage_sources.contains("stage1_exit"), failures, "Regular doors should use stage1_end instead of stage1_exit.")
	_expect(not all_stage_sources.contains("stage2_entry"), failures, "Regular doors should use stage2_enter instead of stage2_entry.")
	_expect(not all_stage_sources.contains("stage2_exit"), failures, "Regular doors should use stage2_end instead of stage2_exit.")
	_expect(not all_stage_sources.contains("stage3_entry"), failures, "Regular doors should use stage3_enter instead of stage3_entry.")
	_expect(stage1_source.contains("door_id = &\"stage1_end\"") and stage1_source.contains("target_door_id = &\"stage2_enter\""), failures, "Stage1 end door should target Stage2 enter.")
	_expect(stage2_source.contains("door_id = &\"stage2_enter\"") and stage2_source.contains("target_door_id = &\"stage1_end\""), failures, "Stage2 enter door should target Stage1 end.")
	_expect(stage2_source.contains("door_id = &\"stage2_end\"") and stage2_source.contains("target_door_id = &\"stage3_enter\""), failures, "Stage2 end door should target Stage3 enter.")
	_expect(stage3_source.contains("door_id = &\"stage3_enter\"") and stage3_source.contains("target_door_id = &\"stage2_end\""), failures, "Stage3 enter door should target Stage2 end.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
