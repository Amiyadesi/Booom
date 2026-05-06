extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const ARENA_SCRIPT := "res://scenes/Game/Stage/stage2_boss_arena.gd"
const STAGE2_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage2.dialogue"
const LASER_PICKUP_SCENE := "res://scenes/StageOrgan/Interactables/laser_unlock_pickup.tscn"
const CRYSTAL_SCENE := "res://scenes/StageOrgan/Obstacles/polygon_crystal.tscn"
const BOSS_SCENE := "res://scenes/EntityOrgan/Boss/polygon_boss.tscn"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const LASER_SCENE := "res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn"
const LASER_SCRIPT := "res://scripts/csharp/ComponentOrgan/Combat/LaserBeam2D.cs"

const MAIN_DIALOGUES := [
	"stage2_t01_opening",
	"stage2_t02_laser_memory",
	"stage2_t03_tunnel_entrance",
	"stage2_t04_crystal_first",
	"stage2_t05_crystal_memory",
	"stage2_t06_crystal_destroyed",
	"stage2_t07_boss_entrance",
	"stage2_t08_boss_pre",
	"stage2_t09_boss_fall",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_dialogue_files(failures)
	_test_static_contract(failures)
	_test_light_contract(failures)
	await _test_scene_contract(failures)
	await process_frame

	if failures.is_empty():
		print("STAGE2_DIALOGUE_TRIGGERS_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_dialogue_files(failures: Array[String]) -> void:
	var source := _read_text(STAGE2_DIALOGUE)
	_expect(not source.is_empty(), failures, "Stage2 dialogue file should exist.")
	_expect(ResourceLoader.exists(STAGE2_DIALOGUE), failures, "Stage2 dialogue file should be importable.")
	for title in MAIN_DIALOGUES:
		_expect(source.contains("~ %s" % title), failures, "Stage2 dialogue should expose title: %s" % title)

	_expect(source.contains("~ stage2_d01_death4_encourage") and source.contains("~ stage2_d01_death5_encourage"), failures, "D01 should include separate death 4/5 encouragement titles.")
	_expect(source.contains("~ stage2_d02_death_snark_01") and source.contains("~ stage2_d02_death_snark_03"), failures, "D02 should include random snark titles.")
	_expect(source.contains("~ stage2_d03_boss_victory_pride"), failures, "D03 should include boss victory pride title.")


func _test_static_contract(failures: Array[String]) -> void:
	var stage2_script := _read_text(STAGE2_SCRIPT)
	var arena_script := _read_text(ARENA_SCRIPT)
	var stage2_scene := _read_text(STAGE2_SCENE)

	_expect(stage2_script.contains("StageLevelId = 2"), failures, "Stage2 should write dialogue state to LevelModule stage 2.")
	_expect(stage2_script.contains("get_stage_flag") and stage2_script.contains("set_stage_flag"), failures, "Stage2 should persist one-shot dialogue state through LevelModule stage flags.")
	_expect(stage2_script.contains("stage2_death_count"), failures, "Stage2 should count stage-local deaths in LevelModule.")
	_expect(stage2_script.contains("RandomNumberGenerator"), failures, "Stage2 should use probability for D02 death snark.")
	_expect(stage2_script.contains("dialogue_resource") and not stage2_script.contains("resources/dialogue/stage2"), failures, "Stage2 should use its exported stage2.dialogue resource instead of per-title dialogue files.")
	_expect(stage2_script.contains("stage2_t08_boss_pre") and stage2_script.contains("SetPlayerGameplayLocked(true)"), failures, "Boss pre dialogue should lock player input before arena activation.")
	_expect(stage2_script.contains("boss_death_started") and stage2_script.contains("boss_fall_started"), failures, "Stage2 should connect boss victory and fall dialogue signals.")
	_expect(stage2_script.contains("stage2_t05_crystal_memory"), failures, "Stage2 should be able to request the crystal memory follow-up.")
	_expect(stage2_script.contains("stage2_d01_death4_encourage") and stage2_script.contains("stage2_d02_death_snark"), failures, "Stage2 should manage death encouragement and hidden snark dialogue.")
	_expect(stage2_script.contains("crystal_destroyed") and stage2_script.contains("LaserUnlocked"), failures, "Stage2 should listen to crystal signal and the C# laser unlock event.")
	_expect(stage2_scene.contains("dialogue_title = \"stage2_t02_laser_memory\""), failures, "Laser unlock dialogue should be owned by the pickup event title.")
	_expect(not stage2_scene.contains("dialogue_title = \"laser_unlock\""), failures, "Stage2 laser pickup instance should not directly request the old laser_unlock title.")
	_expect(not stage2_script.contains("RequestStage2DialogueOnce(T02LaserMemory)"), failures, "Stage2.cs should not request laser memory after LaserUnlockPickup already requests it.")
	_expect(stage2_script.contains("RequestStage2DialogueOnce(T06CrystalDestroyed)"), failures, "Crystal destroyed dialogue should still come from the crystal_destroyed signal.")
	_expect(stage2_script.contains("RunBossPreDialogueAndActivateAsync") and stage2_script.contains("BossArenaTrigger"), failures, "Boss pre dialogue should come from BossArenaTrigger before arena activation.")

	_expect(arena_script.contains("signal boss_death_started") and arena_script.contains("signal boss_fall_started"), failures, "Boss arena should expose dialogue timing signals to Stage2.")


func _test_light_contract(failures: Array[String]) -> void:
	var pickup := _read_text(LASER_PICKUP_SCENE)
	var crystal := _read_text(CRYSTAL_SCENE)
	var boss := _read_text(BOSS_SCENE)
	var player := _read_text(PLAYER_SCENE)
	var laser := _read_text(LASER_SCENE)
	var laser_script := _read_text(LASER_SCRIPT)

	_expect(pickup.contains("UnlockPointLight") and pickup.contains("GradientTexture2D_pickup_light"), failures, "Laser unlock pickup should have an authored point light.")
	_expect(crystal.contains("PointLight2D") and crystal.contains("GradientTexture2D_crystal_light"), failures, "Polygon crystal trap should have an authored point light.")
	_expect(boss.contains("BossPointLight") and boss.contains("BossIrregularLight"), failures, "Polygon Boss should have point light plus irregular polygon glow.")
	_expect(player.contains("PresenceLight") and player.contains("GradientTexture2D_player_light"), failures, "Player should have a small authored presence light.")
	_expect(laser.contains("MuzzleLight") and laser.contains("ImpactLight"), failures, "Laser beam should have authored local lights.")
	_expect(laser_script.contains("_muzzleLight") and laser_script.contains("_impactLight"), failures, "LaserBeam2D should move and color its local lights with the beam.")


func _test_scene_contract(failures: Array[String]) -> void:
	var packed := load(STAGE2_SCENE) as PackedScene
	_expect(packed != null, failures, "Stage2 scene should load.")
	if packed == null:
		return
	var stage := packed.instantiate()

	var triggers := stage.get_node_or_null("DialogueTriggers")
	_expect(triggers != null, failures, "Stage2 should contain a DialogueTriggers authoring root.")
	for path in [
		"DialogueTriggers/T01_Opening",
		"DialogueTriggers/T03_TunnelEntrance",
		"DialogueTriggers/T04_CrystalFirst",
		"DialogueTriggers/T07_BossEntrance",
	]:
		var area := stage.get_node_or_null(path) as Area2D
		_expect(area != null, failures, "%s should be an Area2D trigger." % path)
		_expect(area != null and area.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "%s should have an authored CollisionShape2D." % path)
		_expect(area != null and int(area.collision_mask) == 2, failures, "%s should listen for the player collision layer." % path)

	var pickup := stage.get_node_or_null("Mechanism/LaserUnlockPickup")
	_expect(pickup != null and str(pickup.get("dialogue_title")) == "stage2_t02_laser_memory", failures, "Stage2 laser pickup should request laser memory through its own collection event.")

	var boss_trigger := stage.get_node_or_null("BossArenaTrigger") as Area2D
	_expect(boss_trigger != null and boss_trigger.get_node_or_null("CollisionShape2D") is CollisionShape2D, failures, "Boss pre dialogue should be authored on BossArenaTrigger.")
	_expect(stage.get_node_or_null("Stage2BossArena") != null, failures, "Boss victory/fall dialogue should be driven by Stage2BossArena signals.")

	stage.free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
