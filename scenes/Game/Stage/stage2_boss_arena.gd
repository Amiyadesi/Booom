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
signal boss_death_started
signal arena_walls_opened
signal camera_pause_sealed(duration: float)

const NORMAL_CAMERA_LIMIT_AREA := NodePath("../Area2D/CollisionShape2D")
const PHASE3_CAMERA_LIMIT_AREA := NodePath("../BossFightArea2D/CollisionShape2D")

@export var is_active: bool = false
@export_group("Arena Opening")
@export var open_walls_on_phase3: bool = true
@export_range(0.05, 3.0, 0.01, "suffix:s") var wall_open_seconds: float = 0.45
@export_range(0.0, 512.0, 1.0) var wall_open_distance: float = 120.0
@export var disable_wall_collision_when_open: bool = true
@export_group("Defeat")
@export_range(6.0, 7.0, 0.1, "suffix:s") var defeat_sequence_seconds: float = 6.4

@onready var boss: PolygonBoss = %PolygonBoss
@onready var boss_health_bar: ProgressBar = %BossHealthBar
@onready var bounds: Node2D = get_node_or_null("Bounds") as Node2D
@onready var boss_hud: CanvasLayer = $BossHud
@onready var phase3_chase_platform_spawner: Node = get_node_or_null("Phase3ChasePlatformSpawner")
@onready var phase3_chase_coordinator: Node = get_node_or_null("Phase3ChaseCoordinator")
@onready var phase3_return_portal: Area2D = get_node_or_null("Phase3ReturnPortal") as Area2D
@onready var boss_room_arrival_portal: Area2D = get_node_or_null("BossRoomArrivalPortal") as Area2D
@onready var boss_defeat_landing_marker: Marker2D = get_node_or_null("BossDefeatLandingMarker") as Marker2D
@onready var boss_room_return_point: Marker2D = get_node_or_null("BossRoomReturnPoint") as Marker2D
@onready var bg_layer: CanvasLayer = get_node_or_null("BgLayer") as CanvasLayer
@onready var bg_rect: ColorRect = get_node_or_null("BgLayer/BgRect") as ColorRect

var _player: Node2D
var _camera: Node
var phase3_external_return_point: Node2D
var phase3_external_arrival_portal: Node2D
var _walls_opened := false
var _phase3_active := false
var _defeat_sequence_started := false
var _bg_layer_tween: Tween



# =============================================================================
#region 生命周期 / 初始化
# =============================================================================
func _ready() -> void:
	if boss != null:
		boss.health_changed.connect(_on_boss_health_changed)
		boss.phase_changed.connect(_on_boss_phase_changed)
		boss.boss_death_started.connect(_on_boss_death_started)
		boss.boss_defeated.connect(_on_boss_defeated)
		boss.phase3_arena_open_requested.connect(_on_phase3_arena_open_requested)
		boss.camera_pause_seal_requested.connect(_on_camera_pause_seal_requested)
		boss.phase3_boss_stuck_at_camera_border.connect(_on_boss_stuck_at_camera_border)
		boss.phase3_shockwave_fired.connect(_on_boss_shockwave_fired)
		_on_boss_health_changed(boss.current_health, boss.max_health)

	_set_boss_bg_visible(false, true)

	if not is_active:
		if boss != null and boss.has_method("set_activated"):
			boss.call("set_activated", false)
		modulate.a = 0.0
		boss_hud.hide()
		process_mode = PROCESS_MODE_DISABLED

	if phase3_chase_platform_spawner != null and phase3_chase_platform_spawner.has_method("deactivate"):
		phase3_chase_platform_spawner.call("deactivate")
	if phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("set_return_portal_enabled"):
		phase3_chase_coordinator.call("set_return_portal_enabled", false)
	else:
		_set_portal_enabled(false)
	if phase3_return_portal != null and phase3_return_portal.has_signal("portal_activated"):
		phase3_return_portal.portal_activated.connect(_on_phase3_return_portal_activated)
	if boss_room_arrival_portal != null and boss_room_arrival_portal.has_method("set_enabled"):
		boss_room_arrival_portal.call("set_enabled", false)


