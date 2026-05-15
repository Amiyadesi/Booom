extends Node2D
class_name PolygonBoss

#region 信号区：Boss 向房间 / UI / 其他系统发出的事件
signal health_changed(current_health: int, max_health: int)
signal phase_changed(phase: int)
signal boss_defeated
signal boss_hit_ignored(global_position: Vector2)
signal boss_damaged(global_position: Vector2, amount: int)
signal boss_appeared
signal boss_pre_attack
signal boss_dash_started
signal boss_laser_started
signal boss_death_started

signal phase3_camera_hijack_started
signal phase3_arena_open_requested
signal phase3_escape_started
signal phase3_boss_stuck_at_camera_border(global_position: Vector2)
signal phase3_boss_unstuck
signal phase3_shockwave_fired(global_position: Vector2, radius: float)
signal camera_pause_seal_requested(duration: float)
#endregion

#region 通用参数区：血量、场地、移动、受击间隔
@export var max_health: int = 90
@export var contact_damage: int = 1
@export var contact_hit_interval: float = 0.5
@export var arena_rect: Rect2 = Rect2(64.0, 64.0, 1152.0, 592.0)
@export_range(40.0, 900.0, 5.0) var phase_1_speed: float = 96.0
@export_range(40.0, 900.0, 5.0) var phase_2_speed: float = 300.0
@export_range(40.0, 900.0, 5.0) var phase_3_speed: float = 185.0
@export_range(0.0, 0.6, 0.01) var phase_speed_growth_per_phase: float = 0.12
@export_range(0.02, 1.0, 0.01, "suffix:s") var damage_interval: float = 0.16

@export var force_invulnerable: bool = false

@export_group("Activation")
@export var is_activated: bool = false

func activate() -> void:
	set_activated(true)

func deactivate() -> void:
	set_activated(false)

func set_activated(active: bool) -> void:
	var was_activated := is_activated
	is_activated = active
	_last_pos = global_position
	if not is_activated:
		_attack_mode = ATTACK_NONE
		_dash_state = DASH_NONE
		_shape_mode = SHAPE_NORMAL
		_stop_laser_now()
		_hide_warning_lines()
		_hide_dash_warning_line()
		set_contact_damage_enabled(false)
	else:
		if not was_activated:
			boss_appeared.emit()
		_set_next_attack_cooldown()

#endregion

#region 形状参数区：顶点数、炫彩、蠕动、受击抽动

@export_group("Shape")
@export var phase_1_vertices: int = 7
@export var phase_2_vertices: int = 9
@export var phase_3_vertices: int = 13
@export_range(24.0, 180.0, 1.0) var body_radius: float = 64.0
@export_range(0.1, 1.0, 0.01) var core_radius_ratio: float = 0.43
@export_range(0.0, 48.0, 1.0) var wobble_radius: float = 13.0
@export_range(0.05, 1.5, 0.01, "suffix:s") var wobble_tween_seconds: float = 0.26
@export_range(0.0, 3.0, 0.01) var rainbow_speed: float = 0.48
@export_range(0.0, 1.0, 0.01) var rainbow_saturation: float = 0.78
@export_range(0.0, 1.0, 0.01) var rainbow_value: float = 1.0
@export_range(0.0, 1.0, 0.01) var body_alpha: float = 0.92
@export_range(0.0, 1.0, 0.01) var core_alpha: float = 0.95
@export_range(0.0, 0.4, 0.01) var hit_twitch_power: float = 0.16
@export_range(0.03, 0.6, 0.01, "suffix:s") var hit_twitch_seconds: float = 0.18

@export_group("Collision Offsets")
@export var hurtbox_offset: Vector2 = Vector2.ZERO
@export var hitbox_offset: Vector2 = Vector2.ZERO

@export_group("Dynamic Wobble")
@export_range(0.3, 3.0, 0.05) var wobble_idle_multiplier: float = 1.25
@export_range(0.1, 1.0, 0.05) var wobble_moving_multiplier: float = 0.45
@export_range(0.0, 0.4, 0.01) var wobble_phase_acceleration: float = 0.10
#endregion

#region 二阶段视口环绕 / 冲刺参数区
@export_group("Phase 2 Viewport Orbit")
@export_range(0.0, 768.0, 1.0) var phase_2_viewport_orbit_margin: float = 128.0
@export var phase_2_viewport_orbit_offset: Vector2 = Vector2.ZERO
@export_range(0.1, 8.0, 0.05) var phase_2_viewport_orbit_angular_speed: float = 1.15

@export_group("Phase 2 Dash")
@export_range(0.05, 1.5, 0.01, "suffix:s") var dash_pre_aim_seconds: float = 0.95
@export_range(0.2, 4.0, 0.01, "suffix:s") var dash_seconds: float = 2.20
@export_range(0.05, 2.0, 0.01, "suffix:s") var dash_recover_seconds: float = 1.50
@export_range(100.0, 1800.0, 10.0) var dash_speed: float = 640.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var dash_min_seconds: float = 0.22
@export_range(0.0, 512.0, 1.0) var dash_outside_viewport_margin: float = 96.0

@export_range(1, 5, 1) var phase_2_dash_combo_count: int = 2
@export_range(0.1, 6.0, 0.05, "suffix:s") var phase_2_dash_rest_seconds: float = 4.00
@export_range(0.0, 4.0, 0.05, "suffix:s") var phase_2_dash_rest_variance_seconds: float = 2.00
@export_range(0.03, 1.0, 0.01, "suffix:s") var phase_2_prepare_shot_interval: float = 0.34
@export_range(0.0, 1.0, 0.01, "suffix:s") var phase_2_dash_commit_silence_seconds: float = 0.38

@export_range(0.2, 5.0, 0.1) var dash_nose_multiplier: float = 1.75
@export_range(0.2, 4.0, 0.1) var dash_tail_multiplier: float = 1.15
@export_range(0.1, 2.0, 0.05) var dash_width_multiplier: float = 0.78
#endregion

#region 攻击参数区：激光扫描、弹幕、场景引用
@export_group("Attacks")
@export var projectile_scene: PackedScene
@export var laser_scene: PackedScene
@export_range(0.15, 8.0, 0.05, "suffix:s") var attack_cooldown_phase_1: float = 2.50
@export_range(0.15, 8.0, 0.05, "suffix:s") var attack_cooldown_phase_2: float = 1.80
@export_range(0.15, 8.0, 0.05, "suffix:s") var attack_cooldown_phase_3: float = 0.95

@export_group("Aimed Laser")
@export_range(0.05, 4.0, 0.01, "suffix:s") var laser_warning_seconds: float = 0.72
@export_range(0.05, 4.0, 0.01, "suffix:s") var rotating_laser_seconds: float = 1.20

@export var slow_down_before_laser: bool = true
@export var stop_movement_while_laser_firing: bool = true
@export_range(0.2, 4.0, 0.05) var laser_slowdown_curve_power: float = 1.35
@export_range(10.0, 180.0, 1.0, "suffix:deg") var scan_laser_arc_degrees: float = 54.0
@export_range(1, 11, 1) var scan_warning_line_count: int = 1
@export_range(0.25, 2.0, 0.05) var phase3_laser_time_scale: float = 0.85

@export_group("Projectiles / 小多边形弹幕")
@export_range(80.0, 900.0, 10.0) var projectile_speed_phase_1: float = 205.0
@export_range(80.0, 900.0, 10.0) var projectile_speed_phase_2: float = 250.0
@export_range(80.0, 900.0, 10.0) var projectile_speed_phase_3: float = 300.0
@export_range(0.0, 64.0, 1.0) var projectile_spawn_offset: float = 76.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var projectile_lead_seconds: float = 0.18
@export_range(5.0, 160.0, 1.0, "suffix:deg") var projectile_fan_spread_degrees: float = 72.0
#endregion

#region 三阶段护卫召唤参数区
@export_group("Phase 3 Minions ")
@export var phase3_minion_scene: PackedScene
@export_range(0, 3, 1) var phase3_max_minions: int = 3
@export_range(0.2, 12.0, 0.1, "suffix:s") var phase3_minion_summon_min_seconds: float = 3.0
@export_range(0.2, 16.0, 0.1, "suffix:s") var phase3_minion_summon_max_seconds: float = 5.0
#endregion

