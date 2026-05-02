extends CharacterComponent
class_name PlayerComponent

signal died
signal pause_pressed

const DEFAULT_OBSERVATION_VALUE := 1.0
const DEFAULT_PULLBACK_STEPS := 18
const MAIN_VIEWPORT_VISIBILITY_NONE := 0
const LETHAL_HIT_DAMAGE := 999999

@export_group("Observation")
@export_range(0.1, 20.0, 0.1, "suffix:s") var offscreen_survival_seconds: float = 4.5
@export_range(0.1, 20.0, 0.1, "suffix:s") var observation_recover_seconds: float = 1.4
@export_range(0.0, 1.0, 0.01) var offscreen_projection_visible_threshold: float = 0.95
@export_range(0.0, 1.0, 0.01) var max_error_shake_power: float = 0.08
@export_range(0.0, 1.0, 0.01) var max_error_color_rate: float = 0.025
@export var observation_zero_kills_player := true

@export_group("Combat")
@export_range(0.0, 5.0, 0.1, "suffix:s") var hit_invulnerable_seconds: float = 0.8

@export_group("Laser")
@export var laser_source_offset := Vector2(0.0, -26.0)
@export_range(0.0, 1.0, 0.01) var laser_observation_cost_per_second: float = 0.18

@export_group("Offscreen Projection")
@export var show_offscreen_projection := true
@export var offscreen_projection_size := Vector2(180.0, 92.0)
@export var offscreen_projection_margin := Vector2(18.0, 18.0)

@export_group("Camera Pause Seal")
@export_range(0.0, 20.0, 0.1, "suffix:s") var camera_pause_seal_default_seconds: float = 3.0

var is_dead := false
var can_pause := true

var _is_observed := true
var _observation_value := DEFAULT_OBSERVATION_VALUE
var _hit_invulnerable_timer := 0.0
var _camera_pause_seal_timer := 0.0
var _camera_pause_sealed := false
var _input_locked_by_dialogue := false
var _body_flip_pending := false
var _dash_heading_locked := false
var _default_sprite_modulate := Color.WHITE
var _error_vfx_material: ShaderMaterial
var _observation_ball_material: ShaderMaterial

@onready var canying_component: CanyingComponent = %CanyingComponent
@onready var health_component: HealthComponent = %HealthComponent
@onready var animation_component: AnimationComponent = %AnimationComponent
@onready var sprite_2d: Sprite2D = %Sprite2D
@onready var error_vfx: Sprite2D = %ErrorVfx
@onready var attack_box: Area2D = %AttackBox
@onready var player_laser: LaserBeam2D = %PlayerLaserBeam
@onready var observation_progress_bar: ColorRect = $CanvasLayer/ProgressBar
@onready var main_viewport_visibility: Node = %MainViewportVisibility2D
@onready var offscreen_projection: Control = %OffscreenProjection
@onready var projection_viewport: SubViewport = %ProjectionViewport
@onready var projection_camera: Camera2D = %ProjectionCamera


func _ready() -> void:
	add_to_group("player")
	_setup_component_watchers()
	_refresh_components_cache()

	if sprite_2d != null:
		_default_sprite_modulate = sprite_2d.modulate

	var dash_component := get_component(DashComponent) as DashComponent
	if dash_component != null:
		dash_component.dash_started.connect(_on_dash_start)
		dash_component.dash_ended.connect(_on_dash_end)

	if health_component != null and not health_component.died.is_connected(_on_died):
		health_component.died.connect(_on_died)
	var attack_hit_callable := Callable(self, "_on_attack_box_hit_landed")
	if attack_box != null and not attack_box.is_connected("hit_landed", attack_hit_callable):
		attack_box.connect("hit_landed", attack_hit_callable)
	if animation_component != null and not animation_component.animation_finished.is_connected(_on_animation_finished):
		animation_component.animation_finished.connect(_on_animation_finished)

	_setup_observation()
	_setup_dialogue_locking()


func _process(delta: float) -> void:
	super._process(delta)
	if is_dead:
		return
	_tick_camera_pause_seal(delta)
	_tick_hit_invulnerable(delta)
	tick_observation(delta)
	_tick_player_laser(delta)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_on_floor() and _body_flip_pending:
		_body_flip_pending = false
		super._update_body_scale()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and can_use_camera_pause():
		pause_pressed.emit()


#region Dialogue lock
func _setup_dialogue_locking() -> void:
	if not Engine.has_singleton("DialogueManager"):
		return
	var dm = Engine.get_singleton("DialogueManager")
	dm.dialogue_started.connect(_on_dialogue_started)
	dm.got_dialogue.connect(_on_got_dialogue)
	dm.dialogue_ended.connect(_on_dialogue_ended)


func _on_dialogue_started(_resource) -> void:
	_set_dialogue_input_lock(true)


func _on_got_dialogue(line) -> void:
	var interactive := false
	if line != null and line.tags != null:
		for tag in line.tags:
			if str(tag).to_lower() == "interactive":
				interactive = true
				break
	_set_dialogue_input_lock(not interactive)


