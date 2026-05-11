extends Area2D
class_name PolygonBossProjectile2D

signal projectile_destroyed(global_position: Vector2)

const PLAYER_TEAM := &"player"
const BOSS_TEAM := &"boss"

# ============================================================
# 基础战斗区：阵营、伤害、血量、阶段
# ============================================================
@export var team: StringName = BOSS_TEAM
@export var damage: int = 1
## 弹幕本身也能被玩家持续激光打爆，目前激光一下就死。
@export var max_health: int = 1
@export var phase: int = 1
@export var vertex_count: int = 7

# ============================================================
# 外观区：边数、大小、蠕动、旋转、彩色变化
# ============================================================
@export_range(8.0, 64.0, 1.0) var radius: float = 18.0
@export_range(0.0, 24.0, 1.0) var wobble_radius: float = 4.0
@export_range(0.05, 1.0, 0.01, "suffix:s") var wobble_tween_seconds: float = 0.18
## 弹幕存活时间
@export_range(0.2, 20.0, 0.1, "suffix:s") var lifetime: float = 5.0
@export_range(0.0, 1080.0, 5.0, "suffix:deg/s") var spin_degrees_per_second: float = 210.0
@export_range(0.02, 1.0, 0.01, "suffix:s") var hit_interval: float = 0.16
@export_range(0.0, 3.0, 0.01) var rainbow_speed: float = 0.7
@export_range(0.0, 1.0, 0.01) var color_alpha: float = 0.9

# ============================================================
# 可见性/相交规则区：沿用 Boss 的 PARTIAL 才生效规则
# ============================================================
@export var require_partial_visibility_to_damage: bool = false
@export var destroy_when_player_laser_hits_partial: bool = true

var velocity := Vector2.RIGHT * 200.0
var current_health: int = 1
var _visibility_state := MainViewportPolygonVisibility2D.VisibilityState.NONE
var _hit_cooldowns: Dictionary = {}
var _wobble_from: Array[Vector2] = []
var _wobble_to: Array[Vector2] = []
var _wobble_blend := 0.0
var _wobble_tween: Tween
var _destroying := false
var _hit_flash := 0.0

@onready var body_polygon: Polygon2D = get_node_or_null("Body") as Polygon2D
@onready var core_polygon: Polygon2D = get_node_or_null("Core") as Polygon2D
@onready var visibility_checker: MainViewportPolygonVisibility2D = get_node_or_null("ProjectileVisibility") as MainViewportPolygonVisibility2D
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var pop_particles: GPUParticles2D = get_node_or_null("PopParticles") as GPUParticles2D


func _ready() -> void:
	current_health = max_health
	# 这里用 16，是为了让玩家激光的 collision_mask = 16 可以扫到弹幕。
	# 弹幕自己的 collision_mask = 8，用来检测玩家 Hurtbox。
	collision_layer = 16
	collision_mask = 8
	monitoring = true
	monitorable = true
	_reset_wobble_arrays(maxi(3, vertex_count))
	_rebuild_polygon()
	_start_wobble_tween()
	if visibility_checker != null:
		visibility_checker.visibility_state_changed.connect(Callable(self, "_on_visibility_state_changed"))
		# 监听可见性更新：如果完全离开屏幕（NONE）则销毁。
		if visibility_checker.has_signal("visibility_state_updated"):
			visibility_checker.visibility_state_updated.connect(Callable(self, "_on_visibility_updated"))
		_visibility_state = visibility_checker.get_visibility_state()
	else:
		# 没有配置可见性检测节点时，默认认为是 PARTIAL，避免弹幕完全没有伤害/不能被击破。
		_visibility_state = MainViewportPolygonVisibility2D.VisibilityState.PARTIAL


func _on_visibility_updated(state: int) -> void:
	if state == 0: # NONE
		_destroy(false)


func _physics_process(delta: float) -> void:
	if _destroying:
		return
	global_position += velocity * delta
	rotation += deg_to_rad(spin_degrees_per_second) * delta
	lifetime -= delta
	if lifetime <= 0.0:
		_destroy(false)
		return
	_tick_hit_cooldowns(delta)
	_apply_hits()
	_rebuild_polygon()
	_update_color(delta)


func set_motion(direction: Vector2, speed: float) -> void:
	var dir := direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT
	velocity = dir * speed
	rotation = dir.angle()


func set_phase(next_phase: int) -> void:
	phase = maxi(1, next_phase)
	match phase:
		1:
			set_vertex_count(7)
		2:
			set_vertex_count(9)
		_:
			set_vertex_count(13)


func set_vertex_count(next_count: int) -> void:
	vertex_count = maxi(3, next_count)
	_reset_wobble_arrays(vertex_count)
	_rebuild_polygon()


func get_team() -> StringName:
	return team


func receive_hit(hitbox: Area2D) -> bool:
	# 玩家激光持续命中弹幕时调用。
	# 注意：命中本身返回 true，让激光知道“碰到了东西”；但是否扣弹幕血量仍然看 PARTIAL 规则。
	if _destroying:
		return false
	if hitbox != null and hitbox.has_method("get_team") and hitbox.call("get_team") != PLAYER_TEAM:
		return false

	if destroy_when_player_laser_hits_partial and _can_apply_effect():
		var hit_damage := int(hitbox.get("damage")) if hitbox != null else 1
		_take_damage(maxi(hit_damage, 1))
	else:
		_play_hit_flash(0.35)
	return true


