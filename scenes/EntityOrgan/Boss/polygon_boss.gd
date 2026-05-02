extends Node2D
class_name PolygonBoss

## 多边形 Boss - 核心逻辑
## 
## 职责：
## - 维护多阶段状态机 (HSM)
## - 处理多边形视觉重构、蠕动、炫彩效果
## - 提供移动、攻击、冲刺的原子能力接口

#region 信号
signal health_changed(current: int, max: int)
signal phase_changed(phase: int)
signal boss_defeated
signal boss_damaged(pos: Vector2, amount: int)
#endregion

#region 参数 - 通用
@export_group("Base Stats")
@export var max_health: int = 90
@export var is_activated: bool = false
@export var force_invulnerable: bool = false
@export var arena_rect: Rect2 = Rect2(64, 64, 1152, 592)

@export_group("Combat")
@export var contact_damage: int = 2
@export var contact_hit_interval: float = 0.5
@export var damage_interval: float = 0.16

@export_group("Movement")
@export var phase_1_speed: float = 120.0
@export var phase_2_speed: float = 300.0
@export var phase_3_speed: float = 185.0
@export var speed_growth_per_phase: float = 0.12
#endregion

#region 参数 - 视觉
@export_group("Shape")
@export var phase_1_vertices: int = 7
@export var phase_2_vertices: int = 9
@export var phase_3_vertices: int = 13
@export var body_radius: float = 64.0
@export var core_radius_ratio: float = 0.43
@export var wobble_radius: float = 13.0
@export var wobble_tween_seconds: float = 0.26
@export var rainbow_speed: float = 0.48

@export_group("Collision Offsets")
@export var hurtbox_offset: Vector2 = Vector2.ZERO
@export var hitbox_offset: Vector2 = Vector2.ZERO

@export_group("Dynamic Wobble")
@export var wobble_idle_multiplier: float = 1.0
@export var wobble_moving_multiplier: float = 0.45
@export var wobble_phase_acceleration: float = 0.12
#endregion

#region 参数 - 攻击
@export_group("Attacks")
@export var projectile_scene: PackedScene
@export var laser_scene: PackedScene
@export var attack_cooldown_phase_1: float = 1.25
@export var attack_cooldown_phase_2: float = 0.78
@export var attack_cooldown_phase_3: float = 0.55
@export var laser_warning_seconds: float = 0.72
@export var rotating_laser_seconds: float = 1.20
#endregion

#region 变量
var current_health: int
var phase: int = 1
var state_machine: BossStateMachine

var _player: Node2D
var _camera: Node
var _defeated: bool = false
var _visibility_state: int = 0
var _damage_cooldown: float = 0.0
var _is_moving: bool = false
var _last_pos: Vector2

var _target_vertex_count: int = 7
var _wobble_from: Array[Vector2] = []
var _wobble_to: Array[Vector2] = []
var _wobble_blend: float = 0.0
var _wobble_tween: Tween
var _shape_mode: int = 0
var _hit_twitch: float = 0.0
var _hit_twitch_seed: float = 0.0

var _hit_cooldowns: Dictionary = {}
var _contact_damage_enabled: bool = false
var _attack_cooldown_timer: float = 1.0
var _attack_mode: int = 0
var _attack_timer: float = 0.0
var _attack_sequence_index: int = 0
var _scan_current_direction: Vector2 = Vector2.RIGHT
var _dash_state: int = 0
var _dash_direction: Vector2 = Vector2.RIGHT
var _dash_velocity: Vector2 = Vector2.ZERO
var _dash_timer: float = 0.0
var _phase_2_angle: float = 0.0

@onready var body_polygon: Polygon2D = $Body
@onready var core_polygon: Polygon2D = get_node_or_null("Core")
@onready var boss_visibility: MainViewportPolygonVisibility2D = %BossVisibility
@onready var boss_laser: LaserBeam2D = %BossLaserBeam
@onready var contact_hitbox: Area2D = %ContactHitbox
@onready var hurtbox_polygon: CollisionPolygon2D = $Hurtbox/HurtboxPolygon
@onready var hitbox_polygon: CollisionPolygon2D = $ContactHitbox/HitboxPolygon
@onready var laser_warning_line: Line2D = $LaserWarningLine

