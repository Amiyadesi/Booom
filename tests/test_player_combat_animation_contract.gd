extends SceneTree

const ANIMATION_COMPONENT_PATH := "res://scenes/EntityOrgan/Player/animation_component.gd"
const PLAYER_COMPONENT_PATH := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const PLAYER_SCENE_PATH := "res://scenes/EntityOrgan/Player/player_component.tscn"
const VISUAL_SPIKE_SCENE_PATH := "res://scenes/StageOrgan/Obstacles/visual_spike.tscn"
const VISUAL_SPIKE_SCRIPT_PATH := "res://scenes/StageOrgan/Obstacles/visual_spike.gd"
const HITBOX_PATH := "res://scripts/csharp/ComponentOrgan/Combat/Hitbox2D.cs"
const HURTBOX_PATH := "res://scripts/csharp/ComponentOrgan/Combat/Hurtbox2D.cs"
const PLAYER_MODULE_PATH := "res://addons/enhance_save_system/Modules/player_module.gd"
const GAME_PATH := "res://scripts/csharp/Game/Game.cs"
const GLOBAL_DIALOGUE_PATH := "res://addons/dialogue_manager/dialogue_file/global.dialogue"
const LEGACY_HEALTH_CS_PATH := "res://scripts/csharp/ComponentOrgan/Combat/HealthComponent.cs"
const LEGACY_HEALTH_SCENE_PATH := "res://scenes/ComponentOrgan/Combat/health_component.tscn"
const LEGACY_FALL_DAMAGE_CS_PATH := "res://scripts/csharp/ComponentOrgan/Movement/FallDamageComponent.cs"
const LEGACY_FALL_DAMAGE_GD_PATH := "res://scenes/ComponentOrgan/Movement/fall_damage_component.gd"


func _init() -> void:
	var failures: Array[String] = []
	_test_animation_priority_contract(failures)
	_test_combat_box_contract(failures)
	_test_death_revive_contract(failures)
	_test_dialogue_control_lock_contract(failures)
	_test_air_turn_contract(failures)

	if failures.is_empty():
		print("PLAYER_COMBAT_ANIMATION_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_animation_priority_contract(failures: Array[String]) -> void:
	var source := _read_text(ANIMATION_COMPONENT_PATH)
	_expect(source.contains("ATTACK"), failures, "AnimationComponent should define an ATTACK priority.")
	_expect(source.contains("func play_attack"), failures, "AnimationComponent should expose play_attack().")
	_expect(source.contains("func play_revive"), failures, "AnimationComponent should expose play_revive().")
	_expect(source.contains('config.dash_end = _resolve_animation_name([config.dash_end, &"dash_end"])'), failures, "Missing dash_end should stay empty instead of falling back to run/idle.")
	_expect(not source.contains('config.dash_end = _resolve_animation_name([config.dash_end, &"dash_end", config.move'), failures, "dash_end fallback to move causes a looping DASH-priority run lock.")


func _test_combat_box_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(HITBOX_PATH), failures, "Hitbox2D script should exist.")
	_expect(ResourceLoader.exists(HURTBOX_PATH), failures, "Hurtbox2D script should exist.")

	var player_scene := _read_text(PLAYER_SCENE_PATH)
	var spike_scene := _read_text(VISUAL_SPIKE_SCENE_PATH)
	var spike_script := _read_text(VISUAL_SPIKE_SCRIPT_PATH)
	_expect(player_scene.contains("AttackBox"), failures, "Player scene should include an AttackBox Area2D.")
	_expect(player_scene.contains("Hurtbox"), failures, "Player scene should include a Hurtbox Area2D.")
	_expect(player_scene.contains(HITBOX_PATH), failures, "Player AttackBox should use Hitbox2D.")
	_expect(player_scene.contains(HURTBOX_PATH), failures, "Player Hurtbox should use Hurtbox2D.")
	var player_source := _read_text(PLAYER_COMPONENT_PATH)
	_expect(player_source.contains("MeleeWeaponItemId") and player_source.contains("RefreshAttackBoxAvailability"), failures, "PlayerComponent should enable automatic melee detection after the knife is owned.")
	_expect(player_source.contains("OnAttackBoxHitLanded") and player_source.contains("PlayMeleeAttackAnimation"), failures, "Player melee hits should play the authored attack animation.")
	_expect(player_scene.contains("DashComponent") and player_scene.contains('input_component = NodePath("../InputComponent")'), failures, "DashComponent should be explicitly wired to InputComponent so dash input is not lost.")
	_expect(player_scene.contains("[node name=\"ErrorVfx\""), failures, "Player scene should keep the ErrorVfx overlay node.")
	_expect(not player_scene.contains("[node name=\"ObservationWarningFrame\""), failures, "Player scene should not keep a full-screen red warning frame; low observation warning belongs to the observation ball.")
	_expect(not player_scene.contains("HealthComponent"), failures, "Player scene should not keep a legacy HealthComponent; observation is the player life source.")
	_expect(not player_scene.contains("FallDamageComponent") and not player_scene.contains("fall_damage"), failures, "Player scene should not keep a fall-damage component.")
	_expect(not FileAccess.file_exists(LEGACY_HEALTH_CS_PATH) and not FileAccess.file_exists(LEGACY_HEALTH_SCENE_PATH), failures, "Legacy HealthComponent files should be removed; player life is observation-only.")
	_expect(not FileAccess.file_exists(LEGACY_FALL_DAMAGE_CS_PATH) and not FileAccess.file_exists(LEGACY_FALL_DAMAGE_GD_PATH), failures, "Legacy fall-damage component files should be removed.")
	_expect(spike_scene.contains("Hitbox"), failures, "VisualSpike should include a Hitbox Area2D.")
	_expect(spike_scene.contains(HITBOX_PATH), failures, "VisualSpike Hitbox should use Hitbox2D.")
	_expect(spike_scene.contains("is_lethal = true"), failures, "VisualSpike should remain a lethal spike hitbox while normal enemy damage still uses observation value.")
	_expect(not spike_script.contains("body_entered.connect(on_body_entered)"), failures, "VisualSpike should not damage players through body_entered.")
	_expect(not spike_script.contains("body.died.emit()"), failures, "VisualSpike should not bypass PlayerComponent death handling.")


