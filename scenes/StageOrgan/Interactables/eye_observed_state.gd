extends Node2D
class_name EyeObservedState

signal observed_state_changed(is_observed: bool)
signal teleported(target_point: EyeTeleportPoint)
signal teleport_pending_started
signal stasis_state_changed(is_in_stasis: bool)
## 发送视觉更新信号：true 表示张开眼睛（非观测或被钉住），false 表示闭上眼睛（已观测且固定）。
signal visual_update_requested(eye_open: bool)

## 被移动的砖块节点。默认是父节点，适合把本组件直接挂在砖块下面。
@export var target_path: NodePath = ^".."
## 可见性检测组件路径。默认使用本组件场景自带的 MainViewportVisibility2D.
@export var visibility_path: NodePath = ^"MainViewportVisibility2D"
## 传送点搜索根节点。留空时从当前场景根节点搜索。
@export var teleport_points_root_path: NodePath
## 目标传送点 ID。多个 EyeTeleportPoint 可以共用同一个 ID，组件会在候选点里随机挑选。
@export var teleport_point_id: StringName = &""
## true 时，砖块离开主 viewport 后会传送到预设点。
@export var teleport_when_unobserved: bool = true
## true 时，同一次离开观测范围只传送一次；重新被观测后会重置。
@export var teleport_once_per_unobserved: bool = true
## true 时，必须先被主 viewport 看见过，离开后才允许传送；这是眼睛平台的“预传送武装”状态。
@export var require_observed_before_teleport: bool = true
## 预设点可见性检测范围。为零时复用 MainViewportVisibility2D.rect，判断“平台放到这个点后是否仍在视野内”。
@export var teleport_footprint_rect: Rect2 = Rect2()
## 随机种子。0 表示使用随机化种子；非 0 方便测试或固定关卡手感。
@export var random_seed: int = 0

@export_group("Carried Nodes")
## 随平台一起传送的节点列表（如：小刀道具）。
@export var carried_node_paths: Array[NodePath] = []

@export_group("Laser Interaction")
## 激光照射后进入“定格”状态的时长。若为负数或 0 则进入持续定格，直到退出视野。
@export var laser_stasis_duration: float = 0.0
## 激光照射时强制眼睛张开的视觉反馈。
@export var laser_force_eye_open: bool = true

var _target: Node2D
var _visibility: MainViewportVisibility2D
var _is_observed: bool = true
var _is_armed: bool = false
var _pending_teleport: bool = false
var _teleported_this_unobserved: bool = false
var _rng := RandomNumberGenerator.new()
var _point_pool: Array[EyeTeleportPoint] = []
var _last_point: EyeTeleportPoint

var _stasis_timer: float = 0.0
var _is_hit_by_laser_persistently: bool = false
var _is_in_stasis: bool = false:
	set(value):
		if _is_in_stasis != value:
			_is_in_stasis = value
			stasis_state_changed.emit(_is_in_stasis)
			_update_visuals()

func _ready() -> void:
	_target = get_node_or_null(target_path) as Node2D
	_visibility = get_node_or_null(visibility_path) as MainViewportVisibility2D
	if random_seed == 0:
		_rng.randomize()
	else:
		_rng.seed = random_seed
	if _visibility != null and not _visibility.visibility_state_changed.is_connected(_on_visibility_state_changed):
		_visibility.visibility_state_changed.connect(_on_visibility_state_changed)
	if _visibility != null:
		_on_visibility_state_changed(_visibility.get_visibility_state(), _visibility.get_visibility_state())
	
	_update_visuals()


func _process(delta: float) -> void:
	if _is_in_stasis:
		if _stasis_timer > 0.0:
			_stasis_timer -= delta
			if _stasis_timer <= 0.0:
				_is_in_stasis = false
		elif not _is_hit_by_laser_persistently:
			_is_in_stasis = false
	
	if _pending_teleport and not _is_observed and not _is_in_stasis:
		_try_teleport_unobserved()


