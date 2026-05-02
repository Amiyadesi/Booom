extends Area2D
class_name BossMinion

## 三阶段护卫多边形
## 
## 职责：
## - 视觉上像缩小版 Boss (核心 + 变色外壳)
## - 挡在玩家与 Boss 之间，只挡玩家激光
## - 发射淡化的辅助激光

signal minion_destroyed(minion: Node2D)

const PLAYER_TEAM := &"player"
const BOSS_TEAM := &"boss"

@export var max_health: int = 10
@export var shoot_interval: float = 3.0
@export var laser_hold_seconds: float = 1.0
@export var laser_thickness: float = 4.0

var current_health: int
var _player: Node2D
var _laser: LaserBeam2D
var _boss_laser_color: Color = Color.CYAN
var _shoot_timer: float = 0.0
var _destroying: bool = false
var _hit_flash: float = 0.0

@onready var visual: Polygon2D = $Visual
@onready var core_visual: Polygon2D = $Core
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	current_health = max_health
	# 碰撞层：16 (BOSS) | 128 (仅挡玩家激光层)
	collision_layer = 16 | 128
	collision_mask = 8 # 检测玩家
	
	_player = get_tree().get_first_node_in_group("player")
	
	# 获取 Boss 激光颜色
	var boss = get_tree().get_first_node_in_group("boss")
	if boss and boss.has_node("%BossLaserBeam"):
		var bl = boss.get_node("%BossLaserBeam") as LaserBeam2D
		_boss_laser_color = bl.beam_color
	
	_ensure_laser()
	_rebuild_visual()
	_shoot_timer = randf_range(1.0, 2.0)
	
	# 出场动画
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if _destroying: return
	
	visual.rotation += delta * 0.5
	core_visual.rotation -= delta * 0.3
	
	_update_colors(delta)
	
	if _laser and not _laser.is_active():
		_shoot_timer -= delta
		if _shoot_timer <= 0.0 and _player:
			_fire_laser()


func _ensure_laser() -> void:
	var laser_scene = load("uid://dogsc4rbmfvjk") as PackedScene
	if laser_scene:
		_laser = laser_scene.instantiate() as LaserBeam2D
		_laser.team = BOSS_TEAM
		_laser.thickness = laser_thickness
		
		# 颜色变淡且透明
		var pale = _boss_laser_color.lerp(Color.WHITE, 0.4)
		pale.a *= 0.6
		_laser.beam_color = pale
		
		_laser.set_active(false)
		add_child(_laser)
		
		# 材质独立
		var line = _laser.get_node_or_null("Line2D")
		if line and line.material:
			line.material = line.material.duplicate()


func _fire_laser() -> void:
	if not _laser or not _player: return
	var dir = (_player.global_position - global_position).normalized()
	_laser.set_source(global_position, dir)
	_laser.set_active(true)
	
	var t = create_tween()
	t.tween_interval(laser_hold_seconds)
	t.tween_callback(func(): if _laser: _laser.set_active(false))
	_shoot_timer = shoot_interval + randf_range(-0.5, 0.5)


func receive_hit(hitbox: Area2D) -> bool:
	if _destroying: return false
	
	# 检查来源：如果是 Boss 激光，则不阻挡
	if hitbox.has_method("get_team") and hitbox.call("get_team") == BOSS_TEAM:
		return false
		
	var dmg = int(hitbox.get("damage") if hitbox.get("damage") else 1)
	_take_damage(dmg)
	return true


func _take_damage(amount: int) -> void:
	current_health -= amount
	_hit_flash = 1.0
	if current_health <= 0:
		_destroy()


func _destroy() -> void:
	if _destroying: return
	_destroying = true
	minion_destroyed.emit(self)
	var t = create_tween()
	t.tween_property(self, "scale", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.tween_callback(queue_free)


func _update_colors(delta: float) -> void:
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	var base_col = Color(0.8, 0.2, 0.2, 0.8)
	visual.color = base_col.lerp(Color.WHITE, _hit_flash)
	core_visual.color = Color(0.2, 0.1, 0.1, 0.95)


func _rebuild_visual() -> void:
	var pts = PackedVector2Array()
	var sides = 6
	for i in range(sides):
		var a = TAU * i / sides
		pts.append(Vector2.RIGHT.rotated(a) * 32.0)
	visual.polygon = pts
	
	var core_pts = PackedVector2Array()
	for p in pts: core_pts.append(p * 0.4)
	core_visual.polygon = core_pts
	
	if collision_shape:
		var s = CircleShape2D.new()
		s.radius = 32.0
		collision_shape.shape = s
