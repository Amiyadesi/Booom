extends CharacterComponent
class_name PlayerComponent

## 玩家组件 - 核心逻辑
## 
## 职责：
## - 观测值 (Observation) 生命周期管理
## - 对话期间的输入锁定
## - 激光、冲刺、死亡/复活动画协调

#region 信号
signal died
signal pause_pressed
#endregion

#region 常量
const DEFAULT_OBSERVATION_VALUE: float = 1.0
const MAIN_VIEWPORT_VISIBILITY_NONE := 0
const LETHAL_HIT_DAMAGE := 999999
const DEFAULT_PULLBACK_STEPS: int = 18
#endregion

#region 节点引用
@onready var canying_component: CanyingComponent = %CanyingComponent
@onready var health_component: HealthComponent = %HealthComponent
@onready var animation_component: AnimationComponent = %AnimationComponent
@onready var sprite_2d: Sprite2D = %Sprite2D
@onready var error_vfx: Sprite2D = %ErrorVfx
@onready var attack_box: Area2D = %AttackBox
@onready var hurtbox: Area2D = %Hurtbox
@onready var player_laser: LaserBeam2D = %PlayerLaserBeam
@onready var observation_progress_bar: ColorRect = $CanvasLayer/ProgressBar
@onready var main_viewport_visibility: Node = %MainViewportVisibility2D
@onready var offscreen_projection: Control = %OffscreenProjection
@onready var projection_viewport: SubViewport = %ProjectionViewport
@onready var projection_camera: Camera2D = %ProjectionCamera
#endregion

#region 导出参数
@export_group("Observation")
@export_range(0.1, 20.0, 0.1, "suffix:s") var offscreen_survival_seconds: float = 4.5
@export_range(0.1, 20.0, 0.1, "suffix:s") var observation_recover_seconds: float = 1.4
@export_range(0.0,1.0,0.01) var offscreen_projection_visible_threshold: float = 0.95
@export_range(0.0, 1.0, 0.01) var max_error_shake_power: float = 0.08
@export_range(0.0, 1.0, 0.01) var max_error_color_rate: float = 0.025
@export var observation_zero_kills_player: bool = true

@export_group("Combat")
@export_range(0.0, 5.0, 0.1, "suffix:s") var hit_invulnerable_seconds: float = 0.8

@export_group("Laser")
@export var laser_source_offset: Vector2 = Vector2(0.0, -26.0)
@export_range(0.0, 1.0, 0.01) var laser_observation_cost_per_second: float = 0.18

@export_group("Offscreen Projection")
@export var show_offscreen_projection: bool = true
@export var offscreen_projection_size: Vector2 = Vector2(180, 92)
@export var offscreen_projection_margin: Vector2 = Vector2(18, 18)

@export_group("Camera")
@export_range(0.0, 20.0, 0.1, "suffix:s") var camera_pause_seal_default_seconds: float = 3.0
#endregion

#region 运行时变量
var is_dead: bool = false
var can_pause: bool = true

var _observation_value: float = DEFAULT_OBSERVATION_VALUE
var _is_observed: bool = true
var _hit_invulnerable_timer: float = 0.0
var _camera_pause_seal_timer: float = 0.0
var _camera_pause_sealed: bool = false
var _input_locked_by_dialogue: bool = false
var _body_flip_pending: bool = false
var _dash_heading_locked: bool = false

var _default_sprite_modulate: Color = Color.WHITE
var _error_vfx_material: ShaderMaterial
var _observation_ball_material: ShaderMaterial
#endregion

#region 生命周期
func _ready() -> void:
	add_to_group("player")
	_refresh_components_cache()
	
	if sprite_2d:
		_default_sprite_modulate = sprite_2d.modulate
	
	_setup_observation()
	_setup_dialogue_locking()
	
	if health_component:
		health_component.died.connect(_on_died)
	
	animation_component.animation_finished.connect(_on_animation_finished)


func _process(delta: float) -> void:
	super._process(delta)
	if is_dead: return
	
	_tick_camera_pause_seal(delta)
	_tick_hit_invulnerable(delta)
	_tick_observation(delta)
	_tick_player_laser(delta)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not is_on_floor() and _body_flip_pending:
		_body_flip_pending = false
		super._update_body_scale()
#endregion

#region 战斗与受伤
func receive_hit(hitbox: Area2D) -> void:
	if is_dead or _hit_invulnerable_timer > 0.0: return
	
	# 秒杀检查
	if hitbox.get("is_lethal") == true or (hitbox.has_method("is_lethal") and hitbox.call("is_lethal")):
		health_component.damage(LETHAL_HIT_DAMAGE)
		return
	
	# 普通伤害扣除观测值 (1点伤害 = 0.15观测值)
	var dmg = float(hitbox.get("damage") if hitbox.get("damage") else 1) * 0.15
	spend_observation(dmg)
	
	_hit_invulnerable_timer = hit_invulnerable_seconds
	_play_hit_feedback()