## 接收激光命中（供 LaserBeam2D 调用）
func receive_hit(_laser: Area2D) -> bool:
	if laser_stasis_duration > 0.0:
		_stasis_timer = laser_stasis_duration
	else:
		_is_hit_by_laser_persistently = true
	
	_is_in_stasis = true
	return true


func is_observed() -> bool:
	return _is_observed


func is_armed() -> bool:
	return _is_armed


func is_pending_teleport() -> bool:
	return _pending_teleport


func is_in_stasis() -> bool:
	return _is_in_stasis


func _on_visibility_state_changed(state: MainViewportVisibility2D.VisibilityState, _previous_state: MainViewportVisibility2D.VisibilityState) -> void:
	var next_observed := state != MainViewportPolygonVisibility2D.VisibilityState.NONE
	if next_observed:
		_is_armed = true
	if next_observed != _is_observed:
		_is_observed = next_observed
		observed_state_changed.emit(_is_observed)
		if _is_observed:
			_pending_teleport = false
			_teleported_this_unobserved = false
		else:
			# 退出视野：清除所有激光状态
			_is_hit_by_laser_persistently = false
			_is_in_stasis = false
			_stasis_timer = 0.0
	
	_update_visuals()
	
	if not _is_observed and teleport_when_unobserved and not _is_in_stasis:
		_try_teleport_unobserved()


func _update_visuals() -> void:
	# 规则：
	# 1. 如果被激光定格 (Stasis) 或 标记了持久化定格 -> 眼睛张开 (Pinned)
	# 2. 如果不被观测 (Unobserved) -> 眼睛张开 (Active Quantum)
	# 3. 如果被观测 (Observed) 且没有被定格 -> 眼睛闭合 (Stable Fixed)
	var should_eye_open := _is_in_stasis or _is_hit_by_laser_persistently or not _is_observed
	visual_update_requested.emit(should_eye_open)


func _try_teleport_unobserved() -> void:
	if _target == null or _is_in_stasis:
		return
	if require_observed_before_teleport and not _is_armed:
		return
	if teleport_once_per_unobserved and _teleported_this_unobserved:
		return
	
	# 检查目标点（带轮询逻辑）
	var point := _find_unobserved_teleport_point_from_pool()
	if point == null:
		if not _pending_teleport:
			_pending_teleport = true
			teleport_pending_started.emit()
		return
	
	_last_point = point
	# 检查目标是否有动画接口
	if _target.has_method("play_teleport_animation"):
		await _target.call("play_teleport_animation", false) # Disappear
		_perform_teleport(_target.global_position, point.global_position)
		await _target.call("play_teleport_animation", true) # Appear
	else:
		_perform_teleport(_target.global_position, point.global_position)
	
	_teleported_this_unobserved = true
	_pending_teleport = false
	teleported.emit(point)


func _find_unobserved_teleport_point_from_pool() -> EyeTeleportPoint:
	# 只有在池子为空时重新填充（一轮结束）
	if _point_pool.is_empty():
		var all_points := _find_teleport_points()
		if all_points.is_empty():
			return null
		_point_pool = all_points
		_point_pool.shuffle()
	
	while not _point_pool.is_empty():
		var chosen = _point_pool.pop_front()
		if _is_point_fully_outside_main_viewport(chosen):
			return chosen
	return null


func _perform_teleport(old_pos: Vector2, new_pos: Vector2) -> void:
	var delta := new_pos - old_pos
	
	# 移动主目标
	_target.global_position = new_pos
	
	# 移动携带节点
	for path in carried_node_paths:
		var node = get_node_or_null(path) as Node2D
		if node:
			node.global_position += delta


func _find_teleport_point() -> EyeTeleportPoint:
	var search_root := _get_teleport_search_root()
	if search_root == null:
		return null
	return _find_teleport_point_recursive(search_root)


