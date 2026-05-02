extends SceneTree

const PLAYER_SCENE_PATH := "res://scenes/EntityOrgan/Player/player_component.tscn"
const HITBOX_SCRIPT := preload("res://scenes/ComponentOrgan/Combat/hitbox_2d.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	var player_scene := load(PLAYER_SCENE_PATH) as PackedScene
	_expect(player_scene != null, failures, "Player scene should load.")
	if player_scene == null:
		_finish(failures)
		return

	var player := player_scene.instantiate() as PlayerComponent
	root.add_child(player)
	await process_frame
	await physics_frame

	await _test_dash_releases_animation_priority(player, failures)
	await _test_hurtbox_kills_player(player, failures)
	await _test_death_revive_sequence(player, failures)
	_test_dash_anchors_heading_and_body_scale(player, failures)

	player.queue_free()
	await process_frame
	_finish(failures)


func _test_dash_releases_animation_priority(player: PlayerComponent, failures: Array[String]) -> void:
	var animation_component := player.get_node("%AnimationComponent") as AnimationComponent
	var dash_component := player.get_node("Components/DashComponent") as DashComponent
	var coordinator := player.get_node("StateCoordinator") as StateCoordinator
	var gravity_component := player.get_node("Components/GravityComponent") as GravityComponent
	var jump_component := player.get_node("Components/JumpComponent") as JumpComponent

	jump_component.call("_set_phase", JumpComponent.JumpPhase.FALLING)
	player.velocity = Vector2.ZERO
	dash_component.start_dash(Vector2.RIGHT)
	for _index in range(60):
		await physics_frame
		if not dash_component.is_dashing and animation_component.current_priority < AnimationComponent.Priority.DASH:
			break

	_expect(not dash_component.is_dashing, failures, "Dash should end after its duration.")
	_expect(animation_component.current_priority < AnimationComponent.Priority.DASH, failures, "Dash animation priority should release after dash ends.")
	_expect(gravity_component.gravity_mode == GravityComponent.GravityMode.NORMAL, failures, "Air dash should release jump gravity overrides and return to normal gravity.")
	_expect(player.velocity.y < 100.0, failures, "Air dash should keep dash hangtime instead of forcing an immediate fall speed.")
	jump_component.release_to_normal_gravity()
	coordinator.deactivate_state(&"jump_falling")
	coordinator.deactivate_state(&"jump_rising")
	player.velocity = Vector2.ZERO


func _test_hurtbox_kills_player(player: PlayerComponent, failures: Array[String]) -> void:
	var hurtbox := player.get_node("%Hurtbox")
	
	# 1. 测试普通受击（扣除观测值）
	var old_observation = player.get_observation_value()
	var hitbox = HITBOX_SCRIPT.new()
	hurtbox.receive_hit(hitbox)
	await process_frame
	_expect(not player.is_dead, failures, "Normal hit should not kill player anymore.")
	_expect(player.get_observation_value() < old_observation, failures, "Normal hit should reduce observation value.")
	
	# 2. 测试秒杀受击
	hitbox.set("is_lethal", true)
	player._hit_invulnerable_timer = 0.0 # 清除无敌时间以便测试秒杀
	hurtbox.receive_hit(hitbox)
	await process_frame
	_expect(player.is_dead, failures, "Lethal hit should still kill player.")
	
	hitbox.free()


func _test_death_revive_sequence(player: PlayerComponent, failures: Array[String]) -> void:
	var respawn_position := Vector2(321.0, 654.0)
	await player.play_death_and_revive(respawn_position)

	_expect(not player.is_dead, failures, "Player should not be dead after revive finishes.")
	_expect(player.global_position == respawn_position, failures, "Player should move to respawn position during revive.")
	_expect(player.health_component.current_health > 0, failures, "Player health should be restored after revive.")
	_expect(is_equal_approx(player.body.modulate.a, 1.0), failures, "Player body should be visible after revive.")


func _test_dash_anchors_heading_and_body_scale(player: PlayerComponent, failures: Array[String]) -> void:
	var dash_component := player.get_node("Components/DashComponent") as DashComponent
	player.heading = Vector2.LEFT
	player.body.scale.x = absf(player.body.scale.x)
	player._body_flip_pending = true

	dash_component.start_dash(Vector2.LEFT)

	_expect(player.heading == Vector2.LEFT, failures, "Dash should anchor heading to the dash direction.")
	_expect(player.body.scale.x < 0.0, failures, "Dash should force Body.scale to match the anchored heading.")
	_expect(not player._body_flip_pending, failures, "Dash should clear deferred ground-turn body flipping.")


func _finish(failures: Array[String]) -> void:
	if failures.is_empty():
		print("PLAYER_COMBAT_ANIMATION_RUNTIME_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
