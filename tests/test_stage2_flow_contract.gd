extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const STAGE3_SCRIPT := "res://scripts/csharp/Game/Stage/Stage3.cs"
const ARENA_SCENE := "res://scenes/Game/Stage/Stage2BossArena.tscn"
const LASER_DEATH_ZONE_SCRIPT := "res://scenes/StageOrgan/Obstacles/laser_death_zone.gd"
const FALL_TRAIL_SCENE := "res://scenes/VfxOrgan/boss_fall_trail.tscn"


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

	var stage2_source := _read_text(STAGE2_SCENE)
	_expect(stage2_source.contains("LaserDeathZone"), failures, "Stage2 should include a visible bottom LaserDeathZone.")
	_expect(stage2_source.contains("LaserUnlockPickup"), failures, "Stage2 should include the laser unlock pickup.")
	_expect(stage2_source.contains("CheckpointAfterEyeSpikes"), failures, "Stage2 should include the first checkpoint after eye/spike play.")
	_expect(stage2_source.contains("CheckpointAfterCrystalPuzzle"), failures, "Stage2 should include the second checkpoint after crystal puzzle.")
	_expect(stage2_source.contains("PolygonCrystal01") and stage2_source.contains("PolygonCrystal02"), failures, "Stage2 should include two authored polygon crystals.")
	_expect(stage2_source.contains("FloatingPlatforms"), failures, "Stage2 should include authored floating platforms and gaps.")
	_expect(stage2_source.contains("CanvasModulate"), failures, "Stage2 should include authored lighting modulation.")
	_expect(stage2_source.contains("Stage2BackgroundTileMap"), failures, "Stage2 should include an authored no-collision background TileMapLayer.")
	_expect(stage2_source.contains("Stage2BackgroundTilePanels"), failures, "Stage2 should include authored tiled background panels.")
	_expect(stage2_source.contains("Stage2PipeEnclosure"), failures, "Stage2 should wrap the tunnel section in an enclosed pipe shell.")
	_expect(stage2_source.contains("Stage2LightLayer"), failures, "Stage2 should include authored environment lights.")
	_expect(stage2_source.contains("PipeSpikeTrap"), failures, "Stage2 should include lethal spike traps in the pipe section.")
	_expect(stage2_source.contains("Stage2BossArena.tscn"), failures, "Stage2 should instance the Stage2 boss arena.")

	var stage2_script := _read_text(STAGE2_SCRIPT)
	_expect(stage2_script.contains("LaserUnlockPickup"), failures, "Stage2 script should wire the laser unlock pickup.")
	_expect(stage2_script.contains("register_phase3_respawn_provider"), failures, "Stage2 script should register the boss arena as the Phase3 respawn provider.")


func _test_stage2_scene_contract(failures: Array[String]) -> void:
	var packed := load(STAGE2_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2 scene should load.")
	if packed == null:
		return
	var stage := packed.instantiate()
	root.add_child(stage)
	await process_frame

	_expect(stage.get_node_or_null("Hazards/LaserDeathZone") != null, failures, "Stage2 should have Hazards/LaserDeathZone.")
	_expect(stage.get_node_or_null("Mechanism/LaserUnlockPickup") != null, failures, "Stage2 should have Mechanism/LaserUnlockPickup.")
	_expect(stage.get_node_or_null("Mechanism/CheckpointAfterEyeSpikes") != null, failures, "Stage2 should have Mechanism/CheckpointAfterEyeSpikes.")
	_expect(stage.get_node_or_null("Mechanism/CheckpointAfterCrystalPuzzle") != null, failures, "Stage2 should have Mechanism/CheckpointAfterCrystalPuzzle.")
	_expect(stage.get_node_or_null("Mechanism/PolygonCrystal01") != null, failures, "Stage2 should have Mechanism/PolygonCrystal01.")
	_expect(stage.get_node_or_null("Mechanism/PolygonCrystal02") != null, failures, "Stage2 should have Mechanism/PolygonCrystal02.")
	_expect(stage.get_node_or_null("FloatingPlatforms") != null, failures, "Stage2 should have a FloatingPlatforms container.")
	_expect(stage.get_node_or_null("CanvasModulate") != null, failures, "Stage2 should have a CanvasModulate.")
	_expect(stage.get_node_or_null("Stage2BackgroundTileMap") is TileMapLayer, failures, "Stage2 should have a background TileMapLayer.")
	_expect(stage.get_node_or_null("Stage2BackgroundTilePanels") != null, failures, "Stage2 should have authored tiled background panels.")
	_expect(stage.get_node_or_null("Stage2PipeEnclosure") != null, failures, "Stage2 should have an enclosed pipe visual shell.")
	_expect(stage.get_node_or_null("Stage2LightLayer") != null, failures, "Stage2 should have an environment light layer.")
	_expect(stage.get_node_or_null("Hazards/PipeSpikeTrapTop01") != null, failures, "Stage2 should have pipe ceiling spike traps.")
	_expect(stage.get_node_or_null("Hazards/PipeSpikeTrapBottom01") != null, failures, "Stage2 should have pipe floor spike traps.")
	_expect(stage.get_node_or_null("BossArenaTrigger") != null, failures, "Stage2 should keep a BossArenaTrigger.")

	stage.queue_free()


func _test_boss_arena_scene_contract(failures: Array[String]) -> void:
	var packed := load(ARENA_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2 boss arena scene should load.")
	if packed == null:
		return
	var arena := packed.instantiate()
	root.add_child(arena)
	await process_frame

	_expect(arena.get_node_or_null("Phase3ChasePlatformSpawner") != null, failures, "Boss arena should include the Phase3 chase platform spawner.")
	_expect(arena.get_node_or_null("BossFallTrail") != null, failures, "Boss arena should include the boss fall trail.")
	_expect(arena.get_node_or_null("ExitDoor") != null, failures, "Boss arena should include an ExitDoor.")
	var exit_door := arena.get_node_or_null("ExitDoor")
	_expect(exit_door != null and int(exit_door.get("target_stage_id")) == 3, failures, "Boss arena exit should lead to Stage3.")

	arena.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
