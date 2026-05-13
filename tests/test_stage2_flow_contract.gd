extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE3_SCRIPT := "res://scripts/csharp/Game/Stage/Stage3.cs"
const ARENA_SCENE := "res://scenes/Game/Stage/Stage2BossArena.tscn"
const LASER_DEATH_ZONE_SCRIPT := "res://scenes/StageOrgan/Obstacles/laser_death_zone.gd"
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
	_expect(FileAccess.file_exists(STAGE2_SCENE), failures, "Stage2 scene should exist.")
	_expect(FileAccess.file_exists(STAGE2_SCRIPT), failures, "Stage2 C# script should exist.")
	_expect(FileAccess.file_exists(STAGE3_SCENE), failures, "Minimal Stage3 scene should exist so Stage2 exit can load it.")
	_expect(FileAccess.file_exists(STAGE3_SCRIPT), failures, "Minimal Stage3 script should exist.")
	_expect(FileAccess.file_exists(LASER_DEATH_ZONE_SCRIPT), failures, "Laser death zone script should exist.")
	_expect(FileAccess.file_exists(OBSERVATION_ANCHOR_SCENE), failures, "Observation anchor scene should exist for the Stage2 laser-memory follow-up.")
	_expect(FileAccess.file_exists(PROJECTED_OBSERVATION_FIELD_SCENE), failures, "Projected observation field scene should exist for authored anchor fields.")

	var stage2_source := _read_text(STAGE2_SCENE)
	_expect(stage2_source.contains("LaserDeathZone"), failures, "Stage2 should include a visible bottom LaserDeathZone.")
	_expect(stage2_source.contains("doors = [NodePath(\"Door\"), NodePath(\"Door2\")]"), failures, "Stage2 exported doors should include both enter and end doors.")
	_expect(stage2_source.contains("LaserUnlockPickup"), failures, "Stage2 should include the laser unlock pickup.")
	_expect(stage2_source.contains("ObservationAnchorDemo") and stage2_source.contains("observation_anchor.tscn"), failures, "Stage2 should place the first authored observation anchor after laser unlock.")
	_expect(stage2_source.contains("CheckpointAfterEyeSpikes"), failures, "Stage2 should include the first checkpoint after eye/spike play.")
	_expect(stage2_source.contains("CheckpointAfterLaserTunnel"), failures, "Stage2 should include a checkpoint after the laser tunnel dialogue can safely trigger.")
	_expect(stage2_source.contains("CheckpointAfterCrystalPuzzle"), failures, "Stage2 should include the second checkpoint after crystal puzzle.")
	_expect(stage2_source.contains("PolygonCrystalB") and not stage2_source.contains("PolygonCrystal02"), failures, "Stage2 crystal puzzle should keep one authored crystal on the required B teleport point.")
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
	_expect(stage2_script.contains("BossDefeatedFlag") and stage2_script.contains("boss_defeated"), failures, "Stage2 script should persist a boss_defeated stage flag.")
	_expect(stage2_script.contains("ApplyBossDefeatedState"), failures, "Stage2 enter should apply completed boss state when returning from Stage3.")
	_expect(stage2_script.contains("quick_save"), failures, "Stage2 boss defeat should quick-save immediately so returning from Stage3 does not restart the fight.")
	_expect(stage2_script.contains("ResolveCrystalFirstSafeSpawnPosition") and stage2_script.contains("DialogueTriggers/T04_CrystalFirst"), failures, "Stage2 should use the T04_CrystalFirst safe spawn for post-tunnel and crystal-section respawns.")
	_expect(stage2_script.contains("ConnectCheckpointCameraSafety") and stage2_script.contains("ForceCameraPauseOffForStage2Flow"), failures, "Stage2 checkpoints should force camera pause/cooldown off when the player crosses them.")
	_expect(not stage2_script.contains("door_id") and not stage2_script.contains("target_door_id") and not stage2_script.contains("target_stage_id"), failures, "Stage2 script should not assign door routing; exported door fields own routing.")
	_test_regular_door_names(failures)


