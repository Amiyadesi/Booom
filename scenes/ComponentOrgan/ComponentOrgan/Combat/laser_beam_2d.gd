extends Area2D
class_name LaserBeam2D

# =============================================================================
# LaserBeam2D
# =============================================================================
# 这个脚本负责一条 2D 激光：
# 1. 从 source_global 沿 direction 发射，先被屏幕边缘裁切。
# 2. 如果射线路径上碰到敌方 Hurtbox / 可碰撞物，会在命中点截断，避免穿透 Boss。
# 3. 如果和敌方激光相交，会在相交点截断，形成“激光对撞”。
# 3. 开火时从枪口向外伸展。
# 4. 停火时冻结当前激光段，然后把“厚度压扁到 0”，不是长度向中心收缩。
# 5. 碰撞体只跟随当前可见的核心激光长度，不会比画面上看到的激光更长。
#
# 调参重点：
# - thickness：核心激光宽度。
# - collision_width_multiplier：实际判定宽度 = thickness * collision_width_multiplier。
# - glow_near_width_multiplier / glow_far_width_multiplier：泛光宽度倍率。
#   如果你觉得泛光比实际碰撞范围大太多，优先降低这两个值。
# =============================================================================

signal beam_updated(start_global: Vector2, end_global: Vector2)
signal beam_started(source_global: Vector2, direction: Vector2)
signal beam_stopped()
signal beam_impact(global_position: Vector2, normal_direction: Vector2, is_clash: bool, intensity: float)

const PLAYER_TEAM := &"player"
const BOSS_TEAM := &"boss"
const LASER_GROUP := &"laser_beams"

@export var team: StringName = PLAYER_TEAM:
	set(value):
		team = value
		_apply_team_collision_mask()

@export var damage: int = 1

# 核心激光的视觉宽度。通常也作为碰撞宽度的基础值。
@export_range(1.0, 64.0, 1.0) var thickness: float = 8.0:
	set(value):
		thickness = value
		_update_shape()

# 实际碰撞体宽度倍率。
# 例如 thickness = 8，collision_width_multiplier = 0.75，则判定宽度是 6。
# 想让“看起来很亮，但是判定更窄”，就把这个值调小。
@export_range(0.1, 3.0, 0.05) var collision_width_multiplier: float = 1.0:
	set(value):
		collision_width_multiplier = value
		_update_shape()

@export var beam_color: Color = Color(0.2, 0.95, 1.0, 0.92):
	set(value):
		beam_color = value
		_apply_visual_colors()

# 同一个目标被持续照射时的伤害间隔。
@export_range(0.02, 2.0, 0.01, "suffix:s") var hit_interval: float = 0.12

# 场景生成后是否默认处于发射状态。
@export var starts_active: bool = false

@export_group("视觉手感")
# 开火伸展时间：越小越像瞬间射出，越大越明显地从枪口延伸出去。
@export_range(0.01, 1.0, 0.01, "suffix:s") var laser_open_seconds: float = 0.09

# 停火压扁时间：停火后整条激光长度保持不变，厚度压扁到 0。
@export_range(0.01, 1.0, 0.01, "suffix:s") var laser_close_seconds: float = 0.16

# 激光宽度呼吸幅度。觉得激光抖动太明显就调小，比如 0.05。
@export_range(0.0, 1.0, 0.01) var pulse_width_factor: float = 0.10

# 激光宽度呼吸周期。
@export_range(0.04, 2.0, 0.01, "suffix:s") var pulse_seconds: float = 0.18

# 停火压扁时是否一起淡出。
# 压扁本身只改变激光厚度；淡出可以避免最后残留一条过亮的细线。
@export var fade_out_while_closing: bool = true

@export_group("宽度和泛光")
# 近层泛光宽度倍率。旧版本是 2.2，这里默认调小，让泛光不至于比判定大太多。
@export_range(0.0, 4.0, 0.05) var glow_near_width_multiplier: float = 1.65:
	set(value):
		glow_near_width_multiplier = value
		_update_shape()

# 远层泛光宽度倍率。旧版本是 4.4，这里默认调小。
@export_range(0.0, 8.0, 0.1) var glow_far_width_multiplier: float = 2.6:
	set(value):
		glow_far_width_multiplier = value
		_update_shape()

