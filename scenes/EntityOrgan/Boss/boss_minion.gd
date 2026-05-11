extends Area2D
class_name BossMinion

signal minion_destroyed(minion: Node2D)

const PLAYER_TEAM := &"player"
const BOSS_TEAM := &"boss"
const DEFAULT_LASER_SCENE := preload("res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn")

@export_group("Combat")
@export var max_health: int = 10
@export_range(0.25, 8.0, 0.05, "suffix:s") var shoot_interval: float = 3.0
@export_range(0.15, 3.0, 0.05, "suffix:s") var laser_hold_seconds: float = 0.82
@export_range(1.0, 12.0, 0.5) var laser_thickness: float = 4.0

@export_group("Guard")
@export_range(64.0, 360.0, 4.0) var guard_distance_from_boss: float = 175.0
@export_range(24.0, 180.0, 4.0) var guard_slot_spacing: float = 82.0
@export_range(1.0, 20.0, 0.5) var guard_follow_lerp_speed: float = 8.0
@export_range(0.0, 80.0, 2.0) var guard_below_arc_height: float = 24.0

enum GuardLayout {
	TOWARD_PLAYER,
	BELOW_BOSS,
	LEFT_OF_BOSS,
}

@export var guard_layout: GuardLayout = GuardLayout.TOWARD_PLAYER

@export_group("Shape")
@export_range(3, 12, 1) var vertex_count: int = 7
@export_range(12.0, 72.0, 1.0) var body_radius: float = 34.0
@export_range(0.15, 0.75, 0.01) var core_radius_ratio: float = 0.42
@export_range(0.0, 18.0, 1.0) var wobble_radius: float = 5.0
@export_range(0.0, 1080.0, 5.0, "suffix:deg/s") var spin_degrees_per_second: float = 130.0

var current_health: int
var _boss: Node2D
var _player: Node2D
var _laser: LaserBeam2D
var _slot_index := 0
var _slot_count := 1
var _shoot_timer := 0.0
var _destroying := false
var _hit_flash := 0.0
var _wobble_seed := 0.0
var _body_color := Color(0.85, 0.18, 1.0, 0.82)
var _core_color := Color(0.18, 0.08, 0.32, 0.94)
var _laser_color := Color.CYAN
var _active_laser_direction := Vector2.RIGHT

@onready var visual: Polygon2D = $Visual
@onready var core_visual: Polygon2D = $Core
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	current_health = max_health
	collision_layer = 16 | 128
	collision_mask = 8
	monitoring = true
	monitorable = true
	_player = get_tree().get_first_node_in_group("player") as Node2D
	_boss = get_tree().get_first_node_in_group("boss") as Node2D
	_wobble_seed = randf() * TAU
	_sync_from_boss()
	_ensure_laser()
	_rebuild_visual()
	_shoot_timer = randf_range(0.75, 1.65)
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func setup_guard(boss: Node2D, player: Node2D, slot_index: int, slot_count: int) -> void:
	_boss = boss
	_player = player
	set_guard_slot(slot_index, slot_count)
	_sync_from_boss()
	_ensure_laser()
	_update_guard_position(1.0)


func set_guard_slot(slot_index: int, slot_count: int) -> void:
	_slot_index = maxi(slot_index, 0)
	_slot_count = maxi(slot_count, 1)


func set_guard_layout_below_boss(enabled: bool) -> void:
	guard_layout = GuardLayout.BELOW_BOSS if enabled else GuardLayout.TOWARD_PLAYER


func set_guard_layout_left_of_boss(enabled: bool) -> void:
	guard_layout = GuardLayout.LEFT_OF_BOSS if enabled else GuardLayout.TOWARD_PLAYER


func force_guard_position() -> void:
	_sync_from_boss()
	_update_guard_position(1.0)


func destroy_from_boss_death() -> void:
	_destroy()


func _process(delta: float) -> void:
	if _destroying:
		return
	_sync_from_boss()
	_update_guard_position(delta)
	_rebuild_visual()
	_apply_colors(delta)
	visual.rotation += deg_to_rad(spin_degrees_per_second) * delta
	core_visual.rotation -= deg_to_rad(spin_degrees_per_second * 0.55) * delta
	_tick_laser(delta)


func receive_hit(hitbox: Area2D) -> bool:
	if _destroying:
		return false
	if _get_source_team(hitbox) != PLAYER_TEAM:
		return false
	_take_damage(_get_hitbox_damage(hitbox))
	return true


func _take_damage(amount: int) -> void:
	current_health = maxi(current_health - maxi(amount, 1), 0)
	_hit_flash = 1.0
	if current_health <= 0:
		_destroy()