func _test_stage2_scene_contract(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE2_SCENE)
	_expect(stage_source.contains('[node name="LaserDeathZone"'), failures, "Stage2 should have Hazards/LaserDeathZone.")
	_expect(stage_source.contains('[node name="LaserUnlockPickup"'), failures, "Stage2 should have Mechanism/LaserUnlockPickup.")
	_expect(stage_source.contains('[node name="ObservationAnchorDemo"'), failures, "Stage2 should have Mechanism/ObservationAnchorDemo.")
	_expect(_read_text(OBSERVATION_ANCHOR_SCENE).contains('[node name="ProjectedObservationField"'), failures, "Stage2 observation anchor should own its projected field child.")
	_expect(stage_source.contains("field_radius = 160.0"), failures, "Stage2 projected field radius should cover the first tunnel eye platform's 88x24 footprint, not only its center.")
	_expect(stage_source.contains("position = Vector2(942, 480)"), failures, "Stage2 laser pickup should keep its authored pre-tunnel position.")
	_expect(stage_source.contains("position = Vector2(1120, 360)"), failures, "Stage2 observation anchor should sit between laser pickup and first tunnel platform.")
	_expect(stage_source.contains("position = Vector2(1227, 369)"), failures, "Stage2 first tunnel platform should stay on the visible demo laser line.")
	_expect(stage_source.contains('[node name="CheckpointAfterEyeSpikes"'), failures, "Stage2 should have Mechanism/CheckpointAfterEyeSpikes.")
	_expect(stage_source.contains('[node name="CheckpointAfterLaserTunnel"'), failures, "Stage2 should have Mechanism/CheckpointAfterLaserTunnel.")
	_expect(stage_source.contains('[node name="CheckpointAfterCrystalPuzzle"'), failures, "Stage2 should have Mechanism/CheckpointAfterCrystalPuzzle.")
	for checkpoint_name in ["CheckpointAfterEyeSpikes", "CheckpointAfterCrystalPuzzle"]:
		var block := _node_block(stage_source, '[node name="%s"' % checkpoint_name)
		_expect(not block.is_empty() and block.contains('safe_spawn_path = NodePath("SafeSpawn")'), failures, "Mechanism/%s should save its SafeSpawn marker instead of the player's live overlap position." % checkpoint_name)
		_expect(stage_source.contains('[node name="SafeSpawn" type="Marker2D" parent="Mechanism/%s"' % checkpoint_name), failures, "Mechanism/%s should have an authored SafeSpawn marker so respawn never uses a spike/fall overlap point." % checkpoint_name)
	var laser_block := _node_block(stage_source, '[node name="CheckpointAfterLaserTunnel"')
	_expect(stage_source.contains('[node name="SafeSpawn" type="Marker2D" parent="DialogueTriggers/T04_CrystalFirst"'), failures, "DialogueTriggers/T04_CrystalFirst should have the fixed post-tunnel SafeSpawn marker.")
	_expect(laser_block.contains('safe_spawn_path = NodePath("../../DialogueTriggers/T04_CrystalFirst/SafeSpawn")'), failures, "CheckpointAfterLaserTunnel should resolve to the T04_CrystalFirst SafeSpawn marker.")
	_expect(stage_source.contains('[node name="PolygonCrystalB"'), failures, "Stage2 should have a single Mechanism/PolygonCrystalB.")
	_expect(not stage_source.contains('[node name="PolygonCrystal01"') and not stage_source.contains('[node name="PolygonCrystal02"'), failures, "Stage2 should remove the old two-crystal wall placement.")
	for point_name in ["CrystalPointA_SafeLeft", "CrystalPointB_BlockedByCrystal", "CrystalPointC_SafeRight"]:
		_expect(stage_source.contains('[node name="%s"' % point_name), failures, "Stage2 crystal puzzle should include teleport point: %s." % point_name)
	_expect(stage_source.contains('[node name="PolygonCrystalB"') and stage_source.contains('[node name="CrystalPointB_BlockedByCrystal"') and stage_source.contains("position = Vector2(2260, 500)"), failures, "Stage2 B crystal should be co-located with the B teleport point.")
	_test_crystal_route_collapse(failures)
	_expect(not stage_source.contains("FloatingPlatforms"), failures, "Stage2 should not have static floating-platform terrain.")
	_expect(stage_source.contains('[node name="CanvasModulate"'), failures, "Stage2 should have a CanvasModulate.")
	_expect(stage_source.contains('[node name="TileMapLayer"'), failures, "Stage2 should have substantial TileMap collision terrain.")
	_expect(stage_source.contains('[node name="BgLayer" type="TileMapLayer"') and stage_source.contains("collision_enabled = false"), failures, "Stage2 should have a non-collision Stage1-style background TileMapLayer.")
	_expect(stage_source.contains('[node name="BgLayer2" type="TileMapLayer"'), failures, "Stage2 should have non-collision background highlight tiles.")
	_expect(stage_source.contains('[node name="Stage2LightLayer"'), failures, "Stage2 should have an environment light layer.")
	_expect(not stage_source.contains("PipeSpikeTrapBottom01"), failures, "Stage2 should not have bottom spike traps in the pipe.")
	_expect(stage_source.contains('[node name="BossArenaTrigger"'), failures, "Stage2 should keep a BossArenaTrigger.")


