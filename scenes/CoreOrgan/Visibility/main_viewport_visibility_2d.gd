@tool
extends MainViewportVisibilityBase2D
class_name MainViewportVisibility2D

enum ShapeMode {
	RECTANGLE,
	CIRCLE,
	ELLIPSE,
}

const DEBUG_RECT_COLOR := Color(1.0, 0.0, 0.0, 0.9)

## 要检测的本地范围。矩形直接使用它；圆形和椭圆会把它当作外接框。
@export var rect: Rect2 = Rect2(-16.0, -16.0, 32.0, 32.0)
## 检测形状。普通平台/尖刺通常用矩形；球形或椭圆敌人可改为圆形/椭圆。
@export var shape_mode: ShapeMode = ShapeMode.RECTANGLE:
	set(value):
		shape_mode = value
		queue_redraw()
## 圆形/椭圆调试线和检测 AABB 的采样段数；数值越大越贴近曲线。
@export_range(8, 64, 1) var curve_segments: int = 24


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	match shape_mode:
		ShapeMode.CIRCLE:
			var radius := minf(absf(rect.size.x), absf(rect.size.y)) * 0.5
			draw_circle(rect.get_center(), radius, DEBUG_RECT_COLOR, false, 2.0)
		ShapeMode.ELLIPSE:
			_draw_ellipse()
		_:
			draw_rect(rect, DEBUG_RECT_COLOR, false, 2.0)


func _get_viewport_aabb() -> Rect2:
	return _get_viewport_aabb_from_local_points(_get_shape_points())


func _get_shape_points() -> Array[Vector2]:
	match shape_mode:
		ShapeMode.CIRCLE:
			var radius := minf(absf(rect.size.x), absf(rect.size.y)) * 0.5
			return _get_ellipse_points(rect.get_center(), Vector2(radius, radius))
		ShapeMode.ELLIPSE:
			return _get_ellipse_points(rect.get_center(), rect.size.abs() * 0.5)
		_:
			return _get_rect_points(rect)


func _get_rect_points(source_rect: Rect2) -> Array[Vector2]:
	return [
		source_rect.position,
		source_rect.position + Vector2(source_rect.size.x, 0.0),
		source_rect.position + source_rect.size,
		source_rect.position + Vector2(0.0, source_rect.size.y),
	]


func _get_ellipse_points(center: Vector2, radii: Vector2) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var segments := maxi(curve_segments, 8)
	var safe_radii := Vector2(maxf(radii.x, 0.001), maxf(radii.y, 0.001))
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * safe_radii.x, sin(angle) * safe_radii.y))
	return points


func _draw_ellipse() -> void:
	var points := _get_ellipse_points(rect.get_center(), rect.size.abs() * 0.5)
	points.append(points[0])
	draw_polyline(PackedVector2Array(points), DEBUG_RECT_COLOR, 2.0)