func _destroy() -> void:
	if _destroying:
		return
	_destroying = true
	if _laser != null:
		_laser.set_active(false)
	minion_destroyed.emit(self)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _update_guard_position(delta: float) -> void:
	if _boss == null or not is_instance_valid(_boss):
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	var direction_to_player := Vector2.LEFT
	if _player != null:
		var to_player := _player.global_position - _boss.global_position
		if not to_player.is_zero_approx():
			direction_to_player = to_player.normalized()

	var tangent := Vector2(-direction_to_player.y, direction_to_player.x)
	var centered_slot := float(_slot_index) - (float(_slot_count) - 1.0) * 0.5
	var target_position := _boss.global_position + direction_to_player * guard_distance_from_boss + tangent * centered_slot * guard_slot_spacing
	if guard_layout == GuardLayout.BELOW_BOSS:
		var arc_drop := guard_below_arc_height * (1.0 - clampf(absf(centered_slot), 0.0, 1.0))
		target_position = _boss.global_position + Vector2(centered_slot * guard_slot_spacing, guard_distance_from_boss + arc_drop)
	elif guard_layout == GuardLayout.LEFT_OF_BOSS:
		var arc_push := guard_below_arc_height * (1.0 - clampf(absf(centered_slot), 0.0, 1.0))
		target_position = _boss.global_position + Vector2(-guard_distance_from_boss - arc_push, centered_slot * guard_slot_spacing)
	var weight := 1.0 if delta >= 0.99 else clampf(delta * guard_follow_lerp_speed, 0.0, 1.0)
	global_position = global_position.lerp(target_position, weight)


func _tick_laser(delta: float) -> void:
	if _laser == null:
		return
	if _laser.is_active():
		_laser.set_source(global_position, _active_laser_direction)
		return
	_shoot_timer -= delta
	if _shoot_timer <= 0.0:
		_fire_laser()


func _ensure_laser() -> void:
	if _laser != null and is_instance_valid(_laser):
		_update_laser_visual()
		return

	_laser = DEFAULT_LASER_SCENE.instantiate() as LaserBeam2D
	if _laser == null:
		return
	_laser.team = BOSS_TEAM
	_laser.thickness = laser_thickness
	_laser.set_active(false)
	add_child(_laser)
	_update_laser_visual()


func _fire_laser() -> void:
	if _laser == null or _player == null or not is_instance_valid(_player):
		_shoot_timer = shoot_interval
		return
	var direction := _player.global_position - global_position
	if direction.is_zero_approx():
		_shoot_timer = shoot_interval
		return
	_update_laser_visual()
	_active_laser_direction = direction.normalized()
	_laser.set_source(global_position, _active_laser_direction)
	_laser.set_active(true)
	var tween := create_tween()
	tween.tween_interval(laser_hold_seconds)
	tween.tween_callback(func() -> void:
		if _laser != null and is_instance_valid(_laser):
			_laser.set_active(false)
	)
	_shoot_timer = maxf(0.25, shoot_interval + randf_range(-0.45, 0.45))


func _sync_from_boss() -> void:
	if _boss == null or not is_instance_valid(_boss):
		return
	var body := _boss.get_node_or_null("Body") as Polygon2D
	var core := _boss.get_node_or_null("Core") as Polygon2D
	if body != null:
		_body_color = body.color
	if core != null:
		_core_color = core.color
	var boss_laser := _boss.get_node_or_null("BossLaserBeam") as LaserBeam2D
	if boss_laser != null:
		_laser_color = boss_laser.beam_color


func _update_laser_visual() -> void:
	if _laser == null:
		return
	var pale := _laser_color.lerp(Color.WHITE, 0.45)
	pale.a *= 0.62
	_laser.beam_color = pale
	_laser.thickness = laser_thickness

	var boss_line_material: Material = null
	if _boss != null and is_instance_valid(_boss):
		var boss_laser := _boss.get_node_or_null("BossLaserBeam") as LaserBeam2D
		if boss_laser != null:
			var boss_line := boss_laser.get_node_or_null("Line2D") as Line2D
			if boss_line != null:
				boss_line_material = boss_line.material
	var line := _laser.get_node_or_null("Line2D") as Line2D
	if line != null:
		if boss_line_material != null:
			line.material = boss_line_material.duplicate()
		elif line.material != null:
			line.material = line.material.duplicate()


func _apply_colors(delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	visual.color = _body_color.lerp(Color.WHITE, _hit_flash)
	core_visual.color = _core_color.lerp(Color.WHITE, _hit_flash * 0.5)


func _rebuild_visual() -> void:
	var points := PackedVector2Array()
	for i in range(maxi(vertex_count, 3)):
		var angle := TAU * float(i) / float(maxi(vertex_count, 3))
		var wobble := sin(Time.get_ticks_msec() * 0.002 + _wobble_seed + float(i) * 1.7) * wobble_radius
		points.append(Vector2.RIGHT.rotated(angle) * (body_radius + wobble))
	visual.polygon = points

	var core_points := PackedVector2Array()
	for point in points:
		core_points.append(point * core_radius_ratio)
	core_visual.polygon = core_points

	if collision_shape != null:
		var shape := collision_shape.shape as CircleShape2D
		if shape == null:
			shape = CircleShape2D.new()
		shape.radius = body_radius
		collision_shape.shape = shape


func _get_source_team(hitbox: Area2D) -> StringName:
	if hitbox == null:
		return &""
	if hitbox.has_method("get_team"):
		var method_team = hitbox.call("get_team")
		return method_team if method_team is StringName else StringName(str(method_team))
	var team_value = hitbox.get("team")
	if team_value == null:
		return &""
	return team_value if team_value is StringName else StringName(str(team_value))


func _get_hitbox_damage(hitbox: Area2D) -> int:
	if hitbox == null:
		return 1
	var damage_value = hitbox.get("damage")
	return maxi(int(damage_value) if damage_value != null else 1, 1)
