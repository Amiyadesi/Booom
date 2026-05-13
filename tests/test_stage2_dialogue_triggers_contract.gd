extends SceneTree

const STAGE2_SCENE := "res://scenes/Game/Stage/stage2.tscn"
const STAGE2_SCRIPT := "res://scripts/csharp/Game/Stage/Stage2.cs"
const ARENA_SCRIPT := "res://scenes/Game/Stage/stage2_boss_arena.gd"
const STAGE2_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage2.dialogue"
const LASER_PICKUP_SCENE := "res://scenes/StageOrgan/Interactables/laser_unlock_pickup.tscn"
const CRYSTAL_SCENE := "res://scenes/StageOrgan/Obstacles/polygon_crystal.tscn"
const CRYSTAL_SCRIPT := "res://scenes/StageOrgan/Obstacles/polygon_crystal.gd"
const BOSS_SCENE := "res://scenes/EntityOrgan/Boss/polygon_boss.tscn"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"
const PLAYER_SCRIPT := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const LASER_SCENE := "res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn"
const LASER_SCRIPT := "res://scripts/csharp/ComponentOrgan/Combat/LaserBeam2D.cs"
const GAME_SCRIPT := "res://scripts/csharp/Game/Game.cs"
const KEY_PROMPT_HUD_SCENE := "res://scenes/UiOrgan/InputHints/key_prompt_hud.tscn"
const KEY_PROMPT_HUD_SCRIPT := "res://scripts/csharp/UiOrgan/InputHints/KeyPromptHud.cs"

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
	_expect(FileAccess.file_exists(STAGE2_DIALOGUE), failures, "Stage2 dialogue file should be importable.")
	for title in MAIN_DIALOGUES:
		_expect(source.contains("~ %s" % title), failures, "Stage2 dialogue should expose title: %s" % title)

	_expect(source.contains("~ stage2_d01_death4_encourage") and source.contains("~ stage2_d01_death5_encourage"), failures, "D01 should include separate death 4/5 encouragement titles.")
	_expect(source.contains("~ stage2_d02_death_snark_01") and source.contains("~ stage2_d02_death_snark_03"), failures, "D02 should include random snark titles.")
	_expect(source.contains("~ stage2_d03_boss_victory_pride"), failures, "D03 should include boss victory pride title.")