#region 三阶段相机抢夺 / 逃跑参数区
@export_group("Phase 3 Camera Hijack")
@export var phase3_hijack_camera_permanently: bool = true
@export_range(0.0, 4000.0, 10.0) var phase3_escape_right_limit: float = 2400.0
@export_range(-4000.0, 1000.0, 10.0) var phase3_escape_top_limit: float = -1180.0
@export_range(0.0, 512.0, 1.0) var phase3_camera_pause_lock_margin: float = 0.0
@export var phase3_camera_anchor_offset: Vector2 = Vector2(0.0, 210.0)
@export_range(0.0, 3.0, 0.05, "suffix:s") var phase3_stuck_grace_seconds: float = 0.8
@export_range(0.2, 10.0, 0.05, "suffix:s") var phase3_camera_lock_break_seconds: float = 2.4
@export_range(0.2, 10.0, 0.05, "suffix:s") var camera_pause_seal_seconds: float = 3.0
@export_range(32.0, 900.0, 8.0) var shockwave_start_radius: float = 48.0
@export_range(64.0, 2200.0, 8.0) var shockwave_end_radius: float = 720.0
@export_range(0.05, 2.0, 0.01, "suffix:s") var shockwave_seconds: float = 0.55
#endregion

#region 死亡动画参数区
@export_group("Death Animation")
@export var focus_camera_on_death: bool = true
@export var return_camera_to_player_after_death: bool = true
@export_range(0.1, 4.0, 0.05, "suffix:s") var death_jitter_seconds: float = 1.15
@export_range(0.1, 3.0, 0.05, "suffix:s") var death_collapse_seconds: float = 0.55
@export_range(0.0, 220.0, 1.0) var death_jitter_radius: float = 72.0
#endregion

#region 运行状态区：通常不要在 Inspector 里改这些
var current_health: int
var phase: int = 1

var state_machine: BossStateMachine

var _player: Node2D
var _camera: Node
var _defeated := false
var _death_animating := false
var _death_jitter_power := 0.0
var _death_collapse_ratio := 1.0
var _death_tween: Tween
var _death_noise_seed := 0.0
var _damage_cooldown := 0.0
var _invulnerable_feedback_cooldown := 0.0
var _visibility_state := MainViewportPolygonVisibility2D.VisibilityState.NONE

var _edge_target_index := 0
var _phase_2_target := Vector2.ZERO
var _phase_2_retarget_seconds := 0.0

var _hit_cooldowns: Dictionary = {}

var _target_vertex_count := 7
var _shape_vertices: PackedVector2Array = PackedVector2Array()
var _wobble_from: Array[Vector2] = []
var _wobble_to: Array[Vector2] = []
var _wobble_blend := 0.0
var _wobble_tween: Tween
var _shape_tween: Tween
var _hit_twitch := 0.0
var _hit_twitch_seed := 0.0
var _damage_flash := 0.0
var _ignore_flash := 0.0
var _shape_mode := 0

var _attack_cooldown := 1.0
var _attack_mode := 0
var _attack_timer := 0.0
var _attack_sequence_index := 0
var _scan_start_angle := 0.0
var _scan_end_angle := 0.0
var _scan_current_direction := Vector2.RIGHT
var _scan_hold_total_seconds := 1.0
var _laser_warning_total_seconds := 1.0

var _dash_state := 0
var _dash_timer := 0.0
var _dash_velocity := Vector2.ZERO
var _dash_direction := Vector2.RIGHT
var _dash_elapsed := 0.0
var _dash_started_outside := false
var _dash_has_entered_viewport := false
var _dash_combo_remaining := 0
var _dash_rest_timer := 0.0
var _dash_prepare_shot_timer := 0.0
var _contact_damage_enabled:bool

var _phase3_started := false
var _phase3_elapsed := 0.0
var _phase3_stuck := false
var _phase3_stuck_signal_sent := false
var _phase3_stuck_timer := 0.0
var _phase3_pause_break_cooldown := 0.0
var _phase3_camera_anchor: Node2D
var _phase3_horizontal_chase_enabled := false

@onready var body_polygon: Polygon2D = get_node_or_null("Body") as Polygon2D
@onready var core_polygon: Polygon2D = get_node_or_null("Core") as Polygon2D
@onready var boss_visibility: MainViewportPolygonVisibility2D = get_node_or_null("BossVisibility") as MainViewportPolygonVisibility2D
@onready var boss_laser: LaserBeam2D = get_node_or_null("BossLaserBeam") as LaserBeam2D
@onready var hurtbox_collision: CollisionShape2D = get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
@onready var damage_particles: GPUParticles2D = get_node_or_null("DamageHitParticles") as GPUParticles2D
@onready var invulnerable_particles: GPUParticles2D = get_node_or_null("InvulnerableHitParticles") as GPUParticles2D
@onready var contact_hitbox: Area2D = get_node_or_null("ContactHitbox") as Area2D
@onready var hurtbox_polygon: CollisionPolygon2D = $Hurtbox/HurtboxPolygon
@onready var hitbox_polygon: CollisionPolygon2D = $ContactHitbox/HitboxPolygon

var _warning_lines: Array[Line2D] = []
var _shockwave_line: Line2D
var _dash_warning_line: Line2D

const ATTACK_NONE := 0
const ATTACK_SCAN_WARNING := 1
const ATTACK_SCAN_HOLD := 2
const ATTACK_PROJECTILE_BURST := 3

const DASH_NONE := 0
const DASH_PRE_AIM := 1
const DASH_MOVE := 2
const DASH_RECOVER := 3

const SHAPE_NORMAL := 0
const SHAPE_STREAMLINE := 1
const SHAPE_DEATH_COLLAPSE := 2

const BossStateMachineScript := preload("res://scenes/EntityOrgan/Boss/States/boss_state_machine.gd")
const Phase1StateScript := preload("res://scenes/EntityOrgan/Boss/States/phase1_state.gd")
const Phase2StateScript := preload("res://scenes/EntityOrgan/Boss/States/phase2_state.gd")
const Phase3StateScript := preload("res://scenes/EntityOrgan/Boss/States/phase3_state.gd")
#endregion

#region 生命周期 / 对外初始化
func _ready() -> void:
	add_to_group("boss")
	state_machine = BossStateMachineScript.new()
	state_machine.name = "BossStateMachine"
	add_child(state_machine)

	_initialize_contact_hitbox()
	current_health = max_health
	_last_pos = global_position
	_phase_2_target = global_position
	_target_vertex_count = _get_phase_vertex_count()
	_prepare_warning_lines()
	_prepare_dash_warning_line()
	_prepare_shockwave_line()
	_prepare_laser_scene_fallback()
	_prepare_projectile_scene_fallback()
	_reset_wobble_arrays(_target_vertex_count)
	_rebuild_polygon()
	_start_wobble_tween()

	if body_polygon != null:
		body_polygon.z_index = max(body_polygon.z_index, 4)
	if core_polygon != null:
		core_polygon.z_index = max(core_polygon.z_index, 5)

	if boss_visibility != null:
		boss_visibility.visibility_state_changed.connect(_on_visibility_state_changed)
		_visibility_state = boss_visibility.get_visibility_state()

	if boss_laser != null:
		boss_laser.team = &"boss"
		_apply_boss_laser_line_material()
		boss_laser.set_active(false)

	_set_next_attack_cooldown()
	_initialize_hsm()
	health_changed.emit(current_health, max_health)
	phase_changed.emit(phase)

var _last_pos: Vector2
var _is_moving: bool = false

func _process(delta: float) -> void:
	if _defeated:
		_update_death_animation(delta)
		_update_rainbow_color(delta)
		_rebuild_polygon()
		return

	_update_hit_cooldowns(delta)
	_update_rainbow_color(delta)

	if not is_activated:
		_is_moving = false
		_rebuild_polygon()
		return

	_rebuild_polygon()

func _physics_process(delta: float) -> void:
	if _defeated:
		return
	if not is_activated:
		_last_pos = global_position
		return

	var frame_start_position := global_position

	_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
	_invulnerable_feedback_cooldown = maxf(0.0, _invulnerable_feedback_cooldown - delta)
	_phase3_pause_break_cooldown = maxf(0.0, _phase3_pause_break_cooldown - delta)

	if state_machine != null:
		state_machine.physics_update(delta)

	_apply_contact_sweep_damage(frame_start_position, global_position)
	_apply_contact_hitbox_damage()

	if phase >= 3 and phase3_hijack_camera_permanently:
		_keep_camera_hijacked()

	_is_moving = global_position.distance_to(frame_start_position) > maxf(4.0 * delta, 0.2)
	_last_pos = global_position

func setup(player: Node2D, camera: Node) -> void:
	_player = player
	_camera = camera