# 近层泛光透明度倍率。觉得光太糊就调低。
@export_range(0.0, 1.0, 0.01) var glow_near_alpha: float = 0.1:
	set(value):
		glow_near_alpha = value
		_apply_visual_colors()

# 远层泛光透明度倍率。
@export_range(0.0, 1.0, 0.01) var glow_far_alpha: float = 0.09:
	set(value):
		glow_far_alpha = value
		_apply_visual_colors()

@export_group("特效事件")
@export var use_local_fx: bool = true
@export var use_local_muzzle_fx: bool = true
@export var use_local_impact_fx: bool = true
@export_range(0.01, 0.5, 0.01, "suffix:s") var edge_impact_emit_interval: float = 0.05
@export_range(0.01, 0.5, 0.01, "suffix:s") var clash_emit_interval: float = 0.035
@export_range(0.2, 5.0, 0.1) var edge_impact_intensity: float = 1.0
@export_range(0.2, 8.0, 0.1) var clash_intensity: float = 2.8

# -----------------------------------------------------------------------------
# 运行时状态
# -----------------------------------------------------------------------------
var _source_global := Vector2.ZERO
var _direction := Vector2.RIGHT
var _active := false

# _base_end_global：不考虑激光对撞时，本激光射到屏幕边缘或命中遮挡物后的终点。
# _end_global：考虑激光对撞后的实际终点。
var _base_end_global := Vector2.ZERO
var _end_global := Vector2.ZERO
var _has_clash := false
var _hit_cooldowns: Dictionary = {}

# 视觉进度比例：
# - 开火时：0 -> 1，表示长度从枪口向外伸展。
# - 停火时：1 -> 0，表示冻结后的激光厚度被压扁到 0，长度不再缩短。
var _visual_length_ratio := 1.0:
	set(value):
		_visual_length_ratio = clampf(value, 0.0, 1.0)
		_update_shape()

var _pulse_time := 0.0
var _visual_width_multiplier := 1.0
var _impact_timer := 0.0
var _last_impact_was_clash := false

# 关闭状态专用：
# 停火瞬间会冻结当前激光段，之后不再跟随玩家或者枪口移动。
var _is_closing := false
var _close_start_global := Vector2.ZERO
var _close_end_global := Vector2.ZERO
var _visual_tween: Tween

@onready var _glow_line_far: Line2D = get_node_or_null("GlowLineFar") as Line2D
@onready var _glow_line_near: Line2D = get_node_or_null("GlowLineNear") as Line2D
@onready var _line: Line2D = $Line2D
@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _muzzle_flash_particles: GPUParticles2D = get_node_or_null("MuzzleFlashParticles") as GPUParticles2D
@onready var _muzzle_stream_particles: GPUParticles2D = get_node_or_null("MuzzleStreamParticles") as GPUParticles2D
@onready var _edge_impact_particles: GPUParticles2D = get_node_or_null("EdgeImpactParticles") as GPUParticles2D
@onready var _clash_particles: GPUParticles2D = get_node_or_null("ClashParticles") as GPUParticles2D


func _ready() -> void:
	add_to_group(LASER_GROUP)
	_apply_team_collision_mask()
	_apply_visual_colors()
	_line.width = thickness
	_set_local_fx_emitting(false, false, false)
	set_active(starts_active)


func _process(delta: float) -> void:
	if not visible:
		return

	# 激光宽度呼吸，只影响视觉线条，不影响碰撞体。
	_pulse_time += delta
	var period := maxf(pulse_seconds, 0.001)
	_visual_width_multiplier = 1.0 + sin(_pulse_time * TAU / period) * pulse_width_factor
	_update_shape()


func _physics_process(delta: float) -> void:
	if not _active:
		return
	_tick_hit_cooldowns(delta)
	_refresh_beam(delta)
	_apply_overlapping_hits()


func set_source(source_global: Vector2, direction: Vector2) -> void:
	# 外部通常每帧调用这个函数，把枪口位置和瞄准方向传进来。
	_source_global = source_global
	_direction = direction.normalized() if not direction.is_zero_approx() else Vector2.RIGHT

	if _active:
		_refresh_beam(0.0)
	elif visible and not _is_closing:
		global_position = _source_global
		_update_shape()
	# 关键点：压扁关闭中不处理 source 更新。
	# 否则玩家移动时，已经关闭的激光会被重新拉回玩家身上。