func _test_boss_arena_scene_contract(failures: Array[String]) -> void:
	var arena_scene := _read_text(ARENA_SCENE)
	var arena_source := _read_text("res://scenes/Game/Stage/stage2_boss_arena.gd")

	_expect(arena_scene.contains('[node name="Phase3ChasePlatformSpawner"'), failures, "Boss arena should include the Phase3 chase platform spawner.")
	_expect(not arena_scene.contains("BossFallTrail"), failures, "Boss arena should remove the old BossFallTrail fall sequence.")
	_expect(arena_source.contains("func apply_defeated_state"), failures, "Boss arena should expose apply_defeated_state for saved Stage2 returns.")
	_expect(arena_source.contains("clear_phase3_chase_minions"), failures, "Boss arena defeat cleanup should explicitly clear Phase3 minions through the boss.")
	var exit_door := _node_block(arena_scene, '[node name="ExitDoor"')
	_expect(exit_door.is_empty(), failures, "Boss arena should not include a duplicate internal ExitDoor; Stage2's authored Door2/stage2_end is the only forward door.")
	var stage2_scene := _read_text(STAGE2_SCENE)
	var stage2_end_door := _node_block(stage2_scene, '[node name="Door2"')
	_expect(stage2_end_door.contains('door_id = &"stage2_end"') and stage2_end_door.contains("target_stage_id = 3") and stage2_end_door.contains('target_door_id = &"stage3_enter"'), failures, "Stage2 authored Door2/stage2_end should be the unique forward door to Stage3.")


func _test_crystal_route_collapse(failures: Array[String]) -> void:
	var packed := load(STAGE2_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2 scene should load for crystal route terrain contract.")
	if packed == null:
		return
	var stage := packed.instantiate()
	var terrain := stage.get_node_or_null("TileMapLayer") as TileMapLayer
	_expect(terrain != null, failures, "Stage2 should expose TileMapLayer for crystal route terrain.")
	if terrain == null:
		stage.queue_free()
		return

	for x in range(65, 76):
		for y in range(18, 21):
			_expect(terrain.get_cell_source_id(Vector2i(x, y)) == -1, failures, "Stage2 crystal route should have a collapsed floor gap at TileMap cell (%s,%s)." % [x, y])
	for x in range(58, 64):
		_expect(terrain.get_cell_source_id(Vector2i(x, 18)) != -1, failures, "Stage2 crystal route should keep the left entry ledge at x=%s." % x)
	for x in range(77, 83):
		_expect(terrain.get_cell_source_id(Vector2i(x, 18)) != -1, failures, "Stage2 crystal route should keep the right exit ledge at x=%s." % x)
	stage.queue_free()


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
	var text := file.get_as_text()
	file.close()
	return text


func _node_block(source: String, marker: String) -> String:
	var start := source.find(marker)
	if start == -1:
		return ""
	var next := source.find("\n[node ", start + marker.length())
	if next == -1:
		return source.substr(start)
	return source.substr(start, next - start)


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
