extends SceneTree

const PLAYER_SCENE_PATH := "res://scenes/EntityOrgan/Player/player_component.tscn"
const HITBOX_SCRIPT := preload("res://scripts/csharp/ComponentOrgan/Combat/Hitbox2D.cs")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	var player_scene := load(PLAYER_SCENE_PATH) as PackedScene
	_expect(player_scene != null, failures, "Player scene should load.")
	if player_scene == null:
		_finish(failures)
		return

	var player = player_scene.instantiate()
	root.add_child(player)
	await process_frame
	await physics_frame

	await _test_dash_input_signal_connection(player, failures)
	await _test_dash_releases_animation_priority(player, failures)
	await _test_hurtbox_kills_player(player, failures)
	await _test_death_revive_sequence(player, failures)
	await _test_dialogue_lock_keeps_gravity(player, failures)
	await _test_error_vfx_tracks_sprite_frame(player, failures)
	_test_dash_anchors_heading_and_body_scale(player, failures)

	player.queue_free()
	await process_frame
	_finish(failures)


func _test_dash_input_signal_connection(player, failures: Array[String]) -> void:
	var input_component = player.get_node("Components/InputComponent")
	var dash_component = player.get_node("Components/DashComponent")
	player.velocity = Vector2.ZERO
	dash_component.set("is_dashing", false)
	dash_component.set("current_dash_count", dash_component.get("max_dash_count"))
	dash_component.set("can_dash", true)

	input_component.simulate_dash(true)
	await physics_frame

	_expect(dash_component.get("is_dashing"), failures, "InputComponent dash_pressed should reach DashComponent.")
	input_component.simulate_dash(false)
	for _index in range(30):
		await physics_frame
		if not dash_component.get("is_dashing"):
			break

	dash_component.set("current_dash_count", dash_component.get("max_dash_count"))
	dash_component.set("can_dash", true)
	player.velocity = Vector2.ZERO


func _test_dash_releases_animation_priority(player, failures: Array[String]) -> void:
	var animation_component := player.get_node("%AnimationComponent") as AnimationComponent
	var dash_component = player.get_node("Components/DashComponent")
	var coordinator := player.get_node("StateCoordinator") as StateCoordinator
	var gravity_component = player.get_node("Components/GravityComponent")
	var jump_component = player.get_node("Components/JumpComponent")

	jump_component.call("_set_phase", 2)
	player.velocity = Vector2.ZERO
	dash_component.start_dash(Vector2.RIGHT)
	for _index in range(60):
		await physics_frame
		if not dash_component.get("is_dashing") and animation_component.current_priority < 60:
			break

	_expect(not dash_component.get("is_dashing"), failures, "Dash should end after its duration.")
	_expect(animation_component.current_priority < 60, failures, "Dash animation priority should release after dash ends.")
	_expect(gravity_component.call("get_component_data").get("gravity_mode") == "NORMAL", failures, "Air dash should release jump gravity overrides and return to normal gravity.")
	_expect(player.velocity.y < 100.0, failures, "Air dash should keep dash hangtime instead of forcing an immediate fall speed.")
	jump_component.call("release_to_normal_gravity")
	coordinator.deactivate_state(&"jump_falling")
	coordinator.deactivate_state(&"jump_rising")
	player.velocity = Vector2.ZERO


func _test_hurtbox_kills_player(player, failures: Array[String]) -> void:
	var hurtbox = player.get_node("%Hurtbox")
	
	# 1. 测试普通受击（扣除观测值）
	var old_observation = player.get_observation_value()
	var hitbox = HITBOX_SCRIPT.new()
	hurtbox.receive_hit(hitbox)
	await process_frame
	_expect(not player.is_dead, failures, "Normal hit should not kill player anymore.")
	_expect(player.get_observation_value() < old_observation, failures, "Normal hit should reduce observation value.")
	
	# 2. 测试秒杀受击也只通过观测值耗尽触发死亡
	hitbox.set("is_lethal", true)
	player._hit_invulnerable_timer = 0.0 # 清除无敌时间以便测试秒杀
	hurtbox.receive_hit(hitbox)
	await process_frame
	_expect(is_zero_approx(player.get_observation_value()), failures, "Lethal hit should deplete observation value instead of using legacy HP.")
	_expect(player.is_dead, failures, "Lethal hit should still kill player.")
	
	hitbox.free()


func _test_death_revive_sequence(player, failures: Array[String]) -> void:
	var respawn_position := Vector2(321.0, 654.0)
	var revive_state = player.play_death_and_revive(respawn_position)
	if revive_state != null and revive_state.has_signal("completed"):
		await revive_state.completed

	_expect(not player.is_dead, failures, "Player should not be dead after revive finishes.")
	_expect(player.global_position == respawn_position, failures, "Player should move to respawn position during revive.")
	_expect(is_equal_approx(player.get_observation_value(), 1.0), failures, "Player observation value should be restored after revive.")
	_expect(is_equal_approx(player.body.modulate.a, 1.0), failures, "Player body should be visible after revive.")


func _test_dialogue_lock_keeps_gravity(player, failures: Array[String]) -> void:
	var input_component = player.get_node("Components/InputComponent")
	var move_component = player.get_node("Components/MoveComponent")
	var jump_component = player.get_node("Components/JumpComponent")
	var gravity_component = player.get_node("Components/GravityComponent")

	player.is_dead = false
	player.velocity = Vector2(80.0, 0.0)
	gravity_component.call("set_mode", 0)
	player.set_dialogue_control_locked(true)

	_expect(not input_component.enabled, failures, "Dialogue lock should disable player input.")
	_expect(move_component.enabled, failures, "Dialogue lock should leave MoveComponent enabled for deceleration.")
	_expect(jump_component.enabled, failures, "Dialogue lock should leave JumpComponent enabled for airborne state resolution.")
	_expect(gravity_component.enabled, failures, "Dialogue lock should leave GravityComponent enabled.")
	_expect(is_equal_approx(player.velocity.x, 80.0), failures, "Dialogue lock should not zero player velocity.")

	gravity_component.physics_tick(0.1)
	_expect(player.velocity.y > 0.0, failures, "Gravity should still pull the player down while dialogue locks input.")
	player.set_dialogue_control_locked(false)
	player.velocity = Vector2.ZERO
	await process_frame


func _test_error_vfx_tracks_sprite_frame(player, failures: Array[String]) -> void:
	var sprite := player.get_node("%Sprite2D") as Sprite2D
	var error_vfx := player.get_node("%ErrorVfx") as Sprite2D
	_expect(sprite != null, failures, "Player should expose Sprite2D for ErrorVfx sync runtime test.")
	_expect(error_vfx != null, failures, "Player should expose ErrorVfx for sync runtime test.")
	if sprite == null or error_vfx == null:
		return

	player.is_dead = false
	sprite.frame = 5
	sprite.flip_h = true
	sprite.flip_v = false
	await process_frame

	_expect(error_vfx.texture == sprite.texture, failures, "ErrorVfx should use the same texture as the current player sprite.")
	_expect(error_vfx.frame == sprite.frame, failures, "ErrorVfx should follow the current player sprite frame.")
	_expect(error_vfx.hframes == sprite.hframes and error_vfx.vframes == sprite.vframes, failures, "ErrorVfx should follow the current player sprite sheet layout.")
	_expect(error_vfx.flip_h == sprite.flip_h and error_vfx.flip_v == sprite.flip_v, failures, "ErrorVfx should follow the current player sprite flip state.")


func _test_dash_anchors_heading_and_body_scale(player, failures: Array[String]) -> void:
	var dash_component = player.get_node("Components/DashComponent")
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
