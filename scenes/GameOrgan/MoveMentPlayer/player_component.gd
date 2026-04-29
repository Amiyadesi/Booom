extends CharacterComponent
class_name PlayerComponent
## 组件版玩家 - 使用 CharacterComponents 系统
##
## 与状态机版的区别：
##   - 没有 StateMachine，所有能力由独立组件实现
##   - 组件 self_driven=false，由 Character 统一驱动 delta
##   - 支持时间免疫：重写 _get_physics_delta 传入补偿 delta
##
## 场景结构：
##   CharacterBody2D (player_component.gd)
##     ├── Body (%Body)
##     │   ├── Sprite2D
##     │   ├── HealthComponent (%HealthComponent)
##     │   └── HurtboxComponent
##     ├── CollisionShape2D
##     ├── AnimationPlayer
##     ├── InputComponent       (self_driven=false)
##     ├── GravityComponent     (self_driven=false)
##     ├── MoveComponent        (self_driven=false)
##     ├── JumpComponent        (self_driven=false)
##     ├── DashComponent        (self_driven=false)
##     ├── WallClimbComponent   (self_driven=false)
##     └── AnimationComponent   (self_driven=false)


const HEALTH_COMPONENT_SCRIPT := preload("uid://dkmasl50w1ywq")
const DEFAULT_PULLBACK_STEPS: int = 18
const DEATH_SQUASH_SCALE := Vector2(1.45, 0.18)
const DEATH_FLASH_COLOR := Color(1.0, 0.32, 0.32, 1.0)
const DEFAULT_SPRITE_VISUAL_HEIGHT: float = 32.0
const DEFAULT_OBSERVATION_VALUE: float = 1.0
const MAIN_VIEWPORT_VISIBILITY_NONE := 0
const LETHAL_HIT_DAMAGE := 999999

signal died
signal pause_pressed


@onready var canying_component: CanyingComponent = %CanyingComponent
@onready var health_component: HealthComponent = %HealthComponent
@onready var animation_component: AnimationComponent = %AnimationComponent
@onready var sprite_2d: Sprite2D = %Sprite2D
@onready var error_vfx: Sprite2D = %ErrorVfx
@onready var attack_box: Area2D = %AttackBox
@onready var hurtbox: Area2D = %Hurtbox
@onready var observation_progress_bar: ProgressBar = $CanvasLayer/ProgressBar
@onready var main_viewport_visibility: Node = %MainViewportVisibility2D
@onready var offscreen_projection: Control = %OffscreenProjection
@onready var projection_viewport: SubViewport = %ProjectionViewport
@onready var projection_camera: Camera2D = %ProjectionCamera

@export_group("Observation")
@export_range(0.1, 20.0, 0.1, "suffix:s") var offscreen_survival_seconds: float = 4.5
@export_range(0.1, 20.0, 0.1, "suffix:s") var observation_recover_seconds: float = 1.4
@export_range(0.0,1.0,0.01) var offscreen_projection_visible_threshold: float = 0.95
@export_range(0.0, 1.0, 0.01) var max_error_shake_power: float = 0.08
@export_range(0.0, 1.0, 0.01) var max_error_color_rate: float = 0.025
@export_range(0.0, 1.0, 0.01) var error_vfx_visible_threshold: float = 0.02
@export var observation_zero_kills_player: bool = true

@export_group("Offscreen Projection")
@export var show_offscreen_projection: bool = true
@export var offscreen_projection_size: Vector2 = Vector2(180.0, 92.0)
@export var offscreen_projection_margin: Vector2 = Vector2(18.0, 18.0)

var _default_sprite_position: Vector2 = Vector2.ZERO
var _default_sprite_modulate: Color = Color.WHITE
var _default_body_modulate: Color = Color.WHITE
var _error_vfx_material: ShaderMaterial
var _is_observed: bool = true
var _observation_value: float = DEFAULT_OBSERVATION_VALUE
var _body_flip_pending: bool = false
var _dash_heading_locked: bool = false
## 是否已死亡
var is_dead: bool = false
var can_pause:bool = true

#region 生命周期

func _ready() -> void:
	_setup_component_watchers()
	_refresh_components_cache()
	if body != null:
		_default_body_modulate = body.modulate
	if sprite_2d != null:
		_default_sprite_position = sprite_2d.position
		_default_sprite_modulate = sprite_2d.modulate
	if canying_component:
		var dash_component = get_component(DashComponent) as DashComponent
		if dash_component != null:
			dash_component.dash_started.connect(_on_dash_start)
			dash_component.dash_ended.connect(_on_dash_end)
	if health_component != null and not health_component.died.is_connected(_on_died):
		health_component.died.connect(_on_died)
	attack_box.connect("hit_landed", _on_attack_box_hit_landed)
	animation_component.animation_finished.connect(_on_animation_finished)
	_setup_observation()