func set_active(active: bool) -> void:
	if active:
		if _active:
			return

		# 如果正在播放关闭动画，又立刻重新开火，先打断关闭动画。
		_is_closing = false
		_active = true
		visible = true
		monitoring = true
		monitorable = true
		if _collision_shape != null:
			_collision_shape.disabled = false
		_hit_cooldowns.clear()
		_visual_length_ratio = 0.0
		_pulse_time = 0.0
		_start_open_tween()
		_play_muzzle_fx()
		_refresh_beam(0.0)
		beam_started.emit(_source_global, _direction)
		return

	# 外部输入脚本可能松开按键后每帧都调用 set_active(false)。
	# 如果不加这个保护，关闭 Tween 会被每帧重启，看起来就会一直抖动。
	if _is_closing:
		return
	if not _active and not visible:
		return

	# 停火时先冻结“当前可见激光段”，然后把这整段激光从厚度方向压扁。
	_freeze_current_visual_segment_for_flatten_close()
	_active = false
	_is_closing = true
	monitoring = false
	monitorable = false
	if _collision_shape != null:
		_collision_shape.disabled = true
	_hit_cooldowns.clear()
	_stop_continuous_fx()
	_start_close_tween()
	beam_stopped.emit()


func is_active() -> bool:
	return _active


func get_team() -> StringName:
	return team


func get_segment_start() -> Vector2:
	return _source_global


func get_segment_end() -> Vector2:
	return _end_global


func get_base_segment_end() -> Vector2:
	return _base_end_global


func force_update_beam() -> void:
	_refresh_beam(0.0)


func _freeze_current_visual_segment_for_flatten_close() -> void:
	# 停火的瞬间，激光不一定已经完全伸展到 _end_global。
	# 所以要按照 _visual_length_ratio 计算“当前玩家真正看到的终点”。
	var visible_end_global := _source_global + (_end_global - _source_global) * _visual_length_ratio
	_close_start_global = _source_global
	_close_end_global = visible_end_global

	# 关闭动画从这个冻结段的完整厚度开始压扁。
	# 注意：长度会保持为 _close_start_global -> _close_end_global；
	# _visual_length_ratio 在关闭阶段只控制“宽度/透明度”，不再控制长度。
	_visual_length_ratio = 1.0


func _refresh_beam(delta: float = 0.0) -> void:
	# 先裁到屏幕边缘，再用物理射线找最近的可命中目标。
	# 这样玩家激光打到 Boss 的 Hurtbox 时，视觉线段和碰撞体都会停在 Boss 表面，
	# 不会继续穿过 Boss 画到屏幕另一边。
	var viewport_end := _clip_ray_to_viewport(_source_global, _direction)
	_base_end_global = _get_blocked_end(viewport_end)
	_end_global = _get_stalemate_end(_base_end_global)
	global_position = _source_global
	_update_shape()
	_update_impact_fx(delta)
	beam_updated.emit(_source_global, _end_global)


func _get_blocked_end(default_end: Vector2) -> Vector2:
	if collision_mask == 0:
		return default_end
	if _source_global.distance_squared_to(default_end) <= 0.001:
		return default_end

	var world := get_world_2d()
	if world == null:
		return default_end

	var query := PhysicsRayQueryParameters2D.create(_source_global, default_end)
	query.collision_mask = collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.exclude = [get_rid()]

	var result := world.direct_space_state.intersect_ray(query)
	if result.is_empty() or not result.has("position"):
		return default_end
	
	# 激光命中交互：如果命中的物体有 receive_hit 方法，主动调用它。
	# 这能让 StaticBody2D（如眼睛平台）也能响应激光照射。
	var collider = result.get("collider")
	if collider and collider.has_method("receive_hit"):
		if float(_hit_cooldowns.get(collider, 0.0)) <= 0.0:
			if collider.call("receive_hit", self):
				_hit_cooldowns[collider] = hit_interval

	return result["position"] as Vector2


