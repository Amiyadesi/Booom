extends Node2D
class_name MainViewportVisibility2D

signal visibility_state_changed(state: VisibilityState, previous_state: VisibilityState)
signal visibility_state_updated(state: VisibilityState)

enum VisibilityState {
	NONE,
	PARTIAL,
	FULL,
}

@export var rect: Rect2 = Rect2(-16.0, -16.0, 32.0, 32.0)
@export var screen_margin: float = 0.0
@export var update_interval: float = 0.0
@export var emit_continuous_updates: bool = false

var _visibility_state: VisibilityState = VisibilityState.NONE
var _elapsed: float = 0.0


func _ready() -> void:
	force_refresh()


func _process(delta: float) -> void:
	if update_interval > 0.0:
		_elapsed += delta
		if _elapsed < update_interval:
			return
		_elapsed = 0.0
	_update_visibility_state()


func force_refresh() -> void:
	_update_visibility_state(true)


func get_visibility_state() -> VisibilityState:
	return _visibility_state


func is_intersecting_main_viewport() -> bool:
	return _visibility_state != VisibilityState.NONE


func _update_visibility_state(force: bool = false) -> void:
	var next_state := _calculate_visibility_state()
	if force or next_state != _visibility_state:
		var previous_state := _visibility_state
		_visibility_state = next_state
		visibility_state_changed.emit(_visibility_state, previous_state)
	if emit_continuous_updates:
		visibility_state_updated.emit(_visibility_state)


func _calculate_visibility_state() -> VisibilityState:
	var viewport := get_viewport()
	if viewport == null:
		return VisibilityState.FULL
	var viewport_rect := viewport.get_visible_rect().grow(screen_margin)
	var viewport_aabb := _transform_rect_aabb(get_global_transform_with_canvas(), rect)
	if not viewport_aabb.intersects(viewport_rect):
		return VisibilityState.NONE
	if viewport_rect.encloses(viewport_aabb):
		return VisibilityState.FULL
	return VisibilityState.PARTIAL


func _transform_rect_aabb(transform: Transform2D, source_rect: Rect2) -> Rect2:
	var local_points := _get_rect_points(source_rect)
	var first_viewport_point: Vector2 = transform * local_points[0]
	var viewport_aabb := Rect2(first_viewport_point, Vector2.ZERO)
	for index in range(1, local_points.size()):
		var viewport_point: Vector2 = transform * local_points[index]
		viewport_aabb = viewport_aabb.expand(viewport_point)
	return viewport_aabb


func _get_rect_points(source_rect: Rect2) -> Array[Vector2]:
	return [
		source_rect.position,
		source_rect.position + Vector2(source_rect.size.x, 0.0),
		source_rect.position + source_rect.size,
		source_rect.position + Vector2(0.0, source_rect.size.y),
	]