const SHAPE_NORMAL := 0
const SHAPE_STREAMLINE := 1
const SHAPE_DEATH_COLLAPSE := 2

const ATTACK_NONE := 0
const ATTACK_SCAN_WARNING := 1
const ATTACK_SCAN_HOLD := 2
const ATTACK_PROJECTILE_BURST := 3

const DASH_NONE := 0
const DASH_PRE_AIM := 1
const DASH_MOVE := 2
const DASH_RECOVER := 3

const BossStateMachineScript := preload("res://scenes/EntityOrgan/Boss/States/boss_state_machine.gd")
const Phase1StateScript := preload("res://scenes/EntityOrgan/Boss/States/phase1_state.gd")
const Phase2StateScript := preload("res://scenes/EntityOrgan/Boss/States/phase2_state.gd")
const Phase3StateScript := preload("res://scenes/EntityOrgan/Boss/States/phase3_state.gd")
#endregion

#region 生命周期
func _ready() -> void:
	add_to_group("boss")
	current_health = max_health
	_last_pos = global_position
	
	state_machine = BossStateMachineScript.new()
	add_child(state_machine)
	
	_prepare_visuals()
	_initialize_hsm()
	set_contact_damage_enabled(false)
	
	if boss_laser:
		boss_laser.team = LaserBeam2D.BOSS_TEAM
		# 确保 Boss 激光使用正确的材质
		var line = boss_laser.get_node_or_null("Line2D")
		if line and line.material == null:
			line.material = load("res://scenes/EntityOrgan/Boss/boss_laser_shader.tres")
	
	health_changed.emit(current_health, max_health)

func _process(delta: float) -> void:
	if _defeated:
		_update_rainbow_color(delta)
		_rebuild_polygon()
		return
	
	_update_hit_cooldowns(delta)
	_update_rainbow_color(delta)
	_rebuild_polygon()

func _physics_process(delta: float) -> void:
	if _defeated or not is_activated:
		_last_pos = global_position
		return
		
	_is_moving = global_position.distance_to(_last_pos) > 10.0 * delta
	_last_pos = global_position
	_damage_cooldown = maxf(0.0, _damage_cooldown - delta)
	
	state_machine.physics_update(delta)
	_apply_contact_hitbox_damage()

func setup(player: Node2D, camera: Node) -> void:
	_player = player
	_camera = camera

func activate() -> void:
	is_activated = true
	_set_next_attack_cooldown()
#endregion

#region 战斗系统
func receive_hit(hitbox: Area2D) -> bool:
	if _defeated: return false
	if hitbox.has_method("get_team") and hitbox.call("get_team") == LaserBeam2D.BOSS_TEAM:
		return false
		
	var can_take_damage := not force_invulnerable and _visibility_state == 1 # PARTIAL
	if not can_take_damage:
		_play_invulnerable_hit_effect()
		return true
		
	if _damage_cooldown > 0.0:
		_play_soft_hit_flash()
		return true
		
	_damage_cooldown = damage_interval
	_take_damage(int(hitbox.get("damage") if hitbox.get("damage") else 1))
	return true

func _take_damage(amount: int) -> void:
	current_health = maxi(0, current_health - amount)
	health_changed.emit(current_health, max_health)
	_play_damage_hit_effect(amount)
	
	var next_phase = phase
	if current_health <= max_health * 0.33: next_phase = 3
	elif current_health <= max_health * 0.67: next_phase = 2
	
	if next_phase != phase:
		phase = next_phase
		_on_phase_changed()
	
	if current_health <= 0:
		_defeat()

func _defeat() -> void:
	if _defeated: return
	_defeated = true
	if boss_laser: boss_laser.set_active(false)
	
	if _camera and _camera.has_method("set_follow_target"):
		_camera.call("set_follow_target", self)
	
	_shape_mode = SHAPE_DEATH_COLLAPSE
	var tween = create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(self, "scale", Vector2.ZERO, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		if _camera and _player and _camera.has_method("set_follow_target"):
			_camera.call("set_follow_target", _player)
		boss_defeated.emit()
		queue_free()
	)

func _apply_contact_hitbox_damage() -> void:
	if not _contact_damage_enabled or contact_hitbox == null: return
	for area in contact_hitbox.get_overlapping_areas():
		if area.has_method("receive_hit") and not _hit_cooldowns.has(area):
			if area.call("receive_hit", contact_hitbox):
				_hit_cooldowns[area] = contact_hit_interval