func setup(player: Node2D, camera: Node) -> void:
	_player = player
	_camera = camera
	_set_stage2_camera_limit_area(NORMAL_CAMERA_LIMIT_AREA)
	if boss != null:
		boss.setup(player, camera)


func set_phase3_external_return_point(point: Node2D) -> void:
	phase3_external_return_point = point


func set_phase3_external_arrival_portal(portal: Node2D) -> void:
	phase3_external_arrival_portal = portal
	if phase3_external_arrival_portal != null and phase3_external_arrival_portal.has_method("set_enabled"):
		phase3_external_arrival_portal.call("set_enabled", false)


func reveal_boss_room_focus(player_node: Node2D = null, camera_node: Node = null) -> void:
	if player_node != null:
		_player = player_node
	if camera_node != null:
		_camera = camera_node

	process_mode = PROCESS_MODE_INHERIT
	modulate.a = maxf(modulate.a, 0.42)
	_set_boss_bg_visible(true)
	if boss_hud != null:
		boss_hud.hide()
	if boss != null and is_instance_valid(boss):
		boss.visible = true
		if boss.has_method("set_activated"):
			boss.call("set_activated", false)
		_set_camera_follow_target(boss)

	await get_tree().create_timer(1.35).timeout
	if _player != null:
		_set_camera_follow_target(_player)
	if not is_active:
		process_mode = PROCESS_MODE_DISABLED


func activate() -> void:
	if is_active:
		return
	is_active = true
	process_mode = PROCESS_MODE_INHERIT
	if boss != null and boss.has_method("set_activated"):
		boss.call("set_activated", true)
	_set_boss_bg_visible(true)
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
			_begin_phase3_chase()


func _on_boss_death_started() -> void:
	boss_death_started.emit()