func _test_static_contract(failures: Array[String]) -> void:
	var stage2_script := _read_text(STAGE2_SCRIPT)
	var arena_script := _read_text(ARENA_SCRIPT)
	var stage2_scene := _read_text(STAGE2_SCENE)
	var stage2_dialogue := _read_text(STAGE2_DIALOGUE)
	var game_script := _read_text(GAME_SCRIPT)
	var player_script := _read_text(PLAYER_SCRIPT)
	var prompt_scene := _read_text(KEY_PROMPT_HUD_SCENE)
	var prompt_script := _read_text(KEY_PROMPT_HUD_SCRIPT)

	_expect(stage2_script.contains("StageLevelId = 2"), failures, "Stage2 should write dialogue state to LevelModule stage 2.")
	_expect(stage2_script.contains("get_stage_flag") and stage2_script.contains("set_stage_flag"), failures, "Stage2 should persist one-shot dialogue state through LevelModule stage flags.")
	_expect(stage2_script.contains("stage2_death_count"), failures, "Stage2 should count stage-local deaths in LevelModule.")
	_expect(stage2_script.contains("RandomNumberGenerator"), failures, "Stage2 should use probability for D02 death snark.")
	_expect(stage2_script.contains("dialogue_resource") and not stage2_script.contains("resources/dialogue/stage2"), failures, "Stage2 should use its exported stage2.dialogue resource instead of per-title dialogue files.")
	_expect(stage2_script.contains("stage2_t08_boss_pre") and stage2_script.contains("SetPlayerGameplayLocked(true)"), failures, "Boss pre dialogue should lock player input before arena activation.")
	_expect(stage2_script.contains("boss_death_started") and stage2_script.contains("boss_defeated"), failures, "Stage2 should connect boss victory and post-defeat dialogue signals.")
	_expect(stage2_script.contains("stage2_t05_crystal_memory"), failures, "Stage2 should be able to request the crystal memory follow-up.")
	_expect(stage2_script.contains("stage2_d01_death4_encourage") and stage2_script.contains("stage2_d02_death_snark"), failures, "Stage2 should manage death encouragement and hidden snark dialogue.")
	_expect(stage2_script.contains("crystal_destroyed") and stage2_script.contains("LaserUnlocked"), failures, "Stage2 should listen to crystal signal and the C# laser unlock event.")
	_expect(stage2_scene.contains("dialogue_title = \"stage2_t02_laser_memory\""), failures, "Laser unlock dialogue should be owned by the pickup event title.")
	_expect(not stage2_scene.contains("dialogue_title = \"laser_unlock\""), failures, "Stage2 laser pickup instance should not directly request the old laser_unlock title.")
	_expect(not stage2_script.contains("RequestStage2DialogueOnce(T02LaserMemory)"), failures, "Stage2.cs should not request laser memory after LaserUnlockPickup already requests it.")
	_expect(stage2_script.contains("RequestStage2DialogueOnce(T06CrystalDestroyed)"), failures, "Crystal destroyed dialogue should still come from the crystal_destroyed signal.")
	_expect(stage2_script.contains("RunBossPreDialogueAndActivateAsync") and stage2_script.contains("BossArenaTrigger"), failures, "Boss pre dialogue should come from BossArenaTrigger before arena activation.")
	_expect(stage2_script.contains("public async void reveal_boss_room_focus()"), failures, "Stage2 should expose reveal_boss_room_focus() for the boss entrance dialogue beat.")
	_expect(arena_script.contains("func reveal_boss_room_focus") and arena_script.contains("_set_camera_follow_target(boss)") and arena_script.contains("_set_camera_follow_target(_player)"), failures, "Stage2BossArena should reveal the boss room by briefly focusing the camera on the Boss, then returning to Chengxi.")
	_expect(stage2_script.contains("show_laser_hint_for_seconds") and stage2_script.contains("OnLaserUnlocked"), failures, "Stage2 should keep the laser unlock trigger wired through the reusable prompt HUD entrypoint.")
	_expect(stage2_script.contains("RequestObservedStage2DialogueOnce") and stage2_script.contains("T03RequiresObservedPlayer"), failures, "Stage2 tunnel dialogue after the laser puzzle should wait until Chengxi is observed instead of firing while offscreen.")
	_expect(stage2_script.contains("PendingObservedDialogueTitle") and stage2_script.contains("TryFlushPendingObservedDialogue"), failures, "Stage2 should remember the pending tunnel dialogue and flush it when the player re-enters the main viewport.")
	_expect(stage2_script.contains("ForceCameraPauseOffForObservedDialogue") and stage2_script.contains("force_camera_pause\", false"), failures, "Stage2 should force camera pause off before playing the observed tunnel dialogue.")
	_expect(stage2_script.contains("stage2_after_laser_tunnel"), failures, "Stage2 should record a stage-local checkpoint after the observed tunnel dialogue triggers.")
	_expect(stage2_script.contains("EnableLaserTunnelCheckpoint"), failures, "Stage2 should only enable the laser-tunnel checkpoint after the observed dialogue has safely triggered.")
	_expect(stage2_script.contains("ResolveCrystalFirstSafeSpawnPosition") and stage2_script.contains("DialogueTriggers/T04_CrystalFirst"), failures, "Stage2 should record the laser-tunnel checkpoint at the T04_CrystalFirst authored safe marker, not the player's offscreen live position.")
	_expect(stage2_script.contains("ShouldSuppressDeathDialogue") and stage2_script.contains("_bossSequenceStarted") and stage2_script.contains("is_player_reviving"), failures, "Stage2 should suppress death encouragement/snark while Boss or revive safety locks are active.")
	_expect(not stage2_script.contains("crystal_ani") and not stage2_script.contains("simulate_move(Vector2.Right") and not stage2_script.contains("InputComponent.InputSource.Ai"), failures, "Stage2 should not force Chengxi to run into the first crystal after T04.")
	_expect(stage2_script.contains("HasDialogueSeen(T04CrystalFirst) && !HasDialogueSeen(T05CrystalMemory)") and stage2_script.contains("TryRequestDeathDialogue"), failures, "Stage2 should keep the crystal memory follow-up as a post-death dialogue after T04 has been seen.")
	_expect(not stage2_script.contains("if (title == T04CrystalFirst)"), failures, "Stage2 should not auto-request the crystal memory when the first crystal dialogue finishes.")
	_expect(prompt_scene.contains("LaserPrompt"), failures, "KeyPromptHud should author a LaserPrompt panel for the Stage2 unlock hint.")
	_expect(prompt_script.contains("show_laser_hint_for_seconds") and prompt_script.contains("LaserPrompt/MarginContainer/HBoxContainer/Laser"), failures, "KeyPromptHud should expose a reusable laser hint method and bind it to the laser input action.")
	_expect(prompt_script.contains("/root/HStoryRuntime") and prompt_script.contains("激光已解锁"), failures, "KeyPromptHud should render the Stage2 laser unlock prompt through a timed HStoryRuntime toast.")
	_expect(prompt_script.contains("ShowHStoryToast") and not prompt_script.contains("ShowHStoryHint"), failures, "Stage2 laser unlock prompt should use only the timed HStory toast, not a second persistent hint.")
	_expect(stage2_dialogue.contains("do ani_laser()"), failures, "Stage2 laser memory dialogue should call ani_laser for the authored beam demonstration.")
	_expect(stage2_dialogue.contains("do wait(1."), failures, "Stage2 laser memory dialogue should wait long enough for the laser demonstration to read.")
	_expect(stage2_script.contains("ani_laser") and stage2_script.contains("LaserMemoryDemoSeconds") and stage2_script.contains("DegToRad(30.0f)"), failures, "Stage2 should own the 30 degree upward laser memory demonstration.")
	_expect(stage2_script.contains("GetLaserMemoryDemoDirection()") and stage2_script.contains("Vector2.Right.Rotated(-angle)") and not stage2_script.contains("GetLaserMemoryDemoDirection(player.heading)"), failures, "Stage2 ani_laser should be the fixed right-up authored demo; normal player laser input should remain mouse-aimed.")
	_expect(game_script.contains("public void ani_laser()") and game_script.contains("current_stage") and game_script.contains("ani_laser"), failures, "Game should forward dialogue do ani_laser() calls to the current stage.")
	_expect(game_script.contains("BuildDialogueExtraStates") and game_script.contains("states.Add(current_stage)") and game_script.contains("_modularBalloon.Call(\"start\", dialogueResource, title, BuildDialogueExtraStates())"), failures, "Game should pass the active stage as a DialogueManager extra state so bare do ani_laser() can resolve under WindowManagerShell.")
	_expect(player_script.contains("play_laser_demo") and player_script.contains("_laserDemoActive"), failures, "PlayerComponent should provide a non-input laser demo path for dialogue animation.")
	_expect(player_script.contains("is_main_viewport_observed"), failures, "PlayerComponent should expose a read-only main viewport observation query for safe dialogue triggers.")
	_expect(not stage2_dialogue.contains("do crystal_ani()"), failures, "Stage2 crystal-first dialogue should stay as an approach warning, not a forced death animation.")
	_expect(stage2_dialogue.contains("do reveal_boss_room_focus()"), failures, "Stage2 boss entrance dialogue should call reveal_boss_room_focus() for the authored room reveal.")

	_expect(arena_script.contains("signal boss_death_started") and arena_script.contains("signal boss_defeated") and not arena_script.contains("signal boss_fall_started"), failures, "Boss arena should expose death/defeat timing signals without the old fall signal.")