func _find_unobserved_teleport_point() -> EyeTeleportPoint:
	var points := _find_teleport_points()
	var candidates: Array[EyeTeleportPoint] = []
	for point in points:
		if _is_point_fully_outside_main_viewport(point):
			candidates.append(point)
	if candidates.is_empty():
		return null
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


func _find_teleport_points() -> Array[EyeTeleportPoint]:
	var search_root := _get_teleport_search_root()
	var points: Array[EyeTeleportPoint] = []
	if search_root != null:
		_collect_teleport_points(search_root, points)
	return points


func _get_teleport_search_root() -> Node:
	if not teleport_points_root_path.is_empty():
		return get_node_or_null(teleport_points_root_path)
	var tree := get_tree()
	if tree == null:
		return null
	return tree.current_scene if tree.current_scene != null else tree.root


func _find_teleport_point_recursive(node: Node) -> EyeTeleportPoint:
	if node is EyeTeleportPoint:
		var point := node as EyeTeleportPoint
		if teleport_point_id.is_empty() or point.point_id == teleport_point_id:
			return point
	for child in node.get_children():
		var found := _find_teleport_point_recursive(child)
		if found != null:
			return found
	return null


func _collect_teleport_points(node: Node, points: Array[EyeTeleportPoint]) -> void:
	if node is EyeTeleportPoint:
		var point := node as EyeTeleportPoint
		if teleport_point_id.is_empty() or point.point_id == teleport_point_id:
			points.append(point)
	for child in node.get_children():
		_collect_teleport_points(child, points)


func _is_point_fully_outside_main_viewport(point: EyeTeleportPoint) -> bool:
	if point == null:
		return false
	var viewport := get_viewport()
	if viewport == null:
		return false
	var viewport_rect := viewport.get_visible_rect()
	if (viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0) and viewport is Window and viewport.size.x > 0 and viewport.size.y > 0:
		viewport_rect = Rect2(Vector2.ZERO, Vector2(viewport.size))
	if (viewport_rect.size.x <= 0.0 or viewport_rect.size.y <= 0.0) and get_tree() != null and get_tree().root != null:
		viewport_rect = get_tree().root.get_visible_rect()
	if DisplayServer.get_name() == "headless" and get_tree() != null and get_tree().root != null:
		var project_size := Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 720))
		)
		if viewport_rect.size.x <= 64.0 and viewport_rect.size.y <= 64.0:
			viewport_rect = Rect2(Vector2.ZERO, project_size)
	if _visibility != null:
		viewport_rect = viewport_rect.grow(_visibility.viewport_margin)
	var footprint := _get_teleport_footprint_rect()
	var point_aabb := _get_simulated_viewport_aabb(point.global_position, footprint)
	return not point_aabb.intersects(viewport_rect)


func _get_teleport_footprint_rect() -> Rect2:
	if teleport_footprint_rect.size != Vector2.ZERO:
		return teleport_footprint_rect
	if _visibility != null:
		return _visibility.rect
	return Rect2(-16.0, -16.0, 32.0, 32.0)


func _get_simulated_viewport_aabb(target_global_position: Vector2, footprint: Rect2) -> Rect2:
	var target_transform := Transform2D.IDENTITY
	var visibility_local_transform := Transform2D.IDENTITY
	if _target != null:
		target_transform = _target.global_transform
		target_transform.origin = target_global_position
	if _visibility != null and _target != null:
		visibility_local_transform = _target.global_transform.affine_inverse() * _visibility.global_transform
	var viewport_transform := get_viewport().canvas_transform * target_transform * visibility_local_transform
	var points := [
		footprint.position,
		footprint.position + Vector2(footprint.size.x, 0.0),
		footprint.position + footprint.size,
		footprint.position + Vector2(0.0, footprint.size.y),
	]
	var first: Vector2 = viewport_transform * points[0]
	var aabb := Rect2(first, Vector2.ZERO)
	for index in range(1, points.size()):
		aabb = aabb.expand(viewport_transform * points[index])
	return aabb