func _update_hit_cooldowns(delta: float) -> void:
	for area in _hit_cooldowns.keys():
		if not is_instance_valid(area):
			_hit_cooldowns.erase(area)
			continue
		_hit_cooldowns[area] -= delta
		if _hit_cooldowns[area] <= 0.0: _hit_cooldowns.erase(area)

func set_contact_damage_enabled(enabled: bool) -> void:
	_contact_damage_enabled = enabled and is_activated and not _defeated
	if contact_hitbox:
		contact_hitbox.set_deferred("monitoring", _contact_damage_enabled)
		if hitbox_polygon: hitbox_polygon.set_deferred("disabled", not _contact_damage_enabled)
#endregion

#region 形状与动画
func _rebuild_polygon() -> void:
	if _target_vertex_count < 3: return
	
	var points: PackedVector2Array
	match _shape_mode:
		SHAPE_STREAMLINE: points = _make_streamline_polygon(_target_vertex_count)
		SHAPE_DEATH_COLLAPSE: points = _make_death_polygon(_target_vertex_count)
		_: points = _make_round_polygon(_target_vertex_count)
	
	_shape_vertices = points
	body_polygon.polygon = points
	
	var col_points = Geometry2D.convex_hull(points)
	if hurtbox_polygon:
		hurtbox_polygon.position = hurtbox_offset
		hurtbox_polygon.set_deferred("polygon", col_points)
	if hitbox_polygon:
		hitbox_polygon.position = hitbox_offset
		hitbox_polygon.set_deferred("polygon", col_points)
		
	if core_polygon:
		var core_pts = PackedVector2Array()
		for p in points: core_pts.append(p * core_radius_ratio)
		core_polygon.polygon = core_pts
		
	if boss_visibility:
		boss_visibility.polygon = points
		boss_visibility.force_refresh()

func _make_round_polygon(count: int) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(count):
		var angle = -PI/2 + TAU * i / count
		var wobble = _get_wobble_offset(i)
		var twitch = Vector2.RIGHT.rotated(angle + _hit_twitch_seed) * (body_radius * _hit_twitch * hit_twitch_power)
		pts.append(Vector2.RIGHT.rotated(angle) * body_radius + wobble + twitch)
	return pts

func _get_wobble_offset(index: int) -> Vector2:
	if index >= _wobble_from.size() or index >= _wobble_to.size(): return Vector2.ZERO
	return _wobble_from[index].lerp(_wobble_to[index], _wobble_blend) * wobble_radius

func _start_wobble_tween() -> void:
	if _defeated: return
	_wobble_from = _sample_current_wobble()
	_wobble_to.clear()
	for i in range(_target_vertex_count): _wobble_to.append(Vector2(randf_range(-1,1), randf_range(-1,1)).limit_length(1.0))
	_wobble_blend = 0.0
	
	var dur = wobble_tween_seconds * (wobble_moving_multiplier if _is_moving else wobble_idle_multiplier)
	dur *= (1.0 - wobble_phase_acceleration * (phase - 1))
	
	if _wobble_tween: _wobble_tween.kill()
	_wobble_tween = create_tween()
	_wobble_tween.tween_property(self, "_wobble_blend", 1.0, maxf(0.02, dur)).set_trans(Tween.TRANS_SINE)
	_wobble_tween.finished.connect(_start_wobble_tween)
#endregion

#region 辅助接口 (供状态机使用)
func move_along_orbit(delta: float) -> void:
	_phase_2_angle += delta * 1.8
	var center = _player.global_position if _player else arena_rect.get_center()
	var target = center + Vector2(cos(_phase_2_angle) * 420, sin(_phase_2_angle) * 240)
	target.x = clamp(target.x, arena_rect.position.x + 96, arena_rect.end.x - 96)
	target.y = clamp(target.y, arena_rect.position.y + 80, arena_rect.end.y - 80)
	global_position = global_position.move_toward(target, phase_2_speed * delta)

func begin_laser_attack() -> void:
	_attack_mode = ATTACK_SCAN_WARNING
	_attack_timer = laser_warning_seconds
	_scan_current_direction = (_player.global_position - global_position).normalized() if _player else Vector2.RIGHT
	_update_laser_warning()