func _take_damage(amount: int) -> void:
	current_health = maxi(current_health - amount, 0)
	_play_hit_flash(1.0)
	if current_health <= 0:
		_destroy(true)


func _play_hit_flash(power: float) -> void:
	_hit_flash = maxf(_hit_flash, power)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.12, 0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _apply_hits() -> void:
	# 弹幕默认只要在主视口内就能伤害玩家；不再要求 PARTIAL。
	# 否则弹幕完全位于屏幕内时 _visibility_state == FULL，反而永远打不到玩家。
	if not _can_apply_effect():
		return
	for area in get_overlapping_areas():
		if not area.has_method("receive_hit"):
			continue
		if float(_hit_cooldowns.get(area, 0.0)) > 0.0:
			continue
		
		if area.call("receive_hit", self):
			_hit_cooldowns[area] = hit_interval
			_destroy(true) # 命中后带粒子效果消失
			break


func _can_apply_effect() -> bool:
	return _visibility_state != MainViewportPolygonVisibility2D.VisibilityState.NONE


func is_partial() -> bool:
	return _visibility_state == MainViewportPolygonVisibility2D.VisibilityState.PARTIAL


func _tick_hit_cooldowns(delta: float) -> void:
	for area in _hit_cooldowns.keys():
		if not is_instance_valid(area):
			_hit_cooldowns.erase(area)
			continue
		_hit_cooldowns[area] = float(_hit_cooldowns[area]) - delta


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
	if _destroying:
		return
	if _wobble_tween != null and _wobble_tween.is_valid():
		_wobble_tween.kill()
	_wobble_from = _sample_current_wobble()
	_wobble_to.clear()
	for i in range(vertex_count):
		_wobble_to.append(_random_wobble_vector())
	_wobble_blend = 0.0
	_wobble_tween = create_tween()
	_wobble_tween.tween_property(self, "_wobble_blend", 1.0, wobble_tween_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_wobble_tween.finished.connect(Callable(self, "_start_wobble_tween"))


func _sample_current_wobble() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in range(vertex_count):
		var from_value := _wobble_from[i] if i < _wobble_from.size() else Vector2.ZERO
		var to_value := _wobble_to[i] if i < _wobble_to.size() else Vector2.ZERO
		result.append(from_value.lerp(to_value, _wobble_blend))
	return result


func _rebuild_polygon() -> void:
	var count := maxi(3, vertex_count)
	var points := PackedVector2Array()
	for i in range(count):
		var t := float(i) / float(count)
		var angle := -PI * 0.5 + TAU * t
		var radial := radius * (1.0 + 0.12 * sin(float(i) * 1.73 + float(phase)))
		var wobble := Vector2.ZERO
		if i < _wobble_from.size() and i < _wobble_to.size():
			wobble = _wobble_from[i].lerp(_wobble_to[i], _wobble_blend) * wobble_radius
		points.append(Vector2.RIGHT.rotated(angle) * radial + wobble)
	if body_polygon != null:
		body_polygon.polygon = points
	if core_polygon != null:
		var core_points := PackedVector2Array()
		for p in points:
			core_points.append(p * 0.45)
		core_polygon.polygon = core_points
	if visibility_checker != null:
		visibility_checker.polygon = points
		visibility_checker.force_refresh()
	if collision_shape != null:
		if collision_shape.shape == null or not (collision_shape.shape is CircleShape2D):
			collision_shape.shape = CircleShape2D.new()
		(collision_shape.shape as CircleShape2D).radius = radius + wobble_radius + 3.0


func _update_color(delta: float) -> void:
	var hue := fmod(Time.get_ticks_msec() / 1000.0 * rainbow_speed + float(phase) * 0.17, 1.0)
	var body_color := Color.from_hsv(hue, 0.8, 1.0, color_alpha).lerp(Color.WHITE, _hit_flash)
	var core_color := Color.from_hsv(fmod(hue + 0.5, 1.0), 0.65, 0.4, 0.92).lerp(Color(1.0, 0.45, 0.25, 1.0), _hit_flash)
	if body_polygon != null:
		body_polygon.color = body_color
	if core_polygon != null:
		core_polygon.color = core_color
	_hit_flash = maxf(0.0, _hit_flash - delta * 8.0)


func _destroy(with_particles: bool) -> void:
	if _destroying:
		return
	_destroying = true
	
	# 这里经常由 area_entered / receive_hit 的物理回调触发。
	# 直接改 monitorable 会遇到 “Function blocked during in/out signal”，
	# 所以整段物理禁用延迟到当前查询刷新之后再执行。
	call_deferred("_disable_physics_after_destroy")
	
	# 消失动画：先缩小再销毁
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(self, "modulate:a", 0.0, 0.1)
	
	if with_particles and pop_particles != null:
		var particle_parent := get_parent()
		pop_particles.global_position = global_position
		if particle_parent != null:
			pop_particles.reparent(particle_parent, true)
		pop_particles.restart()
		pop_particles.finished.connect(Callable(pop_particles, "queue_free"))
	
	projectile_destroyed.emit(global_position)
	tween.chain().tween_callback(queue_free)


func _disable_physics_after_destroy() -> void:
	monitoring = false
	monitorable = false
	if collision_shape != null:
		collision_shape.disabled = true


func _on_visibility_state_changed(state: MainViewportPolygonVisibility2D.VisibilityState, _previous_state: MainViewportPolygonVisibility2D.VisibilityState) -> void:
	_visibility_state = state