#endregion

func _process(delta: float) -> void:
	super._process(delta)
	tick_observation(delta)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_on_floor() and _body_flip_pending:
		_body_flip_pending = false
		super._update_body_scale()


func _on_dash_start(dash_direction: Vector2) -> void:
	_anchor_heading_to_dash(dash_direction)
	canying_component.set_enable(true)

func _on_dash_end() -> void:
	_dash_heading_locked = false
	canying_component.set_enable(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") && can_pause:
		pause_pressed.emit()

#region 死亡

func _on_died() -> void:
	if is_dead: return
	is_dead = true
	freeze()
	died.emit()


func receive_hit(_hitbox: Area2D) -> void:
	if is_dead:
		return
	health_component.damage(LETHAL_HIT_DAMAGE)


func set_attack_active(active: bool) -> void:
	attack_box.monitoring = active


func _on_attack_box_hit_landed(_hurtbox: Area2D) -> void:
	animation_component.play_attack()

#func die() -> void:
	### 外部调用死亡（如掉入深渊）
	#var health := get_node_or_null("%HealthComponent") as HealthComponent
	#if health:
		#health.damage(health.max_health)
	#else:
		#_on_died()





func play_death_and_revive(respawn_position: Vector2) -> void:
	await play_death_animation()
	global_position = respawn_position
	reset_observation()
	await play_revive_animation()
	health_component.revive(true)
	is_dead = false
	set_paused(false)


func play_death_animation() -> void:
	animation_component.enabled = true
	if animation_component.play_death():
		await animation_component.animation_finished


func play_revive_animation() -> void:
	if animation_component.play_revive():
		await animation_component.animation_finished
	_apply_observation_feedback()


func pullback_to_position(target_position: Vector2, steps: int = DEFAULT_PULLBACK_STEPS) -> void:
	var start_position := global_position
	for step in range(maxi(steps, 1)):
		var t := float(step + 1) / float(maxi(steps, 1))
		var eased := 1.0 - pow(1.0 - t, 2.0)
		global_position = start_position.lerp(target_position, eased)
		await get_tree().process_frame
	global_position = target_position
	velocity = Vector2.ZERO


#endregion

#region 观测倒计时

func set_observed(observed: bool) -> void:
	_is_observed = observed
	_apply_observation_feedback()


func get_observation_value() -> float:
	return _observation_value


func reset_observation() -> void:
	_observation_value = DEFAULT_OBSERVATION_VALUE
	_apply_observation_feedback()


func tick_observation(delta: float) -> void:
	if is_dead:
		return
	var duration := observation_recover_seconds if _is_observed else offscreen_survival_seconds
	if duration <= 0.0:
		return
	var direction := 1.0 if _is_observed else -1.0
	_observation_value = clampf(_observation_value + direction * delta / duration, 0.0, 1.0)
	_apply_observation_feedback()
	if observation_zero_kills_player and is_zero_approx(_observation_value):
		_on_died()


func _setup_observation() -> void:
	_setup_error_vfx_material()
	_setup_projection_viewport()
	if main_viewport_visibility != null:
		main_viewport_visibility.visibility_state_changed.connect(_on_main_viewport_visibility_changed)
		_apply_main_viewport_visibility(main_viewport_visibility.get_visibility_state())
	reset_observation()


func _setup_error_vfx_material() -> void:
	if error_vfx == null:
		return
	_error_vfx_material = error_vfx.material as ShaderMaterial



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
	if observation_progress_bar != null:
		observation_progress_bar.max_value = 1.0
		observation_progress_bar.value = _observation_value

	var instability := 1.0 - _observation_value
	if _error_vfx_material != null:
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
	var projection_size := offscreen_projection_size
	offscreen_projection.size = projection_size
	offscreen_projection.position = Vector2(
		maxf(offscreen_projection_margin.x, viewport_size.x - projection_size.x - offscreen_projection_margin.x),
		offscreen_projection_margin.y
	)

#endregion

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
	return animation_component != null \
		and animation_component.current_priority == AnimationComponent.Priority.CHANGE_DIR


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

func get_component_data() -> Dictionary:
	return get_all_component_data().merged({
		"is_dead": is_dead,
		"heading": heading,
		"velocity": velocity,
		"is_on_floor": is_on_floor(),
		"is_observed": _is_observed,
		"observation_value": _observation_value,
	})