func _on_dialogue_ended(_resource) -> void:
	_set_dialogue_input_lock(false)


func _set_dialogue_input_lock(locked: bool) -> void:
	if _input_locked_by_dialogue == locked:
		return
	_input_locked_by_dialogue = locked

	for type in [InputComponent, MoveComponent, JumpComponent, DashComponent, WallClimbComponent]:
		var comp = get_component(type)
		if comp != null:
			comp.enabled = not locked

	if locked:
		velocity = Vector2.ZERO
		if is_on_floor() and animation_component != null:
			animation_component.play_idle()
		if player_laser != null:
			player_laser.set_active(false)
#endregion


#region Damage and death
func receive_hit(hitbox: Area2D) -> void:
	if is_dead or _hit_invulnerable_timer > 0.0:
		return

	if _is_lethal_hitbox(hitbox):
		if health_component != null:
			health_component.damage(LETHAL_HIT_DAMAGE)
		return

	spend_observation(float(_get_hitbox_damage(hitbox)) * 0.15)
	_hit_invulnerable_timer = hit_invulnerable_seconds
	_play_hit_feedback()


func set_attack_active(active: bool) -> void:
	if attack_box != null:
		attack_box.monitoring = active


func play_death_and_revive(respawn_position: Vector2) -> void:
	await play_death_animation()
	global_position = respawn_position
	reset_observation()
	await play_revive_animation()
	if health_component != null:
		health_component.revive(true)
	is_dead = false
	set_paused(false)


func play_death_animation() -> void:
	if animation_component == null:
		return
	animation_component.enabled = true
	if animation_component.play_death():
		await animation_component.animation_finished


func play_revive_animation() -> void:
	if animation_component != null and animation_component.play_revive():
		await animation_component.animation_finished
	_apply_observation_feedback()


func pullback_to_position(target_position: Vector2, steps: int = DEFAULT_PULLBACK_STEPS) -> void:
	var start_position := global_position
	var count := maxi(steps, 1)
	for step in range(count):
		var t := float(step + 1) / float(count)
		global_position = start_position.lerp(target_position, 1.0 - pow(1.0 - t, 2.0))
		await get_tree().process_frame
	global_position = target_position
	velocity = Vector2.ZERO


func _on_died() -> void:
	if is_dead:
		return
	is_dead = true
	if player_laser != null:
		player_laser.set_active(false)
	freeze()
	died.emit()


func _tick_hit_invulnerable(delta: float) -> void:
	_hit_invulnerable_timer = maxf(0.0, _hit_invulnerable_timer - delta)
	if sprite_2d == null:
		return
	sprite_2d.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * TAU * 10.0) if _hit_invulnerable_timer > 0.0 else 1.0


func _play_hit_feedback() -> void:
	if sprite_2d == null:
		return
	var tween := create_tween()
	tween.tween_property(sprite_2d, "modulate", Color.RED, 0.1)
	tween.tween_property(sprite_2d, "modulate", _default_sprite_modulate, 0.1)


func _get_hitbox_damage(hitbox: Area2D) -> int:
	if hitbox == null:
		return 1
	var damage_value = hitbox.get("damage")
	return maxi(int(damage_value) if damage_value != null else 1, 1)


func _is_lethal_hitbox(hitbox: Area2D) -> bool:
	if hitbox == null:
		return false
	if hitbox.has_method("is_lethal"):
		return bool(hitbox.call("is_lethal"))
	return hitbox.get("is_lethal") == true


func _on_attack_box_hit_landed(_hurtbox: Area2D) -> void:
	if animation_component != null:
		animation_component.play_attack()
#endregion


#region Observation
func set_observed(observed: bool) -> void:
	_is_observed = observed
	_apply_observation_feedback()


func get_observation_value() -> float:
	return _observation_value


func reset_observation() -> void:
	_observation_value = DEFAULT_OBSERVATION_VALUE
	_apply_observation_feedback()