func _test_light_contract(failures: Array[String]) -> void:
	var pickup := _read_text(LASER_PICKUP_SCENE)
	var crystal := _read_text(CRYSTAL_SCENE)
	var crystal_script := _read_text(CRYSTAL_SCRIPT)
	var boss := _read_text(BOSS_SCENE)
	var player := _read_text(PLAYER_SCENE)
	var laser := _read_text(LASER_SCENE)
	var laser_script := _read_text(LASER_SCRIPT)

	_expect(pickup.contains("UnlockPointLight") and pickup.contains("GradientTexture2D_pickup_light"), failures, "Laser unlock pickup should have an authored point light.")
	_expect(crystal.contains("PointLight2D") and crystal.contains("GradientTexture2D_crystal_light"), failures, "Polygon crystal trap should have an authored point light.")
	_expect(crystal_script.contains("_try_kill_player") and crystal_script.contains("is_lethal") and crystal_script.contains("receive_hit"), failures, "Polygon crystal should kill the player on contact while preserving laser receive_hit break behavior.")
	_expect(boss.contains("BossPointLight") and boss.contains("BossIrregularLight"), failures, "Polygon Boss should have point light plus irregular polygon glow.")
	_expect(player.contains("PresenceLight") and player.contains("GradientTexture2D_player_light"), failures, "Player should have a small authored presence light.")
	_expect(laser.contains("MuzzleLight") and laser.contains("ImpactLight"), failures, "Laser beam should have authored local lights.")
	_expect(laser_script.contains("_muzzleLight") and laser_script.contains("_impactLight"), failures, "LaserBeam2D should move and color its local lights with the beam.")


