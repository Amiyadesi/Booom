@tool
extends MainViewportVisibilityBase2D
class_name MainViewportEnabler2D

## 视口启用器
## 
## 职责：
## - 根据可见性状态启用或禁用目标节点。
## - 类似于内置的 VisibleOnScreenEnabler2D，但针对主视口。

## 要检测的本地范围。
@export var rect: Rect2 = Rect2(-16.0, -16.0, 32.0, 32.0):
	set(value):
		rect = value
		queue_redraw()
## 要控制的目标节点。默认是父节点。
@export var target_path: NodePath = ^".."
## 是否在不可见时禁用 _process
@export var enable_process: bool = true
## 是否在不可见时禁用 _physics_process
@export var enable_physics_process: bool = true

var _target_node: Node


func _ready() -> void:
	_target_node = get_node_or_null(target_path)
	visibility_state_changed.connect(_on_visibility_state_changed)
	super._ready()


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	draw_rect(rect, Color(0.0, 1.0, 0.0, 0.5), false, 1.0)


func _on_visibility_state_changed(state: VisibilityState, _previous_state: VisibilityState) -> void:
	_update_target_state(state)


func _update_target_state(state: VisibilityState) -> void:
	if _target_node == null:
		return
	
	var active := state != VisibilityState.NONE
	
	if enable_process:
		_target_node.set_process(active)
	if enable_physics_process:
		_target_node.set_physics_process(active)


func _get_viewport_aabb() -> Rect2:
	var points := [
		rect.position,
		rect.position + Vector2(rect.size.x, 0.0),
		rect.position + rect.size,
		rect.position + Vector2(0.0, rect.size.y),
	]
	return _get_viewport_aabb_from_local_points(points)