func _clip_ray_to_viewport(source_global: Vector2, direction_global: Vector2) -> Vector2:
	var viewport := get_viewport()
	if viewport == null:
		return source_global + direction_global * 4096.0

	# 在 viewport 坐标中计算射线到屏幕矩形的交点，再转回世界坐标。
	var canvas_transform := viewport.canvas_transform
	var source_viewport: Vector2 = canvas_transform * source_global
	var direction_viewport := canvas_transform.basis_xform(direction_global).normalized()
	if direction_viewport.is_zero_approx():
		return source_global

	var viewport_rect := viewport.get_visible_rect()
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

	var end_viewport := source_viewport + direction_viewport * max_distance
	return canvas_transform.affine_inverse() * end_viewport


func _get_stalemate_end(default_end: Vector2) -> Vector2:
	# 检测敌我激光线段是否相交。
	# 如果相交，就把终点截断到最近的交点，并标记为 clash。
	var closest_end := default_end
	var closest_distance := _source_global.distance_squared_to(default_end)
	_has_clash = false
	for node in get_tree().get_nodes_in_group(LASER_GROUP):
		var other := node as LaserBeam2D
		if other == null or other == self or not other.is_active() or other.get_team() == team:
			continue
		var intersection: Variant = _segment_intersection(
			_source_global,
			default_end,
			other.get_segment_start(),
			other.get_base_segment_end()
		)
		if intersection == null:
			continue
		var intersection_point := intersection as Vector2
		var distance := _source_global.distance_squared_to(intersection_point)
		if distance < closest_distance:
			closest_distance = distance
			closest_end = intersection_point
			_has_clash = true
	return closest_end


func _segment_intersection(a_start: Vector2, a_end: Vector2, b_start: Vector2, b_end: Vector2) -> Variant:
	var r := a_end - a_start
	var s := b_end - b_start
	var denominator := r.cross(s)

	# 平行或者共线的特殊处理。
	if is_zero_approx(denominator):
		if not is_zero_approx((b_start - a_start).cross(r)):
			return null
		# 同方向重叠时不算对撞，避免同队或同方向激光误判。
		if r.dot(s) >= 0.0:
			return null
		var midpoint := (a_start + b_start) * 0.5
		if _point_on_segment(midpoint, a_start, a_end) and _point_on_segment(midpoint, b_start, b_end):
			return midpoint
		return null

	var offset := b_start - a_start
	var t := offset.cross(s) / denominator
	var u := offset.cross(r) / denominator
	if t < 0.0 or t > 1.0 or u < 0.0 or u > 1.0:
		return null
	return a_start + r * t


func _point_on_segment(point: Vector2, start: Vector2, end: Vector2) -> bool:
	var segment := end - start
	if segment.length_squared() <= 0.001:
		return point.distance_squared_to(start) <= 0.001
	var projected := (point - start).dot(segment) / segment.length_squared()
	return projected >= 0.0 and projected <= 1.0 and is_zero_approx((point - start).cross(segment))


func _update_shape() -> void:
	if _line == null or _collision_shape == null:
		return

	var local_start := Vector2.ZERO
	var local_end := Vector2.ZERO
	var full_vector := Vector2.ZERO

	if _is_closing and not _active:
		var close_center_global := (_close_start_global + _close_end_global) * 0.5
		full_vector = _close_end_global - _close_start_global
		var half_visual_vector := full_vector * 0.5
		global_position = close_center_global
		local_start = -half_visual_vector
		local_end = half_visual_vector
	else:
		full_vector = _end_global - _source_global
		local_start = Vector2.ZERO
		local_end = full_vector * _visual_length_ratio

	var visual_vector := local_end - local_start
	var visual_length := visual_vector.length()

	# 视觉宽度逻辑：
	var close_width_factor := _visual_length_ratio if _is_closing and not _active else 1.0
	var visual_width := maxf(thickness * _visual_width_multiplier * close_width_factor, 0.01)
	var collision_width := maxf(thickness * collision_width_multiplier, 0.1)

	_apply_visual_colors()
	
	# 如果使用了 Shader，我们通常保持 Line2D 宽度足够大，然后由 Shader 决定内部粗细
	if _line.material is ShaderMaterial:
		# 这里假设 Line2D.width 设为较大值（如 200），Shader 内部处理 thickness
		_update_shader_parameters(visual_width, _visual_length_ratio if not _is_closing else 1.0)
		# 保持物理线条位置和方向正确，但长度总是“拉满”，让 Shader 通过 progress 截断
		var shader_local_end = (full_vector if not _is_closing else (_close_end_global - _close_start_global))
		_set_line_points_and_width(_line, local_start, local_start + shader_local_end, _line.width)
	else:
		_set_line_points_and_width(_line, local_start, local_end, visual_width)

	# 辅助泛光线（如果不使用 Shader 的话）
	_set_line_points_and_width(_glow_line_far, local_start, local_end, visual_width * glow_far_width_multiplier)
	_set_line_points_and_width(_glow_line_near, local_start, local_end, visual_width * glow_near_width_multiplier)

	# 碰撞体只覆盖当前可见长度
	if _collision_shape.shape == null or not (_collision_shape.shape is RectangleShape2D):
		_collision_shape.shape = RectangleShape2D.new()
	var rect_shape := _collision_shape.shape as RectangleShape2D
	
	# 碰撞长度依然受 _visual_length_ratio 控制
	var collision_length = visual_length
	rect_shape.size = Vector2(maxf(collision_length, 1.0), collision_width)
	_collision_shape.position = (local_start + local_end) * 0.5
	_collision_shape.rotation = visual_vector.angle() if visual_length > 0.001 else _direction.angle()
	_collision_shape.disabled = not _active or visual_length <= 0.001

	_update_child_fx_transform(local_start, local_end)


