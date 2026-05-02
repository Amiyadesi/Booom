extends Node2D
class_name Stage2BossArena

# =============================================================================
# Stage2BossArena / Boss 房间管理脚本
# =============================================================================
# 这个脚本只处理“房间层面”的事情：
# 1. Boss 血条 UI。
# 2. 监听 Boss 三阶段信号，打开四周墙壁。
# 3. 监听 Boss 冲击波信号，临时封印玩家的暂停相机能力。
#
# 设计原则：Boss 只发信号，不直接知道房间里墙壁叫什么；
# 房间接到信号后，自己决定开哪些门、震屏、改音乐等。
# =============================================================================

signal boss_defeated
signal arena_walls_opened
signal camera_pause_sealed(duration: float)

@export var is_active: bool = false
@export_group("Arena Opening")
@export var open_walls_on_phase3: bool = true
@export_range(0.05, 3.0, 0.01, "suffix:s") var wall_open_seconds: float = 0.45
@export_range(0.0, 512.0, 1.0) var wall_open_distance: float = 120.0
@export var disable_wall_collision_when_open: bool = true

@onready var boss: PolygonBoss = %PolygonBoss
@onready var boss_health_bar: ProgressBar = %BossHealthBar
@onready var bounds: Node2D = get_node_or_null("Bounds") as Node2D
@onready var boss_hud: CanvasLayer = $BossHud

var _player: Node2D
var _camera: Node
var _walls_opened := false



# =============================================================================
#region 生命周期 / 初始化
# =============================================================================
func _ready() -> void:
	if boss != null:
		boss.health_changed.connect(_on_boss_health_changed)
		boss.phase_changed.connect(_on_boss_phase_changed)
		boss.boss_defeated.connect(_on_boss_defeated)
		boss.phase3_arena_open_requested.connect(_on_phase3_arena_open_requested)
		boss.camera_pause_seal_requested.connect(_on_camera_pause_seal_requested)
		boss.phase3_boss_stuck_at_camera_border.connect(_on_boss_stuck_at_camera_border)
		boss.phase3_shockwave_fired.connect(_on_boss_shockwave_fired)
		_on_boss_health_changed(boss.current_health, boss.max_health)

	if not is_active:
		modulate.a = 0.0
		boss_hud.hide()
		process_mode = PROCESS_MODE_DISABLED


func setup(player: Node2D, camera: Node) -> void:
	_player = player
	_camera = camera
	if boss != null:
		boss.setup(player, camera)


func activate() -> void:
	if is_active:
		return
	is_active = true
	process_mode = PROCESS_MODE_INHERIT
	boss_hud.show()
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(self, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in boss_hud.get_children():
		tween.tween_property(i,"modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).from(0)
#endregion



# =============================================================================
#region UI
# =============================================================================
func _on_boss_health_changed(current_health: int, max_health: int) -> void:
	if boss_health_bar == null:
		return
	boss_health_bar.max_value = max_health
	boss_health_bar.value = current_health


func _on_boss_phase_changed(phase: int) -> void:
	if boss_health_bar == null:
		return
	match phase:
		1:
			boss_health_bar.modulate = Color(1.0, 1.0, 1.0, 1.0)
		2:
			boss_health_bar.modulate = Color(1.0, 0.82, 0.55, 1.0)
		_:
			boss_health_bar.modulate = Color(0.82, 0.7, 1.0, 1.0)


func _on_boss_defeated() -> void:
	boss_defeated.emit()
#endregion


# =============================================================================
#region 三阶段开墙
# =============================================================================



func _on_phase3_arena_open_requested() -> void:
	if not open_walls_on_phase3 or _walls_opened:
		return
	_walls_opened = true
	_open_arena_walls()
	arena_walls_opened.emit()


func _open_arena_walls() -> void:
	# 如果你想只开右墙，就只保留 RightWall 那一条。
	# 现在是“四周墙壁打开”：上下左右都往外移动，并可选关闭碰撞。
	var wall_offsets := {
		"Bounds/Ceiling": Vector2(0.0, -wall_open_distance),
		"Bounds/Floor": Vector2(0.0, wall_open_distance),
		"Bounds/LeftWall": Vector2(-wall_open_distance, 0.0),
		"Bounds/RightWall": Vector2(wall_open_distance, 0.0),
	}
	var tween := create_tween()
	for path in wall_offsets.keys():
		var wall := get_node_or_null(path) as Node2D
		if wall == null:
			continue
		if disable_wall_collision_when_open:
			_set_collision_enabled_recursive(wall, false)
		tween.parallel().tween_property(wall, "position", wall.global_position + wall_offsets[path], wall_open_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		# 视觉淡一点，让玩家知道这里已经开了。
		var visual := wall.get_node_or_null("Visual") as CanvasItem
		if visual != null:
			tween.parallel().tween_property(visual, "modulate:a", 0.25, wall_open_seconds)


func _set_collision_enabled_recursive(root: Node, enabled: bool) -> void:
	for child in root.get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", true)
		_set_collision_enabled_recursive(child, enabled)
#endregion


# =============================================================================
#region 相机暂停封印 / 三阶段输出窗口提示
# =============================================================================
func _on_camera_pause_seal_requested(duration: float) -> void:
	# Boss 冲击波后，会临时封印玩家“暂停相机”的能力。
	# 如果此时相机已经被暂停，这里也会把相机处理恢复，避免 Boss 永久卡住。
	if _camera != null:
		_camera.process_mode = Node.PROCESS_MODE_INHERIT

	if _player != null and _player.has_method("seal_camera_pause"):
		_player.call("seal_camera_pause", duration)

	# 如果 Game 节点也实现了 seal_camera_pause，就顺便通知它恢复 UI 暗角等。
	var game := get_tree().get_first_node_in_group("game")
	if game != null:
		game.call("seal_camera_pause", duration)

	camera_pause_sealed.emit(duration)


func _on_boss_stuck_at_camera_border(_position: Vector2) -> void:
	# 这里是玩家输出窗口开始。你可以在这里加音效、慢动作、震屏、UI 提示。
	pass


func _on_boss_shockwave_fired(_position: Vector2, _radius: float) -> void:
	# 这里可以接震屏或全屏闪光。
	pass


#endregion