func _set_boss_bg_visible(visible: bool, immediate: bool = false) -> void:
	if bg_layer == null:
		return
	if _bg_layer_tween != null:
		_bg_layer_tween.kill()
		_bg_layer_tween = null

	if bg_rect == null:
		bg_layer.visible = visible
		return

	var target_alpha := 1.0 if visible else 0.0
	if immediate:
		bg_rect.modulate.a = target_alpha
		bg_layer.visible = visible
		return

	bg_layer.visible = true
	_bg_layer_tween = create_tween()
	_bg_layer_tween.tween_property(bg_rect, "modulate:a", target_alpha, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if not visible:
		var layer := bg_layer
		_bg_layer_tween.finished.connect(func() -> void:
			if is_instance_valid(layer):
				layer.visible = false
		)


func _on_boss_defeated() -> void:
	if _defeat_sequence_started:
		return
	_defeat_sequence_started = true
	_play_boss_defeat_sequence()


func apply_defeated_state() -> void:
	is_active = false
	_phase3_active = false
	_defeat_sequence_started = true
	process_mode = PROCESS_MODE_INHERIT
	modulate.a = 1.0
	boss_hud.hide()
	_set_boss_bg_visible(false)
	_clear_phase3_chase_minions()
	if phase3_chase_platform_spawner != null and phase3_chase_platform_spawner.has_method("deactivate"):
		phase3_chase_platform_spawner.call("deactivate")
	if phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("finish_chase_without_return_portal"):
		phase3_chase_coordinator.call("finish_chase_without_return_portal", _player, _camera)
	elif phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("finish_chase"):
		phase3_chase_coordinator.call("finish_chase", _player, _camera)
		_set_portal_enabled(false)
	if open_walls_on_phase3 and not _walls_opened:
		_walls_opened = true
		_open_arena_walls_immediate()
	if boss != null and is_instance_valid(boss):
		if boss.has_method("set_activated"):
			boss.call("set_activated", false)
		boss.visible = false
		boss.process_mode = PROCESS_MODE_DISABLED
		_set_collision_enabled_recursive(boss, false)
	_set_portal_enabled(false)
	if boss_room_arrival_portal != null and boss_room_arrival_portal.has_method("set_enabled"):
		boss_room_arrival_portal.call("set_enabled", false)
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("force_camera_pause"):
		game.call("force_camera_pause", false)
	if game != null and game.has_method("set_camera_pause_cooldown_seconds"):
		game.call("set_camera_pause_cooldown_seconds", 0.0)
	_set_stage2_camera_limit_area(NORMAL_CAMERA_LIMIT_AREA)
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
	var wall_offsets := {
		"Bounds/Ceiling": Vector2(0.0, -wall_open_distance * 3.0),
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
		tween.parallel().tween_property(wall, "position", wall.position + wall_offsets[path], wall_open_seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		# 视觉淡一点，让玩家知道这里已经开了。
		var visual := wall.get_node_or_null("Visual") as CanvasItem
		if visual != null:
			tween.parallel().tween_property(visual, "modulate:a", 0.25, wall_open_seconds)


func _open_arena_walls_immediate() -> void:
	var wall_offsets := {
		"Bounds/Ceiling": Vector2(0.0, -wall_open_distance * 3.0),
		"Bounds/LeftWall": Vector2(-wall_open_distance, 0.0),
		"Bounds/RightWall": Vector2(wall_open_distance, 0.0),
	}
	for path in wall_offsets.keys():
		var wall := get_node_or_null(path) as Node2D
		if wall == null:
			continue
		if disable_wall_collision_when_open:
			_set_collision_enabled_recursive(wall, false)
		wall.position += wall_offsets[path]
		var visual := wall.get_node_or_null("Visual") as CanvasItem
		if visual != null:
			visual.modulate.a = 0.25


func _set_collision_enabled_recursive(root: Node, enabled: bool) -> void:
	for child in root.get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", not enabled)
		_set_collision_enabled_recursive(child, enabled)
#endregion


# =============================================================================
#region 相机暂停封印 / 三阶段输出窗口提示
# =============================================================================
func _on_camera_pause_seal_requested(duration: float) -> void:
	# Boss 冲击波后，会临时封印玩家“暂停相机”的能力。
	# 如果此时相机已经被暂停，这里也会把相机处理恢复，避免 Boss 永久卡住。
	if _player != null and _player.has_method("seal_camera_pause"):
		_player.call("seal_camera_pause", duration)

	# 如果 Game 节点也实现了 seal_camera_pause，就顺便通知它恢复 UI 暗角等。
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("seal_camera_pause"):
		game.call("seal_camera_pause", duration)
	elif _camera != null:
		_camera.process_mode = Node.PROCESS_MODE_INHERIT

	camera_pause_sealed.emit(duration)


func _on_boss_stuck_at_camera_border(_position: Vector2) -> void:
	# 这里是玩家输出窗口开始。你可以在这里加音效、慢动作、震屏、UI 提示。
	pass


func _on_boss_shockwave_fired(_position: Vector2, _radius: float) -> void:
	# 这里可以接震屏或全屏闪光。
	pass


#endregion


# =============================================================================
#region Phase3 chase / defeat portal
# =============================================================================
func _begin_phase3_chase() -> void:
	if _phase3_active:
		return
	_phase3_active = true
	_set_stage2_camera_limit_area(PHASE3_CAMERA_LIMIT_AREA)
	if phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("begin_chase"):
		phase3_chase_coordinator.call("begin_chase", _player, boss, _camera)
	elif phase3_chase_platform_spawner != null and phase3_chase_platform_spawner.has_method("activate"):
		phase3_chase_platform_spawner.call("activate")
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("set_camera_pause_cooldown_seconds"):
		game.call("set_camera_pause_cooldown_seconds", 3.0)


func get_phase3_respawn_position(player_node: Node = null) -> Vector2:
	if not _phase3_active or phase3_chase_platform_spawner == null:
		return Vector2.ZERO
	if phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("get_phase3_respawn_position"):
		var player_2d := player_node as Node2D
		if player_2d != null:
			return phase3_chase_coordinator.call("get_phase3_respawn_position", player_2d)
	var target_position := Vector2.ZERO
	if boss != null and is_instance_valid(boss):
		target_position = boss.global_position
	elif player_node is Node2D:
		target_position = (player_node as Node2D).global_position
	else:
		target_position = global_position + Vector2(640.0, 240.0)

	var nearest: Node2D = null
	if phase3_chase_platform_spawner.has_method("get_nearest_platform_to"):
		nearest = phase3_chase_platform_spawner.call("get_nearest_platform_to", target_position) as Node2D
	if nearest != null:
		return nearest.global_position + Vector2(0.0, -58.0)
	return target_position + Vector2(0.0, 138.0)


func _play_boss_defeat_sequence() -> void:
	_phase3_active = false
	var game := get_tree().get_first_node_in_group("game")
	if game != null and game.has_method("force_camera_pause"):
		game.call("force_camera_pause", false)
	elif _camera != null:
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
	if boss != null and is_instance_valid(boss) and boss.has_method("clear_phase3_camera_pause_lock_state"):
		boss.call("clear_phase3_camera_pause_lock_state")

	if phase3_chase_platform_spawner != null and phase3_chase_platform_spawner.has_method("deactivate"):
		phase3_chase_platform_spawner.call("deactivate")
	_clear_phase3_chase_minions()
	if phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("finish_chase_without_return_portal"):
		phase3_chase_coordinator.call("finish_chase_without_return_portal", _player, _camera)
	elif phase3_chase_coordinator != null and phase3_chase_coordinator.has_method("finish_chase"):
		phase3_chase_coordinator.call("finish_chase", _player, _camera)
		_set_portal_enabled(false)

	var defeat_position := global_position + Vector2(640.0, 180.0)
	if boss != null and is_instance_valid(boss):
		defeat_position = boss.global_position
	var defeat_portal_position := _resolve_boss_death_portal_position(defeat_position)

	if boss != null and is_instance_valid(boss):
		_set_camera_follow_target(boss)
		if boss.has_method("set_activated"):
			boss.call("set_activated", false)
		await _play_boss_collapse_twitch(defeat_portal_position)

	_play_boss_explosion(defeat_portal_position)
	await get_tree().create_timer(1.25).timeout
	if boss != null and is_instance_valid(boss):
		boss.visible = false
		boss.process_mode = PROCESS_MODE_DISABLED
		_set_collision_enabled_recursive(boss, false)
	_set_boss_bg_visible(false)

	if game != null and game.has_method("set_camera_pause_cooldown_seconds"):
		game.call("set_camera_pause_cooldown_seconds", 0.0)

	_place_return_portal(defeat_portal_position)
	_set_portal_enabled(true)
	await get_tree().create_timer(maxf(0.1, defeat_sequence_seconds - 4.95)).timeout
	if _player != null:
		_set_camera_follow_target(_player)
	boss_defeated.emit()


func _clear_phase3_chase_minions() -> void:
	if boss != null and is_instance_valid(boss) and boss.has_method("clear_phase3_chase_minions"):
		boss.call("clear_phase3_chase_minions")


func _place_return_portal(origin: Vector2) -> void:
	if phase3_return_portal == null:
		return
	phase3_return_portal.global_position = origin


func _on_phase3_return_portal_activated(_target_stage_id: int, _target_door_id: StringName) -> void:
	_set_portal_enabled(false)
	if _player != null:
		var return_position := _get_phase3_return_point_position()
		_teleport_player_to_return_point(return_position)
		_set_stage2_camera_limit_area(NORMAL_CAMERA_LIMIT_AREA)
		_set_camera_follow_target(_player)
		_play_arrival_portal_collapse(return_position)


func _play_arrival_portal_collapse(return_position: Vector2) -> void:
	var arrival_portal := phase3_external_arrival_portal
	if arrival_portal == null or not is_instance_valid(arrival_portal):
		arrival_portal = boss_room_arrival_portal
	if arrival_portal == null:
		return
	arrival_portal.global_position = return_position
	if arrival_portal.has_method("set_enabled"):
		arrival_portal.call("set_enabled", true)
	arrival_portal.set_deferred("monitoring", false)
	arrival_portal.set_deferred("monitorable", false)
	var shape := arrival_portal.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)
	await get_tree().create_timer(0.28).timeout
	if arrival_portal.has_method("play_collapse_feedback"):
		arrival_portal.call("play_collapse_feedback")
	else:
		arrival_portal.visible = false


func _play_boss_explosion(origin: Vector2) -> void:
	var root := Node2D.new()
	root.name = "BossPhase3Explosion"
	root.global_position = origin
	add_child(root)

	for i in range(3):
		var ring := Line2D.new()
		ring.closed = true
		ring.width = 10.0 - float(i) * 2.0
		ring.default_color = Color(1.0, 0.18 + float(i) * 0.22, 0.9, 0.82)
		var points := PackedVector2Array()
		var sides := 7 + i * 2
		for side in range(sides):
			var angle := TAU * float(side) / float(sides)
			var radius := 34.0 + float(i) * 18.0 + sin(float(side) * 1.71) * 8.0
			points.append(Vector2.RIGHT.rotated(angle) * radius)
		ring.points = points
		root.add_child(ring)

	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(root, "scale", Vector2(3.2, 3.2), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(root, "modulate:a", 0.0, 0.32)
	tween.chain().tween_callback(root.queue_free)


func _set_portal_enabled(enabled: bool) -> void:
	if phase3_return_portal == null:
		return
	phase3_return_portal.visible = enabled
	phase3_return_portal.process_mode = PROCESS_MODE_INHERIT if enabled else PROCESS_MODE_DISABLED
	if phase3_return_portal.has_method("set_enabled"):
		phase3_return_portal.call("set_enabled", enabled)
		return
	phase3_return_portal.set_deferred("monitoring", enabled)
	phase3_return_portal.set_deferred("monitorable", enabled)
	var shape := phase3_return_portal.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not enabled)


func _play_boss_collapse_twitch(defeat_portal_position: Vector2) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var fall_start := boss.global_position
	var minimum_fall_height := 220.0
	if fall_start.y > defeat_portal_position.y - minimum_fall_height:
		fall_start = Vector2(defeat_portal_position.x, defeat_portal_position.y - minimum_fall_height)
	boss.global_position = fall_start
	var fall_tween := create_tween()
	fall_tween.set_parallel()
	fall_tween.tween_property(boss, "global_position", defeat_portal_position, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fall_tween.tween_property(boss, "rotation", 0.10, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await fall_tween.finished
	if boss == null or not is_instance_valid(boss):
		return
	boss.global_position = defeat_portal_position
	var base_scale := boss.scale
	if boss.has_method("play_authored_collapse_twitch"):
		boss.call("play_authored_collapse_twitch", 1.85)
	var twitch := create_tween()
	twitch.tween_property(boss, "scale", base_scale * Vector2(1.08, 0.90), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	twitch.tween_property(boss, "scale", base_scale * Vector2(0.92, 1.07), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	twitch.tween_property(boss, "scale", base_scale * Vector2(1.04, 0.96), 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	twitch.tween_interval(0.70)
	twitch.tween_property(boss, "scale", base_scale * Vector2(0.24, 0.08), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await twitch.finished


func _resolve_boss_death_portal_position(defeat_position: Vector2) -> Vector2:
	if _player != null and is_instance_valid(_player):
		return Vector2(defeat_position.x, _player.global_position.y)
	if boss_defeat_landing_marker != null:
		return Vector2(defeat_position.x, boss_defeat_landing_marker.global_position.y)
	return defeat_position


func _get_phase3_return_point_position() -> Vector2:
	if phase3_external_return_point != null and is_instance_valid(phase3_external_return_point):
		return phase3_external_return_point.global_position
	if boss_room_return_point != null:
		return boss_room_return_point.global_position
	return global_position + Vector2(640.0, 500.0)


func _teleport_player_to_return_point(return_position: Vector2) -> void:
	if _player == null:
		return
	_player.global_position = return_position
	_player.reset_physics_interpolation()
	_reset_body_velocity(_player)


func _reset_body_velocity(node: Node2D) -> void:
	if node is CharacterBody2D:
		(node as CharacterBody2D).velocity = Vector2.ZERO
	elif _object_has_property(node, "velocity"):
		node.set("velocity", Vector2.ZERO)


func _set_camera_follow_target(target: Node) -> void:
	if _camera == null or target == null:
		return
	if _camera.has_method("set_follow_target"):
		_camera.call("set_follow_target", target)
		return
	if _object_has_property(_camera, "follow_target"):
		_camera.set("follow_target", target)


func _set_stage2_camera_limit_area(limit_path: NodePath) -> void:
	if _camera == null:
		return
	if _object_has_property(_camera, "limit_target"):
		_camera.set("limit_target", limit_path)


func _object_has_property(object: Object, property_name: String) -> bool:
	if object == null:
		return false
	for info in object.get_property_list():
		if String(info.get("name", "")) == property_name:
			return true
	return false
#endregion
