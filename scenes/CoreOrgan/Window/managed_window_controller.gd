extends Node
class_name ManagedWindowController

signal rect_changed(rect: Rect2i)

var window_id: StringName = &""
var managed_window: Window
var _base_rect: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(1280, 720))
var _active_tween: Tween
var _shake_tween: Tween


func configure(next_window_id: StringName, next_window: Window) -> void:
	window_id = next_window_id
	managed_window = next_window
	capture_base_rect()


func capture_base_rect(position_override: Variant = null, size_override: Variant = null) -> void:
	if managed_window == null:
		return
	var next_position: Vector2i = position_override if position_override is Vector2i else managed_window.position
	var next_size: Vector2i = size_override if size_override is Vector2i else managed_window.size
	_base_rect = Rect2i(next_position, next_size)


func get_base_rect() -> Rect2i:
	return _base_rect


func animate_rect(rect: Rect2i, duration: float = 0.22, trans: Tween.TransitionType = Tween.TRANS_CUBIC, ease: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	if managed_window == null:
		return null
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()
	if duration <= 0.0:
		managed_window.position = rect.position
		managed_window.size = rect.size
		rect_changed.emit(rect)
		return null
	_active_tween = create_tween().set_parallel(true).set_trans(trans).set_ease(ease)
	_active_tween.tween_property(managed_window, "position", rect.position, duration)
	_active_tween.tween_property(managed_window, "size", rect.size, duration)
	_active_tween.finished.connect(func() -> void:
		rect_changed.emit(Rect2i(managed_window.position, managed_window.size))
	, Object.CONNECT_ONE_SHOT)
	return _active_tween


func animate_position(position: Vector2i, duration: float = 0.22, trans: Tween.TransitionType = Tween.TRANS_CUBIC, ease: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	if managed_window == null:
		return null
	return animate_rect(Rect2i(position, managed_window.size), duration, trans, ease)


func animate_size(size: Vector2i, duration: float = 0.22, trans: Tween.TransitionType = Tween.TRANS_CUBIC, ease: Tween.EaseType = Tween.EASE_OUT) -> Tween:
	if managed_window == null:
		return null
	return animate_rect(Rect2i(managed_window.position, size), duration, trans, ease)


func shake(amplitude: Vector2i = Vector2i(18, 0), duration: float = 0.28, cycles: int = 4) -> Tween:
	if managed_window == null:
		return null
	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()
	var start_position := managed_window.position
	var steps := maxi(cycles, 1)
	var step_duration := maxf(duration / float(steps * 2 + 1), 0.01)
	_shake_tween = create_tween()
	for index in range(steps):
		var direction := 1 if index % 2 == 0 else -1
		_shake_tween.tween_property(managed_window, "position", start_position + amplitude * direction, step_duration)
		_shake_tween.tween_property(managed_window, "position", start_position - amplitude * direction, step_duration)
	_shake_tween.tween_property(managed_window, "position", start_position, step_duration)
	return _shake_tween


func restore_base_rect(duration: float = 0.22) -> Tween:
	return animate_rect(_base_rect, duration)


func request_attention() -> void:
	shake(Vector2i(8, 0), 0.18, 2)