func _apply_boss_laser_line_material() -> void:
	var line := boss_laser.get_node_or_null("Line2D") as Line2D
	var source_material := load("res://scenes/EntityOrgan/Boss/boss_laser_shader.tres") as Material
	if line != null and source_material != null:
		line.material = source_material.duplicate(true) as Material
#endregion

#region 受击 / 血量 / 阶段切换
func receive_hit(hitbox: Area2D) -> bool:
	if _defeated:
		return false

	if hitbox != null and hitbox.has_method("get_team") and hitbox.call("get_team") != &"player":
		return false

	var hit_damage := int(hitbox.get("damage")) if hitbox != null else 1
	var can_take_damage := not force_invulnerable and _visibility_state == MainViewportPolygonVisibility2D.VisibilityState.PARTIAL

	if not can_take_damage:
		_play_invulnerable_hit_effect()
		return false

	if _damage_cooldown > 0.0:
		_play_soft_hit_flash()
		return true

	_damage_cooldown = damage_interval
	_apply_damage(maxi(hit_damage, 1))
	return true

func get_visibility_state() -> MainViewportPolygonVisibility2D.VisibilityState:
	return _visibility_state

func force_visibility_state_for_test(state: MainViewportPolygonVisibility2D.VisibilityState) -> void:
	_visibility_state = state

func _apply_damage(amount: int) -> void:
	current_health = maxi(current_health - amount, 0)
	_play_damage_hit_effect(amount)
	health_changed.emit(current_health, max_health)
	boss_damaged.emit(global_position, amount)
	if current_health <= 0:
		_defeat()
		return

	var next_phase := 1
	if current_health <= int(max_health * 0.40):
		next_phase = 3
	elif current_health <= int(max_health * 0.75):
		next_phase = 2
	if next_phase != phase:
		phase = next_phase
		_on_phase_changed()

func _on_phase_changed() -> void:
	phase_changed.emit(phase)
	_morph_to_vertex_count(_get_phase_vertex_count())
	_attack_sequence_index = 0
	_set_next_attack_cooldown()
	_play_phase_change_flash()
	_stop_laser_now()
	_hide_warning_lines()
	_hide_dash_warning_line()
	_attack_mode = ATTACK_NONE

	if phase == 2:
		_dash_state = DASH_NONE
		_dash_rest_timer = 0.25
		_dash_combo_remaining = 0
	elif phase >= 3:
		_dash_state = DASH_NONE
		_shape_mode = SHAPE_NORMAL

	_initialize_hsm()

func _initialize_hsm() -> void:
	if state_machine == null:
		return

	match phase:
		1:
			state_machine.change_state(Phase1StateScript.new(self, state_machine))
		2:
			state_machine.change_state(Phase2StateScript.new(self, state_machine))
		_:
			state_machine.change_state(Phase3StateScript.new(self, state_machine))

