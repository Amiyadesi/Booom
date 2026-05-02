@tool
extends MainViewportVisibilityBase2D
class_name MainViewportPolygonVisibility2D

const DEBUG_POLYGON_COLOR := Color(1.0, 0.0, 0.0, 0.9)

## 要检测的本地多边形点。适合 Boss 身体、蠕动外壳等不规则形状。
@export var polygon: PackedVector2Array = PackedVector2Array([
	Vector2(-32.0, -20.0),
	Vector2(28.0, -28.0),
	Vector2(36.0, 18.0),
	Vector2(-24.0, 30.0),
])


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	if polygon.size() < 2:
		return
	var points := Array(polygon)
	points.append(polygon[0])
	draw_polyline(PackedVector2Array(points), DEBUG_POLYGON_COLOR, 2.0)


func _get_viewport_aabb() -> Rect2:
	return _get_viewport_aabb_from_local_points(Array(polygon))


func _calculate_visibility_state() -> VisibilityState:
	if polygon.size() < 3:
		return VisibilityState.NONE
	return super._calculate_visibility_state()