func _update_shader_parameters(current_thickness: float, current_progress: float) -> void:
	var mat = _line.material as ShaderMaterial
	if mat == null: return
	
	# 映射逻辑：将像素宽度转换为 Shader 里的 0.0~0.1 范围 (假设基准 200px)
	var normalized_thickness = (current_thickness / _line.width) * 1
	mat.set_shader_parameter("thickness", normalized_thickness)
	mat.set_shader_parameter("progress", current_progress)
	
	# 同步颜色到 Shader
	var alpha_multiplier := 1.0
	if fade_out_while_closing and _is_closing and not _active:
		alpha_multiplier = smoothstep(0.0, 1.0, _visual_length_ratio)
	
	var c = beam_color
	c.a *= alpha_multiplier
	mat.set_shader_parameter("color", c)


func _set_line_points_and_width(line: Line2D, visual_start: Vector2, visual_end: Vector2, width_value: float) -> void:
	if line == null:
		return
	line.points = PackedVector2Array([visual_start, visual_end])
	line.width = width_value


func _update_child_fx_transform(local_start: Vector2, local_end: Vector2) -> void:
	var beam_vector := local_end - local_start
	var beam_angle := beam_vector.angle() if beam_vector.length_squared() > 0.001 else _direction.angle()

	# 枪口粒子放在线段起点。
	if _muzzle_flash_particles != null:
		_muzzle_flash_particles.position = local_start
		_muzzle_flash_particles.rotation = beam_angle
	if _muzzle_stream_particles != null:
		_muzzle_stream_particles.position = local_start
		_muzzle_stream_particles.rotation = beam_angle

	# 撞击粒子放在线段终点，朝反方向喷。
	if _edge_impact_particles != null:
		_edge_impact_particles.position = local_end
		_edge_impact_particles.rotation = beam_angle + PI
	if _clash_particles != null:
		_clash_particles.position = local_end
		_clash_particles.rotation = beam_angle + PI


func _update_impact_fx(delta: float) -> void:
	if not _active:
		return
	var impact_interval := clash_emit_interval if _has_clash else edge_impact_emit_interval
	var intensity := clash_intensity if _has_clash else edge_impact_intensity
	var is_new_type := _last_impact_was_clash != _has_clash
	_impact_timer -= delta
	if _impact_timer <= 0.0 or is_new_type:
		_impact_timer = impact_interval
		beam_impact.emit(_end_global, -_direction, _has_clash, intensity)
		_last_impact_was_clash = _has_clash
	_update_local_impact_particles(_has_clash)


func _update_local_impact_particles(is_clash: bool) -> void:
	if not use_local_fx or not use_local_impact_fx:
		if _edge_impact_particles != null:
			_edge_impact_particles.emitting = false
		if _clash_particles != null:
			_clash_particles.emitting = false
		return
	if _edge_impact_particles != null:
		_edge_impact_particles.emitting = _active and not is_clash
	if _clash_particles != null:
		_clash_particles.emitting = _active and is_clash