func _test_scene_contract(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE2_SCENE)
	_expect(stage_source.contains('[node name="DialogueTriggers"'), failures, "Stage2 should contain a DialogueTriggers authoring root.")
	for path in [
		"DialogueTriggers/T01_Opening",
		"DialogueTriggers/T03_TunnelEntrance",
		"DialogueTriggers/T04_CrystalFirst",
		"DialogueTriggers/T07_BossEntrance",
	]:
		var trigger_name: String = path.get_file()
		var block := _node_block(stage_source, '[node name="%s" type="Area2D"' % trigger_name)
		_expect(not block.is_empty(), failures, "%s should be an Area2D trigger." % path)
		_expect(stage_source.contains('[node name="CollisionShape2D" type="CollisionShape2D" parent="%s"' % path), failures, "%s should have an authored CollisionShape2D." % path)
		_expect(block.contains("collision_mask = 2"), failures, "%s should listen for the player collision layer." % path)

	var pickup_block := _node_block(stage_source, '[node name="LaserUnlockPickup"')
	_expect(pickup_block.contains('dialogue_title = "stage2_t02_laser_memory"'), failures, "Stage2 laser pickup should request laser memory through its own collection event.")
	var laser_checkpoint_block := _node_block(stage_source, '[node name="CheckpointAfterLaserTunnel"')
	_expect(not laser_checkpoint_block.is_empty(), failures, "Stage2 should author a checkpoint after the laser tunnel once the observed dialogue can safely trigger.")
	_expect(laser_checkpoint_block.contains('checkpoint_id = &"stage2_after_laser_tunnel"'), failures, "Stage2 laser-tunnel checkpoint should use a stable stage2_after_laser_tunnel id.")
	_expect(laser_checkpoint_block.contains("monitoring = false"), failures, "Stage2 laser-tunnel checkpoint should start disabled so it cannot save an offscreen entry before the dialogue gate.")
	_expect(stage_source.contains('[node name="SafeSpawn" type="Marker2D" parent="DialogueTriggers/T04_CrystalFirst"'), failures, "Stage2 T04_CrystalFirst trigger should own the fixed post-tunnel respawn SafeSpawn marker.")
	_expect(laser_checkpoint_block.contains('safe_spawn_path = NodePath("../../DialogueTriggers/T04_CrystalFirst/SafeSpawn")'), failures, "Stage2 laser-tunnel checkpoint should save the T04_CrystalFirst SafeSpawn marker.")

	_expect(stage_source.contains('[node name="BossArenaTrigger" type="Area2D"'), failures, "Boss pre dialogue should be authored on BossArenaTrigger.")
	_expect(stage_source.contains('[node name="CollisionShape2D" type="CollisionShape2D" parent="BossArenaTrigger"'), failures, "Boss pre dialogue should have an authored CollisionShape2D.")
	_expect(stage_source.contains('[node name="Stage2BossArena"'), failures, "Boss victory/fall dialogue should be driven by Stage2BossArena signals.")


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