func _tick_hit_invulnerable(delta: float) -> void:
	_hit_invulnerable_timer = maxf(0.0, _hit_invulnerable_timer - delta)
	if sprite_2d:
		sprite_2d.modulate.a = (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.06)) if _hit_invulnerable_timer > 0.0 else 1.0


func _play_hit_feedback() -> void:
	var tween = create_tween()
	tween.tween_property(sprite_2d, "modulate", Color.RED, 0.1)
	tween.tween_property(sprite_2d, "modulate", _default_sprite_modulate, 0.1)


func _on_died() -> void:
	if is_dead: return
	is_dead = true
	freeze()
	died.emit()
#endregion

#region 观测系统
func _setup_observation() -> void:
	if error_vfx: _error_vfx_material = error_vfx.material as ShaderMaterial
	if observation_progress_bar: _observation_ball_material = observation_progress_bar.material as ShaderMaterial
	
	if main_viewport_visibility:
		main_viewport_visibility.visibility_state_changed.connect(func(s, _p): _is_observed = (s != MAIN_VIEWPORT_VISIBILITY_NONE))
	
	reset_observation()


func reset_observation() -> void:
	_observation_value = DEFAULT_OBSERVATION_VALUE
	_apply_observation_visuals()


func spend_observation(amount: float) -> bool:
	_observation_value = clampf(_observation_value - amount, 0.0, 1.0)
	_apply_observation_visuals()
	if observation_zero_kills_player and _observation_value <= 0.0: _on_died()
	return _observation_value > 0.0


func _tick_observation(delta: float) -> void:
	var duration = observation_recover_seconds if _is_observed else offscreen_survival_seconds
	var change = (delta / duration) * (1.0 if _is_observed else -1.0)
	_observation_value = clampf(_observation_value + change, 0.0, 1.0)
	_apply_observation_visuals()
	if observation_zero_kills_player and _observation_value <= 0.0: _on_died()


func _apply_observation_visuals() -> void:
	if _observation_ball_material: _observation_ball_material.set_shader_parameter("progress", _observation_value)
	
	var instability = 1.0 - _observation_value
	if _error_vfx_material:
		_error_vfx_material.set_shader_parameter("shake_power", max_error_shake_power * instability)
		_error_vfx_material.set_shader_parameter("shake_color_rate", max_error_color_rate * instability)
	
	_update_offscreen_projection()


func _update_offscreen_projection() -> void:
	if not offscreen_projection: return
	var should_show = show_offscreen_projection and not _is_observed and _observation_value < offscreen_projection_visible_threshold
	offscreen_projection.visible = should_show
	if projection_viewport: 
		projection_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if should_show else SubViewport.UPDATE_DISABLED
	if projection_camera: projection_camera.global_position = global_position
#endregion

#region 对话与输入
func _setup_dialogue_locking() -> void:
	if Engine.has_singleton("DialogueManager"):
		var dm = Engine.get_singleton("DialogueManager")
		dm.dialogue_started.connect(func(_r): _set_input_lock(true))
		dm.got_dialogue.connect(_on_dialogue_line)
		dm.dialogue_ended.connect(func(_r): _set_input_lock(false))


func _on_dialogue_line(line) -> void:
	var interactive = false
	if line.tags:
		for tag in line.tags:
			if tag.to_lower() == "interactive": interactive = true; break
	_set_input_lock(not interactive)


func _set_input_lock(locked: bool) -> void:
	_input_locked_by_dialogue = locked
	var comps = [InputComponent, MoveComponent, JumpComponent, DashComponent, WallClimbComponent]
	for type in comps:
		var c = get_component(type)
		if c: c.enabled = not locked
	if locked:
		velocity = Vector2.ZERO
		if is_on_floor(): animation_component.play_idle()
		if player_laser: player_laser.set_active(false)
#endregion

#region 其他能力与状态
func _tick_player_laser(delta: float) -> void:
	if not player_laser: return
	if is_dead or _input_locked_by_dialogue or not Input.is_action_pressed("laser") or not spend_observation(laser_observation_cost_per_second * delta):
		player_laser.set_active(false)
		return
	var src = global_position + laser_source_offset
	player_laser.set_source(src, get_global_mouse_position() - src)
	player_laser.set_active(true)


func _tick_camera_pause_seal(delta: float) -> void:
	if not _camera_pause_sealed: return
	_camera_pause_seal_timer -= delta
	if _camera_pause_seal_timer <= 0.0: _camera_pause_sealed = false


func can_use_camera_pause() -> bool:
	return can_pause and not _camera_pause_sealed and not _input_locked_by_dialogue


func _on_animation_finished(ani_name: StringName) -> void:
	if animation_component and animation_component.config and ani_name == animation_component.config.change_dir:
		_body_flip_pending = false
		super._update_body_scale()


func get_observation_value() -> float: return _observation_value
#endregion