func _set_local_fx_emitting(muzzle_stream: bool, edge_impact: bool, clash: bool) -> void:
	if _muzzle_stream_particles != null:
		_muzzle_stream_particles.emitting = muzzle_stream
	if _edge_impact_particles != null:
		_edge_impact_particles.emitting = edge_impact
	if _clash_particles != null:
		_clash_particles.emitting = clash


func _play_muzzle_fx() -> void:
	if not use_local_fx or not use_local_muzzle_fx:
		return
	if _muzzle_flash_particles != null:
		_muzzle_flash_particles.restart()
		_muzzle_flash_particles.emitting = true
	if _muzzle_stream_particles != null:
		_muzzle_stream_particles.emitting = true


func _stop_continuous_fx() -> void:
	if _muzzle_stream_particles != null:
		_muzzle_stream_particles.emitting = false
	if _edge_impact_particles != null:
		_edge_impact_particles.emitting = false
	if _clash_particles != null:
		_clash_particles.emitting = false


func _start_open_tween() -> void:
	_kill_visual_tween()
	_visual_tween = create_tween()
	_visual_tween.tween_property(self, "_visual_length_ratio", 1.0, laser_open_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _start_close_tween() -> void:
	_kill_visual_tween()
	_visual_tween = create_tween()
	# 关闭阶段这个比例不是“长度比例”，而是“厚度/透明度比例”。
	# 所以效果是整条激光被压扁，而不是两端向中点收缩。
	_visual_tween.tween_property(self, "_visual_length_ratio", 0.0, laser_close_seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_visual_tween.finished.connect(func() -> void:
		if not _active:
			visible = false
			_is_closing = false
			_base_end_global = _source_global
			_end_global = _source_global
			global_position = _source_global
			_update_shape()
	)


func _kill_visual_tween() -> void:
	if _visual_tween != null and is_instance_valid(_visual_tween):
		_visual_tween.kill()


func _apply_visual_colors() -> void:
	# 停火压扁时可选淡出，避免激光最后变成一条过亮的细线。
	var alpha_multiplier := 1.0
	if fade_out_while_closing and _is_closing and not _active:
		alpha_multiplier = smoothstep(0.0, 1.0, _visual_length_ratio)

	if _line != null:
		_line.default_color = _color_with_alpha_factor(beam_color, alpha_multiplier)
	if _glow_line_near != null:
		_glow_line_near.default_color = _color_with_alpha_factor(beam_color, glow_near_alpha * alpha_multiplier)
	if _glow_line_far != null:
		_glow_line_far.default_color = _color_with_alpha_factor(beam_color, glow_far_alpha * alpha_multiplier)


func _color_with_alpha_factor(color: Color, alpha_factor: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(color.a * alpha_factor, 0.0, 1.0))


func _apply_team_collision_mask() -> void:
	# 项目中的层级约定：
	# - layer 4 (8): 玩家
	# - layer 5 (16): Boss / 弹幕
	# - layer 7 (64): 通用挡激光层 (眼睛平台等)
	# - layer 8 (128): 仅挡玩家激光层 (Boss 仆从等)
	match team:
		PLAYER_TEAM:
			collision_layer = 4
			collision_mask = 16 | 64 | 128 # 玩家激光会被 Boss、通用障碍、仆从挡住
		BOSS_TEAM:
			collision_layer = 4
			collision_mask = 8 | 64 # Boss 激光只会被玩家和通用障碍挡住，穿过仆从
		_:
			collision_layer = 4
			collision_mask = 0 | 64


func _tick_hit_cooldowns(delta: float) -> void:
	# 每个被照射目标单独计算受击冷却。
	for area in _hit_cooldowns.keys():
		if not is_instance_valid(area):
			_hit_cooldowns.erase(area)
			continue
		_hit_cooldowns[area] = float(_hit_cooldowns[area]) - delta


func _apply_overlapping_hits() -> void:
	for area in get_overlapping_areas():
		if not area.has_method("receive_hit"):
			continue
		if float(_hit_cooldowns.get(area, 0.0)) > 0.0:
			continue
		# receive_hit 返回 true 才进入冷却。
		# Boss 无敌时也可以返回 true，表示“命中了但不扣血”，这样激光会有命中反馈。
		if area.call("receive_hit", self):
			_hit_cooldowns[area] = hit_interval