func _test_death_revive_contract(failures: Array[String]) -> void:
	var player_source := _read_text(PLAYER_COMPONENT_PATH)
	var player_scene := _read_text(PLAYER_SCENE_PATH)
	var game_source := _read_text(GAME_PATH)
	var player_module_source := _read_text(PLAYER_MODULE_PATH)
	var global_dialogue_source := _read_text(GLOBAL_DIALOGUE_PATH)

	_expect(player_source.contains("receive_hit"), failures, "PlayerComponent should receive hits from Hurtbox2D.")
	_expect(not player_source.contains("health_component"), failures, "PlayerComponent should not route player life/death through HealthComponent.")
	_expect(not player_source.contains("LethalHitDamage"), failures, "PlayerComponent should not use fake lethal HP damage; lethal hits should deplete observation.")
	_expect(player_source.contains("play_death_and_revive"), failures, "PlayerComponent should own the death/revive visual sequence.")
	_expect(player_source.contains("SyncPlayerVisualOverlays"), failures, "PlayerComponent should synchronize ErrorVfx/DissolveOverlay to the authored sprite every frame.")
	_expect(player_source.contains("SyncSpriteOverlay(_errorVfx)") and player_source.contains("overlay.Texture = _sprite2D.Texture") and player_source.contains("overlay.Frame = _sprite2D.Frame"), failures, "ErrorVfx should copy the active sprite texture and frame instead of relying on separate animation tracks.")
	_expect(player_source.contains("overlay.FlipH = _sprite2D.FlipH") and player_source.contains("overlay.FlipV = _sprite2D.FlipV"), failures, "ErrorVfx should copy sprite flips so movement-facing visuals stay aligned.")
	_expect(not player_source.contains("_death_revive_tween"), failures, "Death/revive visuals should be authored in AnimationPlayer, not generated with a death/revive Tween.")
	_expect(player_scene.contains('NodePath("Body:modulate")'), failures, "Death/revive animations should animate Body.modulate in AnimationPlayer.")
	_expect(player_scene.contains('shader_parameter/shake_power'), failures, "Death/revive animations should animate error shader shake_power in AnimationPlayer.")
	_expect(game_source.contains("died"), failures, "Game should orchestrate player death/revive from the player.died signal.")
	_expect(game_source.contains("death_count"), failures, "Game should increment PlayerModule.death_count for revive logic and future tuning.")
	_expect(game_source.contains('"revive"'), failures, "Game should play the global revive dialogue title.")
	_expect(player_module_source.contains("death_count"), failures, "PlayerModule should persist death_count.")
	_expect(not player_module_source.contains("hp") and not player_module_source.contains("max_hp"), failures, "PlayerModule should not persist legacy HP fields.")
	_expect(global_dialogue_source.contains("~ revive"), failures, "global.dialogue should expose the revive title requested by Game.")


func _test_dialogue_control_lock_contract(failures: Array[String]) -> void:
	var player_source := _read_text(PLAYER_COMPONENT_PATH)
	var lock_body := player_source.get_slice("private void SetDialogueInputLock", 1).get_slice("private void SetComponentEnabled", 0)
	_expect(player_source.contains("public void set_dialogue_control_locked"), failures, "PlayerComponent should expose a control-only dialogue lock for stage scripts.")
	_expect(lock_body.contains("SetComponentEnabled<InputComponent>(!locked)"), failures, "Dialogue should disable player input.")
	_expect(not lock_body.contains("SetComponentEnabled<GravityComponent>"), failures, "Dialogue should not disable gravity; airborne players must continue falling.")
	_expect(not lock_body.contains("SetComponentEnabled<JumpComponent>"), failures, "Dialogue should not disable JumpComponent physics state.")
	_expect(not lock_body.contains("SetComponentEnabled<MoveComponent>"), failures, "Dialogue should not disable MoveComponent physics deceleration.")
	_expect(not lock_body.contains("Velocity = Vector2.Zero"), failures, "Dialogue should not zero velocity because that freezes airborne motion.")
	_expect(lock_body.contains("SetPlayerLaserActive(false)") and lock_body.contains("StopMovementAudio()"), failures, "Dialogue lock should still stop active player abilities and movement audio.")


func _test_air_turn_contract(failures: Array[String]) -> void:
	var player_source := _read_text(PLAYER_COMPONENT_PATH)
	_expect(player_source.contains("_PhysicsProcess"), failures, "PlayerComponent should reconcile airborne body facing in physics.")
	_expect(player_source.contains("_body_flip_pending"), failures, "Grounded change_dir should defer body flipping with an explicit pending flag.")
	_expect(player_source.contains("!IsOnFloor() && _body_flip_pending"), failures, "Airborne takeoff should apply a deferred grounded turn if change_dir was interrupted.")
	_expect(player_source.contains("priority == 15"), failures, "Grounded turn deferral should follow the CHANGE_DIR priority instead of hard-coding a movement state.")
	_expect(player_source.contains("_dash_heading_locked"), failures, "Dash should lock heading/body scale while the dash is active.")
	_expect(player_source.contains("AnchorHeadingToDash"), failures, "PlayerComponent should explicitly anchor heading to dash direction at dash start.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
