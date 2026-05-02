@tool
extends Node2D
class_name MainViewportVisibilityBase2D

## 视口可见性基类
## 
## 职责：
## - 提供统一的 VisibilityState 枚举和信号。
## - 处理通用的视口相交计算逻辑。
## - 支持更新频率控制。

signal visibility_state_changed(state: VisibilityState, previous_state: VisibilityState)
signal visibility_state_updated(state: VisibilityState)

enum VisibilityState {
	NONE,      # 完全在视口外
	PARTIAL,   # 部分在视口内（相交）
	FULL,      # 完全在视口内
}

## 在 viewport 坐标里扩大检测范围；正数会让“进入视野”的判定更宽松。
@export var viewport_margin: float = 0.0
## 0 表示每帧检测；大于 0 时按秒节流，适合数量很多但不需要每帧刷新的物体。
@export var update_interval: float = 0.0
## true 时每次检测都会发 visibility_state_updated；false 时只在状态变化时发 visibility_state_changed。
@export var emit_continuous_updates: bool = false

var _visibility_state: VisibilityState = VisibilityState.NONE
var _elapsed: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	force_refresh()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()
		return
	
	if update_interval > 0.0:
		_elapsed += delta
		if _elapsed < update_interval:
			return
		_elapsed = 0.0
	
	_update_visibility_state()


## 强制刷新当前可见性状态并触发信号
func force_refresh() -> void:
	_update_visibility_state(true)


## 获取当前可见性状态
func get_visibility_state() -> VisibilityState:
	return _visibility_state


## 是否与主视口相交（部分或全部可见）
func is_intersecting_main_viewport() -> bool:
	return _visibility_state != VisibilityState.NONE


## 执行状态更新逻辑
func _update_visibility_state(force: bool = false) -> void:
	var next_state := _calculate_visibility_state()
	
	if force or next_state != _visibility_state:
		var previous_state := _visibility_state
		_visibility_state = next_state
		visibility_state_changed.emit(_visibility_state, previous_state)
	
	if emit_continuous_updates:
		visibility_state_updated.emit(_visibility_state)


## 计算当前状态（由子类实现具体形状逻辑）
func _calculate_visibility_state() -> VisibilityState:
	var viewport := get_viewport()
	if viewport == null:
		return VisibilityState.FULL
	
	var viewport_rect := viewport.get_visible_rect().grow(viewport_margin)
	var viewport_aabb := _get_viewport_aabb()
	
	if not viewport_aabb.intersects(viewport_rect):
		return VisibilityState.NONE
	if viewport_rect.encloses(viewport_aabb):
		return VisibilityState.FULL
	return VisibilityState.PARTIAL


## 获取形状在视口空间下的 AABB（需由子类重写）
func _get_viewport_aabb() -> Rect2:
	return Rect2()


## 辅助函数：将本地点集转换为视口空间下的 AABB
func _get_viewport_aabb_from_local_points(local_points: Array) -> Rect2:
	if local_points.is_empty():
		return Rect2()
		
	var _transform := get_global_transform_with_canvas()
	var first_viewport_point: Vector2 = _transform * local_points[0]
	var viewport_aabb := Rect2(first_viewport_point, Vector2.ZERO)
	
	for index in range(1, local_points.size()):
		var viewport_point: Vector2 = _transform * local_points[index]
		viewport_aabb = viewport_aabb.expand(viewport_point)
		
	return viewport_aabb