func spend_observation(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if _observation_value <= 0.0:
		return false
	_observation_value = clampf(_observation_value - amount, 0.0, 1.0)
	_apply_observation_feedback()
	if observation_zero_kills_player and is_zero_approx(_observation_value):
		_on_died()
	return _observation_value > 0.0


func tick_observation(delta: float) -> void:
	var duration := observation_recover_seconds if _is_observed else offscreen_survival_seconds
	if is_dead or duration <= 0.0:
		return
	var direction := 1.0 if _is_observed else -1.0
	_observation_value = clampf(_observation_value + direction * delta / duration, 0.0, 1.0)
	_apply_observation_feedback()
	if observation_zero_kills_player and is_zero_approx(_observation_value):
		_on_died()


func _setup_observation() -> void:
	_error_vfx_material = error_vfx.material as ShaderMaterial if error_vfx != null else null
	_observation_ball_material = observation_progress_bar.material as ShaderMaterial if observation_progress_bar != null else null
	_setup_projection_viewport()
	if main_viewport_visibility != null:
		main_viewport_visibility.visibility_state_changed.connect(_on_main_viewport_visibility_changed)
		_apply_main_viewport_visibility(main_viewport_visibility.get_visibility_state())
	reset_observation()


func _setup_projection_viewport() -> void:
	if projection_viewport != null:
		projection_viewport.world_2d = get_viewport().world_2d
		projection_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if projection_camera != null:
		projection_camera.enabled = true
		projection_camera.zoom = Vector2.ONE
	_update_projection_layout()


func _on_main_viewport_visibility_changed(state: int, _previous_state: int) -> void:
	_apply_main_viewport_visibility(state)


func _apply_main_viewport_visibility(state: int) -> void:
	set_observed(state != MAIN_VIEWPORT_VISIBILITY_NONE)


func _apply_observation_feedback() -> void:
	if _observation_ball_material != null:
		_observation_ball_material.set_shader_parameter("progress", _observation_value)
	if _error_vfx_material != null:
		var instability := 1.0 - _observation_value
		_set_error_feedback(max_error_shake_power * instability, max_error_color_rate * instability)
	_update_offscreen_projection()


func _update_offscreen_projection() -> void:
	if offscreen_projection == null:
		return
	_update_projection_layout()
	var should_show := show_offscreen_projection and not _is_observed and _observation_value < offscreen_projection_visible_threshold
	offscreen_projection.visible = should_show
	if projection_viewport != null:
		projection_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if should_show else SubViewport.UPDATE_DISABLED
	if projection_camera != null:
		projection_camera.global_position = global_position


func _update_projection_layout() -> void:
	if offscreen_projection == null:
		return
	var viewport_size := get_viewport_rect().size
	offscreen_projection.size = offscreen_projection_size
	offscreen_projection.position = Vector2(
		maxf(offscreen_projection_margin.x, viewport_size.x - offscreen_projection_size.x - offscreen_projection_margin.x),
		offscreen_projection_margin.y
	)
#endregion


#region Camera pause seal
func seal_camera_pause(seconds: float = -1.0) -> void:
	var duration := camera_pause_seal_default_seconds if seconds < 0.0 else seconds
	_camera_pause_seal_timer = maxf(_camera_pause_seal_timer, duration)
	_camera_pause_sealed = true


func clear_camera_pause_seal() -> void:
	_camera_pause_seal_timer = 0.0
	_camera_pause_sealed = false


func is_camera_pause_sealed() -> bool:
	return _camera_pause_sealed


func can_use_camera_pause() -> bool:
	return can_pause and not _camera_pause_sealed and not _input_locked_by_dialogue


func _tick_camera_pause_seal(delta: float) -> void:
	if not _camera_pause_sealed:
		return
	_camera_pause_seal_timer -= delta
	if _camera_pause_seal_timer <= 0.0:
		clear_camera_pause_seal()
#endregion


#region Laser and animation helpers
func _tick_player_laser(delta: float) -> void:
	if player_laser == null:
		return
	if is_dead or _input_locked_by_dialogue or not Input.is_action_pressed("laser"):
		player_laser.set_active(false)
		return
	if not spend_observation(laser_observation_cost_per_second * delta):
		player_laser.set_active(false)
		return
	var source := global_position + laser_source_offset
	player_laser.set_source(source, get_global_mouse_position() - source)
	player_laser.set_active(true)


func _on_dash_start(dash_direction: Vector2) -> void:
	_anchor_heading_to_dash(dash_direction)
	if canying_component != null:
		canying_component.set_enable(true)


func _on_dash_end() -> void:
	_dash_heading_locked = false
	if canying_component != null:
		canying_component.set_enable(false)


func _update_body_scale() -> void:
	if _dash_heading_locked:
		_body_flip_pending = false
		super._update_body_scale()
		return
	if is_on_floor() and _is_playing_ground_turn_animation():
		_body_flip_pending = true
		return
	_body_flip_pending = false
	super._update_body_scale()


func _on_animation_finished(ani_name: StringName) -> void:
	if animation_component != null and animation_component.config != null and ani_name == animation_component.config.change_dir:
		_body_flip_pending = false
		super._update_body_scale()


func _is_playing_ground_turn_animation() -> bool:
	return animation_component != null and animation_component.current_priority == AnimationComponent.Priority.CHANGE_DIR


func _anchor_heading_to_dash(dash_direction: Vector2) -> void:
	_dash_heading_locked = true
	_body_flip_pending = false
	if not is_zero_approx(dash_direction.x):
		heading = Vector2.RIGHT if dash_direction.x > 0.0 else Vector2.LEFT
	super._update_body_scale()


func _set_error_feedback(shake_power: float, color_rate: float) -> void:
	if _error_vfx_material == null:
		return
	_error_vfx_material.set_shader_parameter("shake_power", shake_power)
	_error_vfx_material.set_shader_parameter("shake_color_rate", color_rate)
#endregion


func get_component_data() -> Dictionary:
	return get_all_component_data().merged({
		"is_dead": is_dead,
		"heading": heading,
		"velocity": velocity,
		"is_on_floor": is_on_floor(),
		"is_observed": _is_observed,
		"observation_value": _observation_value,
	})