func _update_laser_warning() -> void:
	if laser_warning_line:
		var end = _clip_ray_to_viewport(global_position, _scan_current_direction)
		laser_warning_line.points = [Vector2.ZERO, end - global_position]
		laser_warning_line.visible = true

func _clip_ray_to_viewport(src: Vector2, dir: Vector2) -> Vector2:
	var vp = get_viewport()
	if not vp: return src + dir * 1000
	var rect = vp.get_visible_rect()
	# 简化版裁剪
	return src + dir * 1500 

func stop_laser() -> void:
	if boss_laser: boss_laser.set_active(false)
	if laser_warning_line: laser_warning_line.visible = false
	_attack_mode = ATTACK_NONE
#endregion

#region 内部私有
func _initialize_hsm() -> void:
	match phase:
		1: state_machine.change_state(Phase1StateScript.new(self, state_machine))
		2: state_machine.change_state(Phase2StateScript.new(self, state_machine))
		3: state_machine.change_state(Phase3StateScript.new(self, state_machine))

func _on_phase_changed() -> void:
	phase_changed.emit(phase)
	_target_vertex_count = [phase_1_vertices, phase_2_vertices, phase_3_vertices][phase-1]
	_initialize_hsm()

func _prepare_visuals() -> void:
	_wobble_from.clear()
	_wobble_to.clear()
	for i in range(_target_vertex_count):
		_wobble_from.append(Vector2.ZERO)
		_wobble_to.append(Vector2.ZERO)
	_start_wobble_tween()

func _sample_current_wobble() -> Array[Vector2]:
	var res: Array[Vector2] = []
	for i in range(_target_vertex_count):
		var f = _wobble_from[i] if i < _wobble_from.size() else Vector2.ZERO
		var t = _wobble_to[i] if i < _wobble_to.size() else Vector2.ZERO
		res.append(f.lerp(t, _wobble_blend))
	return res

func _update_rainbow_color(_delta: float) -> void:
	if body_polygon:
		var h = fmod(Time.get_ticks_msec() / 1000.0 * rainbow_speed, 1.0)
		body_polygon.color = Color.from_hsv(h, 0.8, 0.9, body_alpha)

func _play_invulnerable_hit_effect() -> void:
	pass

func _play_soft_hit_flash() -> void:
	pass

func _play_damage_hit_effect(_amt: int) -> void:
	_hit_twitch = 1.0
	_hit_twitch_seed = randf() * TAU

func _set_next_attack_cooldown() -> void:
	_attack_cooldown_timer = [attack_cooldown_phase_1, attack_cooldown_phase_2, attack_cooldown_phase_3][phase-1]

func _make_streamline_polygon(count: int) -> PackedVector2Array:
	var pts = PackedVector2Array()
	var angle_base = _dash_direction.angle()
	for i in range(count):
		var local_angle = TAU * i / count
		var rad = body_radius * (1.0 + Vector2.RIGHT.rotated(local_angle).dot(Vector2.RIGHT) * 0.8)
		pts.append(Vector2.RIGHT.rotated(local_angle + angle_base) * rad + _get_wobble_offset(i))
	return pts

func _make_death_polygon(count: int) -> PackedVector2Array:
	return _make_round_polygon(count)

func _on_visibility_state_changed(state: int, _prev: int) -> void:
	_visibility_state = state

func _get_laser_attack_move_scale() -> float:
	if _attack_mode == ATTACK_SCAN_HOLD: return 0.0
	if _attack_mode == ATTACK_SCAN_WARNING: return clampf(_attack_timer / laser_warning_seconds, 0.0, 1.0)
	return 1.0

func _start_open_tween() -> void: pass # 由状态机控制
func _hide_warning_lines() -> void: if laser_warning_line: laser_warning_line.visible = false
func _stop_laser_now() -> void: stop_laser()
func _set_shockwave_radius(_r) -> void: pass
func _prepare_laser_scene_fallback() -> void: pass
func _prepare_projectile_scene_fallback() -> void: pass
func _prepare_warning_lines() -> void: pass
func _prepare_dash_warning_line() -> void: pass
func _prepare_shockwave_line() -> void: pass
func _update_hurtbox_shape() -> void: pass
#endregion
