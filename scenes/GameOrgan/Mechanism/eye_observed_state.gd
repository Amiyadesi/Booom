extends Node2D
class_name EyeObservedState

signal observed_state_changed(is_observed: bool)
signal teleported(target_point: EyeTeleportPoint)

## 被移动的砖块节点。默认是父节点，适合把本组件直接挂在砖块下面。
@export var target_path: NodePath = ^".."
## 可见性检测组件路径。默认使用本组件场景自带的 MainViewportVisibility2D。
@export var visibility_path: NodePath = ^"MainViewportVisibility2D"
## 传送点搜索根节点。留空时从当前场景根节点搜索。
@export var teleport_points_root_path: NodePath
## 目标传送点 ID。留空时使用找到的第一个 EyeTeleportPoint。
@export var teleport_point_id: StringName = &""
## true 时，砖块离开主 viewport 后会传送到预设点。
@export var teleport_when_unobserved: bool = true
## true 时，同一次离开观测范围只传送一次；重新被观测后会重置。
@export var teleport_once_per_unobserved: bool = true

var _target: Node2D
var _visibility: MainViewportVisibility2D
var _is_observed: bool = true
var _teleported_this_unobserved: bool = false


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node2D
	_visibility = get_node_or_null(visibility_path) as MainViewportVisibility2D
	if _visibility != null and not _visibility.visibility_state_changed.is_connected(_on_visibility_state_changed):
		_visibility.visibility_state_changed.connect(_on_visibility_state_changed)
	if _visibility != null:
		_on_visibility_state_changed(_visibility.get_visibility_state(), _visibility.get_visibility_state())


func is_observed() -> bool:
	return _is_observed


func _on_visibility_state_changed(state: MainViewportVisibility2D.VisibilityState, _previous_state: MainViewportVisibility2D.VisibilityState) -> void:
	var next_observed := state != MainViewportVisibility2D.VisibilityState.NONE
	if next_observed != _is_observed:
		_is_observed = next_observed
		observed_state_changed.emit(_is_observed)
		if _is_observed:
			_teleported_this_unobserved = false
	if not _is_observed and teleport_when_unobserved:
		_try_teleport_unobserved()


func _try_teleport_unobserved() -> void:
	if _target == null:
		return
	if teleport_once_per_unobserved and _teleported_this_unobserved:
		return
	var point := _find_teleport_point()
	if point == null:
		return
	_target.global_position = point.global_position
	_teleported_this_unobserved = true
	teleported.emit(point)


func _find_teleport_point() -> EyeTeleportPoint:
	var search_root := _get_teleport_search_root()
	if search_root == null:
		return null
	return _find_teleport_point_recursive(search_root)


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