func _defeat() -> void:
	if _defeated:
		return
	_defeated = true
	clear_phase3_chase_minions()
	boss_death_started.emit()
	_death_animating = true
	_death_jitter_power = 1.0
	_death_collapse_ratio = 1.0
	_death_noise_seed = randf() * TAU
	_shape_mode = SHAPE_DEATH_COLLAPSE
	_attack_mode = ATTACK_NONE
	_dash_state = DASH_NONE
	_dash_velocity = Vector2.ZERO

	_hide_warning_lines()
	_hide_dash_warning_line()
	_stop_laser_now()
	set_contact_damage_enabled(false)
	_disable_hurtbox_for_death()

	if _wobble_tween != null and _wobble_tween.is_valid():
		_wobble_tween.kill()
	if _shape_tween != null and _shape_tween.is_valid():
		_shape_tween.kill()
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()

	if focus_camera_on_death:
		_focus_camera_on_boss()

	_death_tween = create_tween()
	_death_tween.tween_property(self, "_death_jitter_power", 1.35, death_jitter_seconds * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_death_tween.tween_interval(death_jitter_seconds * 0.65)
	_death_tween.tween_property(self, "_death_jitter_power", 0.0, death_collapse_seconds * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_death_tween.parallel().tween_property(self, "_death_collapse_ratio", 0.38, death_collapse_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_death_tween.parallel().tween_property(self, "modulate:a", 0.72, death_collapse_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.tween_callback(_finish_death_sequence)

func _focus_camera_on_boss() -> void:
	if _camera == null:
		return
	if _camera.has_method("set_follow_target"):
		_camera.call("set_follow_target", self)
		return
	if _object_has_property(_camera, "follow_target"):
		_set_camera_follow_target(self)
		return
	if _camera is Node2D:
		var camera_node := _camera as Node2D
		var tween := create_tween()
		tween.tween_property(camera_node, "global_position", global_position, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _disable_hurtbox_for_death() -> void:
	if hurtbox_collision != null:
		hurtbox_collision.set_deferred("disabled", true)
	if hurtbox_polygon != null:
		hurtbox_polygon.set_deferred("disabled", true)
	if hitbox_polygon != null:
		hitbox_polygon.set_deferred("disabled", true)
	if contact_hitbox != null:
		contact_hitbox.set_deferred("monitoring", false)
		contact_hitbox.set_deferred("monitorable", false)

func _update_death_animation(delta: float) -> void:
	if not _death_animating:
		return
	_death_noise_seed += delta * (42.0 + _death_jitter_power * 56.0)

func _finish_death_sequence() -> void:
	_death_animating = false
	boss_defeated.emit()
	# The arena owns the final explosion, portal, and camera handoff.

func play_authored_collapse_twitch(total_seconds: float = 1.1) -> void:
	if not _defeated:
		return
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_animating = true
	_death_jitter_power = maxf(_death_jitter_power, 1.65)
	_death_collapse_ratio = maxf(_death_collapse_ratio, 0.78)
	_death_noise_seed = randf() * TAU
	_shape_mode = SHAPE_DEATH_COLLAPSE
	_death_tween = create_tween()
	_death_tween.tween_property(self, "_death_jitter_power", 2.45, total_seconds * 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_death_tween.parallel().tween_property(self, "_death_collapse_ratio", 0.72, total_seconds * 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.tween_property(self, "_death_jitter_power", 1.15, total_seconds * 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_death_tween.parallel().tween_property(self, "_death_collapse_ratio", 0.52, total_seconds * 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_death_tween.tween_property(self, "_death_jitter_power", 2.85, total_seconds * 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_death_tween.parallel().tween_property(self, "_death_collapse_ratio", 0.30, total_seconds * 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_death_tween.tween_property(self, "_death_jitter_power", 0.95, total_seconds * 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_death_tween.parallel().tween_property(self, "_death_collapse_ratio", 0.14, total_seconds * 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_death_tween.tween_property(self, "_death_jitter_power", 0.0, total_seconds * 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_death_tween.parallel().tween_property(self, "_death_collapse_ratio", 0.035, total_seconds * 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_death_tween.tween_callback(func() -> void:
		_death_animating = false
	)
#endregion

#region 阶段移动
func _update_phase_1_motion_logic(delta: float) -> void:
	var laser_move_scale := _get_laser_attack_move_scale()
	_move_toward(_get_phase_1_target(), phase_1_speed * _get_phase_speed_multiplier() * laser_move_scale, delta)

func _update_phase_2_motion_logic(delta: float) -> void:
	var laser_move_scale := _get_laser_attack_move_scale()
	_update_phase_2_target(delta)
	_move_toward(_phase_2_target, phase_2_speed * _get_phase_speed_multiplier() * laser_move_scale, delta)

func _update_phase_motion(delta: float) -> void:
	if _dash_state != DASH_NONE:
		return

	match phase:
		1:
			_update_phase_1_motion_logic(delta)
		2:
			_update_phase_2_motion_logic(delta)
		_:
			_update_phase_3_escape_motion(delta, _get_laser_attack_move_scale())

func _get_phase_1_target() -> Vector2:
	var viewport_rect := _get_current_viewport_world_rect()
	var outside_offset := body_radius * 0.72
	var targets := [
		Vector2(viewport_rect.end.x + outside_offset, viewport_rect.position.y + viewport_rect.size.y * 0.28),
		Vector2(viewport_rect.position.x + viewport_rect.size.x * 0.72, viewport_rect.position.y - outside_offset),
		Vector2(viewport_rect.position.x - outside_offset, viewport_rect.position.y + viewport_rect.size.y * 0.66),
		Vector2(viewport_rect.position.x + viewport_rect.size.x * 0.32, viewport_rect.end.y + outside_offset),
	]
	var target: Vector2 = targets[_edge_target_index]
	if global_position.distance_to(target) < 12.0:
		_edge_target_index = (_edge_target_index + 1) % targets.size()
	return targets[_edge_target_index]

var _phase_2_angle := 0.0

func _update_phase_2_target(delta: float) -> void:
	_phase_2_angle += delta * phase_2_viewport_orbit_angular_speed * _get_phase_speed_multiplier()
	var viewport_rect := _get_current_viewport_world_rect().grow(phase_2_viewport_orbit_margin)
	var center := viewport_rect.get_center() + phase_2_viewport_orbit_offset
	var radius_x := maxf(viewport_rect.size.x * 0.5, body_radius * 2.0)
	var radius_y := maxf(viewport_rect.size.y * 0.5, body_radius * 1.5)
	_phase_2_target = center + Vector2(cos(_phase_2_angle) * radius_x, sin(_phase_2_angle) * radius_y)

func _get_current_viewport_world_rect() -> Rect2:
	var viewport := get_viewport()
	if viewport == null:
		return arena_rect
	var viewport_rect := _get_safe_viewport_rect(viewport)
	var inverse_canvas := viewport.canvas_transform.affine_inverse()
	var corners := [
		viewport_rect.position,
		Vector2(viewport_rect.end.x, viewport_rect.position.y),
		viewport_rect.end,
		Vector2(viewport_rect.position.x, viewport_rect.end.y),
	]
	var world_rect := Rect2(inverse_canvas * corners[0], Vector2.ZERO)
	for i in range(1, corners.size()):
		world_rect = world_rect.expand(inverse_canvas * corners[i])
	return world_rect.abs()

func _move_toward(target: Vector2, speed: float, delta: float) -> void:
	if speed <= 0.0:
		return
	global_position = global_position.move_toward(target, speed * delta)

func _get_phase_speed_multiplier() -> float:
	return 1.0 + maxf(0.0, phase_speed_growth_per_phase) * float(maxi(phase - 1, 0))

func _get_dash_pre_aim_move_scale() -> float:
	var total := maxf(dash_pre_aim_seconds, 0.001)
	var remaining_ratio := clampf(_dash_timer / total, 0.0, 1.0)
	return remaining_ratio * remaining_ratio * (3.0 - 2.0 * remaining_ratio)

func _get_laser_attack_move_scale() -> float:
	if _attack_mode == ATTACK_SCAN_HOLD:
		return 0.0 if stop_movement_while_laser_firing else 1.0

	if _attack_mode == ATTACK_SCAN_WARNING and slow_down_before_laser:
		var total := maxf(_laser_warning_total_seconds, 0.001)
		var remaining_ratio := clampf(_attack_timer / total, 0.0, 1.0)
		var smooth_ratio := remaining_ratio * remaining_ratio * (3.0 - 2.0 * remaining_ratio)
		return pow(smooth_ratio, laser_slowdown_curve_power)

	return 1.0
#endregion

func _next_phase_2_dash_rest_seconds() -> float:
	return phase_2_dash_rest_seconds + randf_range(0.0, maxf(phase_2_dash_rest_variance_seconds, 0.0))

#region 二阶段冲刺：弹幕准备 -> 连续冲刺两次 -> 休息
func _update_dash(delta: float) -> void:
	if phase != 2:
		return

	if _dash_state == DASH_NONE:
		_dash_rest_timer -= delta
		if _dash_rest_timer <= 0.0:
			_dash_combo_remaining = maxi(1, phase_2_dash_combo_count)
			_begin_phase_2_dash()
		return

	_dash_timer -= delta
	match _dash_state:
		DASH_PRE_AIM:
			_update_dash_pre_aim(delta)
			if _dash_timer <= 0.0:
				_dash_state = DASH_MOVE
				boss_dash_started.emit()
				_hide_dash_warning_line()
				_dash_timer = dash_seconds
				_dash_elapsed = 0.0
				_dash_started_outside = _is_position_outside_viewport(global_position, 0.0)
				_dash_has_entered_viewport = not _dash_started_outside
				_dash_velocity = _dash_direction * dash_speed * _get_phase_speed_multiplier()
		DASH_MOVE:
			_dash_elapsed += delta
			global_position += _dash_velocity * delta

			if not _is_position_outside_viewport(global_position, 0.0):
				_dash_has_entered_viewport = true

			var can_finish_by_outside := _dash_elapsed >= dash_min_seconds
			if _dash_started_outside and not _dash_has_entered_viewport:
				can_finish_by_outside = false

			if can_finish_by_outside and _is_position_outside_viewport(global_position, dash_outside_viewport_margin):
				_finish_dash_move()
			elif _dash_timer <= 0.0:
				_finish_dash_move()
		DASH_RECOVER:
			if _dash_timer <= 0.0:
				_dash_combo_remaining -= 1
				if _dash_combo_remaining > 0:
					_begin_phase_2_dash()
				else:
					_dash_state = DASH_NONE
					_shape_mode = SHAPE_NORMAL
					_dash_rest_timer = _next_phase_2_dash_rest_seconds()

func _finish_dash_move() -> void:
	_hide_dash_warning_line()
	_dash_state = DASH_RECOVER
	_dash_timer = dash_recover_seconds
	_dash_velocity = Vector2.ZERO
	_shape_mode = SHAPE_NORMAL

func _begin_phase_2_dash() -> void:
	boss_pre_attack.emit()
	_dash_direction = _get_direction_to_player(0.08)
	if _dash_direction.is_zero_approx():
		_dash_direction = Vector2.RIGHT
	_dash_state = DASH_PRE_AIM
	_dash_timer = dash_pre_aim_seconds
	_dash_elapsed = 0.0
	_dash_prepare_shot_timer = 0.0
	_shape_mode = SHAPE_STREAMLINE
	_play_soft_hit_flash()
	_update_dash_warning_line()

func _update_dash_pre_aim(delta: float) -> void:
	_dash_direction = _get_direction_to_player(0.08)
	if _dash_direction.is_zero_approx():
		_dash_direction = Vector2.RIGHT
	_shape_mode = SHAPE_STREAMLINE
	_update_dash_warning_line()

	if _dash_timer <= phase_2_dash_commit_silence_seconds:
		return
	_dash_prepare_shot_timer -= delta
	if _dash_prepare_shot_timer <= 0.0:
		_dash_prepare_shot_timer = phase_2_prepare_shot_interval
		_fire_aimed_projectile_fan(3, _get_projectile_speed() * 0.82, deg_to_rad(26.0), true)
#endregion

#region 三阶段：永久抢相机 + 开墙 + 右逃 + 玩家暂停相机时卡住
func _begin_phase3_escape() -> void:
	if _phase3_started:
		return
	_phase3_started = true
	_phase3_elapsed = 0.0
	_phase3_stuck = false
	_phase3_stuck_signal_sent = false
	_phase3_stuck_timer = 0.0
	phase3_camera_hijack_started.emit()
	phase3_arena_open_requested.emit()
	phase3_escape_started.emit()
	_keep_camera_hijacked()

func _keep_camera_hijacked() -> void:
	if _camera == null:
		return
	var target := _get_phase3_camera_anchor()
	_set_camera_follow_target(target)

func _get_phase3_camera_anchor() -> Node2D:
	if _phase3_camera_anchor == null or not is_instance_valid(_phase3_camera_anchor):
		_phase3_camera_anchor = Node2D.new()
		_phase3_camera_anchor.name = "Phase3CameraAnchor"
		add_child(_phase3_camera_anchor)
	_phase3_camera_anchor.position = phase3_camera_anchor_offset
	return _phase3_camera_anchor

func _set_camera_follow_target(target: Node) -> void:
	if _camera == null or target == null:
		return
	if _object_has_property(_camera, "follow_target"):
		_camera.set("follow_target", target)

func _object_has_property(object: Object, property_name: String) -> bool:
	if object == null:
		return false
	for info in object.get_property_list():
		if String(info.get("name", "")) == property_name:
			return true
	return false

func set_phase3_horizontal_chase_enabled(enabled: bool) -> void:
	_phase3_horizontal_chase_enabled = enabled

func reset_phase3_chase_minions() -> void:
	if state_machine == null:
		return
	var current_state: BossBaseState = state_machine.current_state
	if current_state != null and current_state.has_method("reset_minions_for_chase_loop"):
		current_state.call("reset_minions_for_chase_loop")

func clear_phase3_chase_minions() -> void:
	if state_machine == null:
		return
	var current_state: BossBaseState = state_machine.current_state
	if current_state != null and current_state.has_method("clear_minions_for_boss_death"):
		current_state.call("clear_minions_for_boss_death")

func clear_phase3_camera_pause_lock_state() -> void:
	var was_stuck := _phase3_stuck
	_phase3_stuck = false
	_phase3_stuck_signal_sent = false
	_phase3_stuck_timer = 0.0
	_phase3_pause_break_cooldown = 0.0
	if was_stuck:
		phase3_boss_unstuck.emit()

func _update_phase_3_escape_motion(delta: float, move_scale: float = 1.0) -> void:
	if not _phase3_started:
		_begin_phase3_escape()
	_phase3_elapsed += delta

	var camera_paused := _is_camera_process_paused()
	var can_stick_to_paused_camera := camera_paused \
		and _phase3_elapsed >= phase3_stuck_grace_seconds \
		and _phase3_pause_break_cooldown <= 0.0 \
		and _is_phase3_at_camera_pause_lock_border()
	if can_stick_to_paused_camera:
		_phase3_stuck = true
		if not _phase3_stuck_signal_sent:
			_phase3_stuck_signal_sent = true
			phase3_boss_stuck_at_camera_border.emit(global_position)
		_phase3_stuck_timer += delta
		if _phase3_stuck_timer >= phase3_camera_lock_break_seconds:
			_break_camera_pause_lock_with_shockwave()
		return

	_phase3_stuck = false
	_phase3_stuck_timer = 0.0
	_phase3_stuck_signal_sent = false

	if move_scale <= 0.0:
		return
	if _phase3_horizontal_chase_enabled:
		var horizontal_speed := phase_3_speed * _get_phase_speed_multiplier()
		global_position.x += horizontal_speed * move_scale * delta
		if _player != null:
			var chase_y := _player.global_position.y - 180.0
			global_position.y = move_toward(global_position.y, chase_y, horizontal_speed * 0.28 * move_scale * delta)
		return
	var target_x := arena_rect.get_center().x
	if _player != null:
		target_x = clampf(_player.global_position.x, arena_rect.position.x + body_radius, arena_rect.end.x - body_radius)
	var speed := phase_3_speed * _get_phase_speed_multiplier()
	var vertical_target := maxf(global_position.y - 96.0, phase3_escape_top_limit)
	global_position.y = move_toward(global_position.y, vertical_target, speed * move_scale * delta)
	global_position.x = move_toward(global_position.x, target_x, speed * 0.42 * move_scale * delta)

func _get_phase3_camera_pause_lock_x() -> float:
	var viewport := get_viewport()
	if viewport != null:
		var rect := _get_safe_viewport_rect(viewport)
		var viewport_point := Vector2(rect.end.x - phase3_camera_pause_lock_margin, rect.size.y * 0.5)
		return (viewport.canvas_transform.affine_inverse() * viewport_point).x
	return arena_rect.end.x - phase3_camera_pause_lock_margin

func _is_phase3_at_camera_pause_lock_border() -> bool:
	return global_position.x >= _get_phase3_camera_pause_lock_x()

func _is_camera_process_paused() -> bool:
	var game := _get_game_node()
	if game != null:
		if game.has_method("is_camera_pause_active") and game.call("is_camera_pause_active") == true:
			return true
		if _object_has_property(game, "is_camera_pause_flag") and game.get("is_camera_pause_flag") == true:
			return true
	if _camera != null and _camera.process_mode == Node.PROCESS_MODE_DISABLED:
		return true
	var game_camera := _get_game_camera_node()
	return game_camera != null and game_camera.process_mode == Node.PROCESS_MODE_DISABLED

func _get_game_node() -> Node:
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("game")

func _get_game_camera_node() -> Node:
	var game := _get_game_node()
	if game == null:
		return null
	if game.has_method("get_game_camera_node"):
		return game.call("get_game_camera_node") as Node
	if not _object_has_property(game, "game_camera"):
		return null
	var maybe_camera: Variant = game.get("game_camera")
	return maybe_camera as Node

func _force_camera_processing_enabled() -> void:
	var game := _get_game_node()
	if game != null and game.has_method("force_camera_pause"):
		game.call("force_camera_pause", false)
	if _camera != null:
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
	var game_camera := _get_game_camera_node()
	if game_camera != null:
		game_camera.process_mode = Node.PROCESS_MODE_INHERIT

func _break_camera_pause_lock_with_shockwave() -> void:
	_phase3_pause_break_cooldown = camera_pause_seal_seconds + 0.4
	_phase3_stuck = false
	_phase3_stuck_timer = 0.0
	_phase3_stuck_signal_sent = false

	_force_camera_processing_enabled()
	_keep_camera_hijacked()

	_play_shockwave()
	phase3_shockwave_fired.emit(global_position, shockwave_end_radius)
	camera_pause_seal_requested.emit(camera_pause_seal_seconds)
	phase3_boss_unstuck.emit()

func _play_shockwave() -> void:
	if _shockwave_line == null:
		return
	_shockwave_line.visible = true
	_shockwave_line.global_position = global_position
	_shockwave_line.width = 8.0
	_shockwave_line.default_color = Color(0.65, 1.0, 1.0, 0.9)
	_set_shockwave_radius(shockwave_start_radius)
	var tween := create_tween()
	tween.tween_method(_set_shockwave_radius, shockwave_start_radius, shockwave_end_radius, shockwave_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_shockwave_line, "width", 1.0, shockwave_seconds)
	tween.parallel().tween_property(_shockwave_line, "modulate:a", 0.0, shockwave_seconds)
	tween.finished.connect(func() -> void:
		_shockwave_line.visible = false
		_shockwave_line.modulate.a = 1.0
	)
#endregion

#region 攻击状态机：Boss 激光改为“预警瞄准 -> 直线发射”
func _update_attack_state(delta: float) -> void:
	if phase == 2:
		if _attack_mode != ATTACK_NONE:
			_stop_laser_now()
			_hide_warning_lines()
			_attack_mode = ATTACK_NONE
		return
	if phase >= 3 and _phase3_stuck:
		return

	match _attack_mode:
		ATTACK_NONE:
			_attack_cooldown -= delta
			if _attack_cooldown <= 0.0:
				_start_next_attack()
		ATTACK_SCAN_WARNING:
			_attack_timer -= delta
			_update_scan_warning_lines()
			if _attack_timer <= 0.0:
				_begin_scan_laser_hold()
		ATTACK_SCAN_HOLD:
			_update_scan_laser_hold(delta)
		ATTACK_PROJECTILE_BURST:
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				_fire_polygon_barrage()
				_attack_mode = ATTACK_NONE
				_set_next_attack_cooldown()

func _start_next_attack() -> void:
	_attack_sequence_index += 1

	if phase == 1:
		if _attack_sequence_index % 2 == 0:
			_begin_laser_attack()
		else:
			_begin_projectile_warning()
	elif phase == 2:
		_attack_mode = ATTACK_NONE
		_set_next_attack_cooldown()
	else:
		if _attack_sequence_index % 2 == 0:
			_begin_laser_attack()
		else:
			_begin_projectile_warning()

func _begin_projectile_warning() -> void:
	boss_pre_attack.emit()
	_attack_mode = ATTACK_PROJECTILE_BURST
	_attack_timer = 0.14 if phase >= 3 else 0.18
	_play_soft_hit_flash()

func _begin_laser_attack() -> void:
	boss_pre_attack.emit()
	var center_direction := _get_direction_to_player(0.12)
	if center_direction.is_zero_approx():
		center_direction = Vector2.RIGHT
	_scan_current_direction = center_direction
	_scan_start_angle = center_direction.angle()
	_scan_end_angle = _scan_start_angle

	_attack_mode = ATTACK_SCAN_WARNING
	_attack_timer = maxf(0.12, laser_warning_seconds - 0.08 * float(phase - 1))
	if phase >= 3:
		_attack_timer *= phase3_laser_time_scale
	_laser_warning_total_seconds = _attack_timer
	_update_scan_warning_lines()

func _begin_scan_laser_hold() -> void:
	_hide_warning_lines()
	_attack_mode = ATTACK_SCAN_HOLD
	_scan_hold_total_seconds = rotating_laser_seconds
	if phase >= 3:
		_scan_hold_total_seconds *= phase3_laser_time_scale
	_attack_timer = _scan_hold_total_seconds

	_scan_current_direction = _get_direction_to_player(0.04)
	if _scan_current_direction.is_zero_approx():
		_scan_current_direction = Vector2.RIGHT.rotated(_scan_start_angle)
	if boss_laser != null:
		boss_laser.set_source(global_position, _scan_current_direction)
		boss_laser.set_active(true)
	boss_laser_started.emit()

func _update_scan_laser_hold(delta: float) -> void:
	_attack_timer -= delta
	if boss_laser != null:
		boss_laser.set_source(global_position, _scan_current_direction)
		boss_laser.set_active(true)
	if _attack_timer <= 0.0:
		_finish_laser_attack()

func _finish_laser_attack() -> void:
	_stop_laser_now()
	_attack_mode = ATTACK_NONE
	_set_next_attack_cooldown()

func _stop_laser_now() -> void:
	if boss_laser != null:
		boss_laser.set_active(false)

func _set_next_attack_cooldown() -> void:
	var speed_multiplier := _get_phase_speed_multiplier()
	match phase:
		1:
			_attack_cooldown = attack_cooldown_phase_1 / speed_multiplier
		2:
			_attack_cooldown = attack_cooldown_phase_2 / speed_multiplier
		_:
			_attack_cooldown = attack_cooldown_phase_3 / speed_multiplier
#endregion

#region 弹幕生成：现在会明确朝玩家方向发射
func _fire_polygon_barrage() -> void:
	var speed := _get_projectile_speed()
	match phase:
		1:
			_fire_aimed_projectile_fan(3, speed, deg_to_rad(32.0), true)
		2:
			_fire_aimed_projectile_fan(3, speed, deg_to_rad(24.0), true)
		_:
			_fire_aimed_projectile_fan(7, speed, deg_to_rad(34.0), true)

func _fire_aimed_projectile_fan(count: int, speed: float, spread: float, include_center: bool) -> void:
	var center_dir := _get_direction_to_player(projectile_lead_seconds)
	if center_dir.is_zero_approx():
		center_dir = Vector2.RIGHT
	_spawn_fan_projectiles(count, speed, center_dir.angle(), spread, include_center)

func _spawn_fan_projectiles(count: int, speed: float, base_angle: float, spread: float, include_center: bool) -> void:
	count = maxi(1, count)
	if count == 1:
		_spawn_projectile(Vector2.RIGHT.rotated(base_angle), speed)
		return

	for index in range(count):
		var t := float(index) / float(count - 1)
		var angle := base_angle - spread * 0.5 + spread * t
		if not include_center and absf(wrapf(angle - base_angle, -PI, PI)) < deg_to_rad(5.0):
			angle += deg_to_rad(10.0) * (1.0 if index % 2 == 0 else -1.0)
		_spawn_projectile(Vector2.RIGHT.rotated(angle), speed)

func _spawn_spiral_projectiles(count: int, speed: float, base_angle: float) -> void:
	var rings := 2
	for ring in range(rings):
		for index in range(count):
			var angle := base_angle + float(ring) * 0.31 + TAU * float(index) / float(count)
			var ring_speed := speed * (0.82 + 0.18 * float(ring))
			_spawn_projectile(Vector2.RIGHT.rotated(angle), ring_speed)

func _spawn_projectile(direction: Vector2, speed: float) -> void:
	var projectile: Node = null
	if projectile_scene != null:
		projectile = projectile_scene.instantiate()
	else:
		projectile = _create_projectile_node_from_code()

	if projectile == null:
		return

	var parent := get_parent()
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		projectile.queue_free()
		return

	var dir := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	parent.add_child(projectile)

	if projectile is Node2D:
		(projectile as Node2D).global_position = global_position + dir * projectile_spawn_offset
	if projectile.has_method("set_phase"):
		projectile.call("set_phase", phase)
	if projectile.has_method("set_motion"):
		projectile.call("set_motion", dir, speed)

func _create_projectile_node_from_code() -> PolygonBossProjectile2D:
	var projectile := PolygonBossProjectile2D.new()
	projectile.name = "PolygonBossProjectile2D_Fallback"

	var body := Polygon2D.new()
	body.name = "Body"
	projectile.add_child(body)

	var core := Polygon2D.new()
	core.name = "Core"
	projectile.add_child(core)

	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	collision.shape = CircleShape2D.new()
	projectile.add_child(collision)

	return projectile

func _get_projectile_speed() -> float:
	var speed := projectile_speed_phase_1
	if phase == 2:
		speed = projectile_speed_phase_2
	elif phase >= 3:
		speed = projectile_speed_phase_3
	return speed * _get_phase_speed_multiplier()

func _get_direction_to_player(lead_seconds: float) -> Vector2:
	if _player == null:
		return Vector2.RIGHT
	var target := _player.global_position - Vector2(0,16)
	var maybe_velocity: Variant = _player.get("velocity")
	if typeof(maybe_velocity) == TYPE_VECTOR2:
		var player_velocity: Vector2 = maybe_velocity
		target += player_velocity * lead_seconds
	var dir := target - global_position
	return dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
#endregion

#region 预警线 / 冲击波线
func _prepare_warning_lines() -> void:
	var container := get_node_or_null("LaserWarningLines") as Node2D
	if container == null:
		container = Node2D.new()
		container.name = "LaserWarningLines"
		add_child(container)

	_warning_lines.clear()
	for child in container.get_children():
		if child is Line2D:
			_warning_lines.append(child as Line2D)

	var desired_count := 1
	while _warning_lines.size() < desired_count:
		var line := Line2D.new()
		line.name = "ScanWarningLine%02d" % _warning_lines.size()
		container.add_child(line)
		_warning_lines.append(line)

	for line in _warning_lines:
		line.visible = false
		line.width = 4.0
		line.default_color = Color(1.0, 0.24, 0.14, 0.46)
		line.z_index = 9
		line.points = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT])

func _update_scan_warning_lines() -> void:
	if _warning_lines.is_empty():
		return

	_scan_current_direction = _get_direction_to_player(0.08)
	if _scan_current_direction.is_zero_approx():
		_scan_current_direction = Vector2.RIGHT
	_scan_start_angle = _scan_current_direction.angle()
	_scan_end_angle = _scan_start_angle

	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 6.0)
	var end := _clip_ray_to_viewport(global_position, _scan_current_direction)
	for i in range(_warning_lines.size()):
		var line := _warning_lines[i]
		if i > 0:
			line.visible = false
			continue
		line.global_position = global_position
		line.points = PackedVector2Array([Vector2.ZERO, end - global_position])
		line.width = lerpf(2.0, 7.0, pulse)
		line.default_color = Color(1.0, 0.18, 0.08, lerpf(0.22, 0.68, pulse))
		line.visible = true

func _hide_warning_lines() -> void:
	for line in _warning_lines:
		line.visible = false

func _prepare_dash_warning_line() -> void:
	_dash_warning_line = get_node_or_null("DashWarningLine") as Line2D
	if _dash_warning_line == null:
		_dash_warning_line = Line2D.new()
		_dash_warning_line.name = "DashWarningLine"
		add_child(_dash_warning_line)
	_dash_warning_line.visible = false
	_dash_warning_line.width = 6.0
	_dash_warning_line.default_color = Color(1.0, 0.05, 0.03, 0.62)
	_dash_warning_line.z_index = 18
	_dash_warning_line.points = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT])

func _update_dash_warning_line() -> void:
	if _dash_warning_line == null:
		return
	var end := _clip_ray_to_viewport(global_position, _dash_direction)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 8.0)
	_dash_warning_line.global_position = global_position
	_dash_warning_line.points = PackedVector2Array([Vector2.ZERO, end - global_position])
	_dash_warning_line.width = lerpf(3.0, 9.0, pulse)
	_dash_warning_line.default_color = Color(1.0, 0.05, 0.03, lerpf(0.32, 0.82, pulse))
	_dash_warning_line.visible = true

func _hide_dash_warning_line() -> void:
	if _dash_warning_line != null:
		_dash_warning_line.visible = false

func _prepare_shockwave_line() -> void:
	_shockwave_line = get_node_or_null("ShockwaveLine") as Line2D
	if _shockwave_line == null:
		_shockwave_line = Line2D.new()
		_shockwave_line.name = "ShockwaveLine"
		add_child(_shockwave_line)
	_shockwave_line.visible = false
	_shockwave_line.closed = true
	_shockwave_line.z_index = 20

func _set_shockwave_radius(radius: float) -> void:
	if _shockwave_line == null:
		return
	var points := PackedVector2Array()
	var steps := 64
	for i in range(steps):
		var angle := TAU * float(i) / float(steps)
		points.append(Vector2.RIGHT.rotated(angle) * radius)
	_shockwave_line.points = points

func _clip_ray_to_viewport(source_global: Vector2, direction_global: Vector2) -> Vector2:
	var viewport := get_viewport()
	if viewport == null:
		return source_global + direction_global.normalized() * 4096.0
	var canvas_transform := viewport.canvas_transform
	var source_viewport: Vector2 = canvas_transform * source_global
	var direction_viewport := canvas_transform.basis_xform(direction_global).normalized()
	if direction_viewport.is_zero_approx():
		return source_global
	var viewport_rect := _get_safe_viewport_rect(viewport)
	var max_distance := INF
	if direction_viewport.x > 0.0:
		max_distance = minf(max_distance, (viewport_rect.end.x - source_viewport.x) / direction_viewport.x)
	elif direction_viewport.x < 0.0:
		max_distance = minf(max_distance, (viewport_rect.position.x - source_viewport.x) / direction_viewport.x)
	if direction_viewport.y > 0.0:
		max_distance = minf(max_distance, (viewport_rect.end.y - source_viewport.y) / direction_viewport.y)
	elif direction_viewport.y < 0.0:
		max_distance = minf(max_distance, (viewport_rect.position.y - source_viewport.y) / direction_viewport.y)
	if not is_finite(max_distance) or max_distance < 0.0:
		return source_global
	return canvas_transform.affine_inverse() * (source_viewport + direction_viewport * max_distance)

func _is_position_outside_viewport(world_position: Vector2, margin: float = 0.0) -> bool:
	var viewport := get_viewport()
	if viewport == null:
		return false
	var viewport_position: Vector2 = viewport.canvas_transform * world_position
	var rect := _get_safe_viewport_rect(viewport).grow(margin)
	return not rect.has_point(viewport_position)

func _get_safe_viewport_rect(viewport: Viewport) -> Rect2:
	var rect := viewport.get_visible_rect()
	if (rect.size.x <= 0.0 or rect.size.y <= 0.0) and viewport is Window:
		var window := viewport as Window
		if window.size.x > 0 and window.size.y > 0:
			rect = Rect2(Vector2.ZERO, Vector2(window.size))
	if (rect.size.x <= 64.0 and rect.size.y <= 64.0) and DisplayServer.get_name() == "headless":
		var project_size := Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 720)))
		if project_size.x > 0.0 and project_size.y > 0.0:
			rect = Rect2(Vector2.ZERO, project_size)
	return rect
#endregion

#region 场景引用兜底
func _prepare_laser_scene_fallback() -> void:
	if boss_laser != null:
		return
	if laser_scene == null:
		laser_scene = load("uid://dogsc4rbmfvjk") as PackedScene
	if laser_scene == null:
		return
	var laser := laser_scene.instantiate()
	add_child(laser)
	laser.name = "BossLaserBeam"
	boss_laser = laser as LaserBeam2D

func _prepare_projectile_scene_fallback() -> void:
	if projectile_scene == null:
		projectile_scene = load("uid://cg76g5k8s4yar") as PackedScene
#endregion

#region 多边形生成 / 碰撞盒更新
func _get_phase_vertex_count() -> int:
	match phase:
		1:
			return maxi(3, phase_1_vertices)
		2:
			return maxi(3, phase_2_vertices)
		_:
			return maxi(3, phase_3_vertices)

func _morph_to_vertex_count(next_count: int) -> void:
	_target_vertex_count = maxi(3, next_count)
	_reset_wobble_arrays(_target_vertex_count)
	if _shape_tween != null and _shape_tween.is_valid():
		_shape_tween.kill()
	_shape_tween = create_tween()
	_shape_tween.tween_property(self, "scale", Vector2(1.12, 1.12), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shape_tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _reset_wobble_arrays(count: int) -> void:
	_wobble_from.clear()
	_wobble_to.clear()
	for i in range(count):
		_wobble_from.append(Vector2.ZERO)
		_wobble_to.append(_random_wobble_vector())
	_wobble_blend = 0.0

func _random_wobble_vector() -> Vector2:
	return Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).limit_length(1.0)

func _start_wobble_tween() -> void:
	if _defeated:
		return
	if _wobble_tween != null and _wobble_tween.is_valid():
		_wobble_tween.kill()
	_wobble_from = _sample_current_wobble()
	_wobble_to.clear()
	for i in range(_target_vertex_count):
		_wobble_to.append(_random_wobble_vector())
	_wobble_blend = 0.0

	var phase_time_multiplier := maxf(0.25, 1.0 - wobble_phase_acceleration * float(maxi(phase - 1, 0)))
	var motion_time_multiplier := wobble_moving_multiplier if _is_moving else wobble_idle_multiplier
	var base_time := maxf(0.035, wobble_tween_seconds * phase_time_multiplier * motion_time_multiplier)

	_wobble_tween = create_tween()
	_wobble_tween.tween_property(self, "_wobble_blend", 1.0, base_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_wobble_tween.finished.connect(Callable(self, "_start_wobble_tween"))

func _sample_current_wobble() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in range(_target_vertex_count):
		var from_value := _wobble_from[i] if i < _wobble_from.size() else Vector2.ZERO
		var to_value := _wobble_to[i] if i < _wobble_to.size() else Vector2.ZERO
		result.append(from_value.lerp(to_value, _wobble_blend))
	return result

func _rebuild_polygon() -> void:
	if _target_vertex_count < 3:
		return
	var points := PackedVector2Array()
	if _shape_mode == SHAPE_STREAMLINE:
		points = _make_streamline_polygon(_target_vertex_count)
	elif _shape_mode == SHAPE_DEATH_COLLAPSE:
		points = _make_death_polygon(_target_vertex_count)
	else:
		points = _make_round_polygon(_target_vertex_count)
	_shape_vertices = points

	if body_polygon != null:
		body_polygon.visible = true
		body_polygon.polygon = _shape_vertices

	if not _defeated:
		_update_collision_polygons()

	if core_polygon != null:
		core_polygon.visible = true
		var core_points := PackedVector2Array()
		for point in _shape_vertices:
			core_points.append(point * core_radius_ratio)
		core_polygon.polygon = core_points
	if boss_visibility != null:
		boss_visibility.polygon = _shape_vertices
		boss_visibility.force_refresh()
	_update_hurtbox_shape()

func _update_collision_polygons() -> void:
	var collision_points := _make_stable_collision_polygon()
	if hurtbox_polygon != null:
		hurtbox_polygon.position = hurtbox_offset
		hurtbox_polygon.set_deferred("polygon", collision_points)
	if hitbox_polygon != null:
		hitbox_polygon.position = hitbox_offset
		hitbox_polygon.set_deferred("polygon", collision_points)

func _make_stable_collision_polygon() -> PackedVector2Array:
	if _shape_mode == SHAPE_STREAMLINE:
		return _make_streamline_collision_polygon()

	var result := PackedVector2Array()
	var count := 10
	var radius := maxf(6.0, body_radius + 8.0)
	for i in range(count):
		var angle := -PI * 0.5 + TAU * float(i) / float(count)
		result.append(Vector2.RIGHT.rotated(angle) * radius)
	return result

func _make_streamline_collision_polygon() -> PackedVector2Array:
	var dir := _dash_direction.normalized() if not _dash_direction.is_zero_approx() else Vector2.RIGHT
	var tangent := Vector2(-dir.y, dir.x)
	var nose := dir * body_radius * maxf(1.0, dash_nose_multiplier * 0.92)
	var tail := -dir * body_radius * maxf(0.8, dash_tail_multiplier * 0.72)
	var half_width := body_radius * maxf(0.25, dash_width_multiplier * 0.72)
	return PackedVector2Array([
		nose,
		nose.lerp(tail, 0.32) + tangent * half_width,
		tail + tangent * half_width * 0.52,
		tail,
		tail - tangent * half_width * 0.52,
		nose.lerp(tail, 0.32) - tangent * half_width,
	])

func _make_round_polygon(count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(count):
		var t := float(i) / float(count)
		var angle := -PI * 0.5 + TAU * t
		var radial := body_radius * (1.0 + 0.08 * sin(float(i) * 2.31 + float(phase)))
		var wobble := Vector2.ZERO
		if i < _wobble_from.size() and i < _wobble_to.size():
			wobble = _wobble_from[i].lerp(_wobble_to[i], _wobble_blend) * wobble_radius
		var twitch := Vector2.RIGHT.rotated(angle + _hit_twitch_seed) * (body_radius * _hit_twitch * hit_twitch_power * (1.0 if i % 2 == 0 else -0.55))
		points.append(Vector2.RIGHT.rotated(angle) * radial + wobble + twitch)
	return points

func _make_streamline_polygon(count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var dir := _dash_direction.normalized() if not _dash_direction.is_zero_approx() else Vector2.RIGHT
	var tangent := Vector2(-dir.y, dir.x)

	var nose := dir * body_radius * dash_nose_multiplier
	var tail := -dir * body_radius * dash_tail_multiplier
	var side_count: int = maxi(1, int((count - 2) / 2))

	points.append(nose)

	for i in range(side_count):
		var t := float(i + 1) / float(side_count + 1)
		var center := nose.lerp(tail, t)
		var width := body_radius * dash_width_multiplier * sin(t * PI)
		points.append(center + tangent * width)

	points.append(tail)

	var lower_count := count - points.size()
	for i in range(lower_count):
		var t := 1.0 - float(i + 1) / float(lower_count + 1)
		var center := nose.lerp(tail, t)
		var width := body_radius * dash_width_multiplier * sin(t * PI)
		points.append(center - tangent * width)

	for i in range(points.size()):
		if i < _wobble_from.size() and i < _wobble_to.size():
			points[i] += _wobble_from[i].lerp(_wobble_to[i], _wobble_blend) * wobble_radius * 0.18

	return points

func _make_death_polygon(count: int) -> PackedVector2Array:
	var base_points := _make_round_polygon(count)
	var points := PackedVector2Array()
	var tick := Time.get_ticks_msec() / 1000.0
	for i in range(base_points.size()):
		var angle := _death_noise_seed + tick * 55.0 + float(i) * 2.399
		var random_like := Vector2(cos(angle * 1.71), sin(angle * 2.13)).normalized()
		var base := base_points[i]
		var radial := base.normalized()
		var tangent := Vector2(-radial.y, radial.x)
		var alternating_pull := (0.5 + 0.5 * sin(tick * 34.0 + float(i) * PI)) * _death_jitter_power
		var pulse := 1.0 + sin(tick * 24.0 + float(i) * 0.7) * 0.14 * _death_jitter_power
		var inset_ratio := maxf(0.025, _death_collapse_ratio - alternating_pull * 0.12)
		var jitter := random_like * death_jitter_radius * _death_jitter_power * (0.35 + 0.65 * absf(sin(angle)))
		jitter += tangent * death_jitter_radius * 0.26 * _death_jitter_power * sin(angle * 1.31)
		points.append(base * inset_ratio * pulse + jitter)
	return points

func _update_hurtbox_shape() -> void:
	if hurtbox_collision == null:
		return
	var shape := hurtbox_collision.shape
	if shape == null or not (shape is RectangleShape2D):
		shape = RectangleShape2D.new()
		hurtbox_collision.shape = shape
	var rect_shape := shape as RectangleShape2D
	var aabb := _polygon_aabb(_shape_vertices)
	rect_shape.size = aabb.size + Vector2(16.0, 16.0)
	hurtbox_collision.position = aabb.get_center()

func _polygon_aabb(points: PackedVector2Array) -> Rect2:
	if points.is_empty():
		return Rect2(Vector2.ZERO, Vector2.ONE)
	var rect := Rect2(points[0], Vector2.ZERO)
	for i in range(1, points.size()):
		rect = rect.expand(points[i])
	return rect
#endregion

#region 颜色 / 受击表现
func _update_rainbow_color(delta: float) -> void:
	var hue := fmod(Time.get_ticks_msec() / 1000.0 * rainbow_speed + float(phase) * 0.11, 1.0)
	var base_body := Color.from_hsv(hue, rainbow_saturation, rainbow_value, body_alpha)
	var base_core := Color.from_hsv(fmod(hue + 0.52, 1.0), 0.72, 0.35, core_alpha)
	var damage_color := Color(1.0, 0.12, 0.08, 1.0)
	var ignore_color := Color(0.9, 1.0, 1.0, 1.0)
	var body_color := base_body.lerp(damage_color, _damage_flash).lerp(ignore_color, _ignore_flash)
	var core_color := base_core.lerp(Color.WHITE, maxf(_damage_flash, _ignore_flash) * 0.85)
	if body_polygon != null:
		body_polygon.color = body_color
	if core_polygon != null:
		core_polygon.color = core_color
	_damage_flash = maxf(0.0, _damage_flash - delta * 5.8)
	_ignore_flash = maxf(0.0, _ignore_flash - delta * 4.8)
	_hit_twitch = maxf(0.0, _hit_twitch - delta / maxf(hit_twitch_seconds, 0.001))

func _play_damage_hit_effect(amount: int) -> void:
	_damage_flash = 1.0
	_ignore_flash = 0.0
	_hit_twitch = 1.0
	_hit_twitch_seed = randf() * TAU
	if damage_particles != null:
		damage_particles.global_position = global_position
		damage_particles.restart()
	_play_scale_punch(1.12)

func _play_invulnerable_hit_effect() -> void:
	if _invulnerable_feedback_cooldown > 0.0:
		return
	_invulnerable_feedback_cooldown = 0.08
	_ignore_flash = 1.0
	_hit_twitch = 0.65
	_hit_twitch_seed = randf() * TAU
	if invulnerable_particles != null:
		invulnerable_particles.global_position = global_position
		invulnerable_particles.restart()
	boss_hit_ignored.emit(global_position)

func _play_soft_hit_flash() -> void:
	_ignore_flash = maxf(_ignore_flash, 0.35)
	_hit_twitch = maxf(_hit_twitch, 0.25)

func _play_phase_change_flash() -> void:
	_damage_flash = 0.65
	_ignore_flash = 0.65
	_play_scale_punch(1.18)

func _play_scale_punch(target_scale: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * target_scale, 0.055).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
#endregion

#region Visibility 回调
func _on_visibility_state_changed(state: MainViewportPolygonVisibility2D.VisibilityState, _previous_state: MainViewportPolygonVisibility2D.VisibilityState) -> void:
	_visibility_state = state

func _initialize_contact_hitbox() -> void:
	if contact_hitbox != null:
		if _object_has_property(contact_hitbox, "damage"):
			contact_hitbox.set("damage", contact_damage)
		set_contact_damage_enabled(false)

func set_contact_damage_enabled(enabled: bool) -> void:
	_contact_damage_enabled = enabled and is_activated and not _defeated
	if contact_hitbox == null:
		return
	if _object_has_property(contact_hitbox, "damage"):
		contact_hitbox.set("damage", contact_damage)
	contact_hitbox.set_deferred("monitoring", _contact_damage_enabled)
	contact_hitbox.set_deferred("monitorable", _contact_damage_enabled)
	if hitbox_polygon != null:
		hitbox_polygon.set_deferred("disabled", not _contact_damage_enabled)
	var legacy_shape := contact_hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if legacy_shape != null:
		legacy_shape.set_deferred("disabled", not _contact_damage_enabled)
	if not _contact_damage_enabled:
		_hit_cooldowns.clear()

func _apply_contact_hitbox_damage() -> void:
	if not _contact_damage_enabled or contact_hitbox == null:
		return
	if not contact_hitbox.monitoring:
		return
	for area in contact_hitbox.get_overlapping_areas():
		_try_apply_contact_damage_to_area(area)

func _apply_contact_sweep_damage(start_position: Vector2, end_position: Vector2) -> void:
	if not _contact_damage_enabled or contact_hitbox == null:
		return
	var motion := end_position - start_position
	var distance := motion.length()
	if distance <= 1.0:
		return
	var world := get_world_2d()
	if world == null:
		return

	var sweep_shape := RectangleShape2D.new()
	var sweep_width := maxf(body_radius * dash_width_multiplier * 1.65, 48.0)
	sweep_shape.size = Vector2(distance + body_radius * 2.0, sweep_width)

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = sweep_shape
	query.transform = Transform2D(motion.angle(), (start_position + end_position) * 0.5)
	query.collision_mask = contact_hitbox.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.exclude = [contact_hitbox.get_rid()]

	for result in world.direct_space_state.intersect_shape(query, 16):
		var area := result.get("collider") as Area2D
		_try_apply_contact_damage_to_area(area)

func _try_apply_contact_damage_to_area(area: Area2D) -> void:
	if area == null or not is_instance_valid(area):
		return
	if not area.has_method("receive_hit"):
		return
	if float(_hit_cooldowns.get(area, 0.0)) > 0.0:
		return
	if bool(area.call("receive_hit", contact_hitbox)):
		_hit_cooldowns[area] = contact_hit_interval

func _update_hit_cooldowns(delta: float) -> void:
	for area in _hit_cooldowns.keys():
		if not is_instance_valid(area):
			_hit_cooldowns.erase(area)
			continue
		_hit_cooldowns[area] -= delta
		if _hit_cooldowns[area] <= 0.0:
			_hit_cooldowns.erase(area)
#endregion
