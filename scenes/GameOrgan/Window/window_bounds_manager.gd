extends Node
class_name WindowBoundsManager

signal target_rect_changed(target_rect: Rect2i)

const GROUP_NAME := &"window_bounds_manager"
const EDGE_KEYS := ["left", "top", "right", "bottom"]

## 窗口变化动画时长。设为 0 时才会瞬间应用，默认保持有缓动。
@export_range(0.0, 2.0, 0.01, "suffix:s") var animation_duration: float = 0.22
## Tween 的过渡曲线类型，用来控制窗口变形的手感。
@export var tween_trans: Tween.TransitionType = Tween.TRANS_CUBIC
## Tween 的缓入缓出方式，默认 OUT 会显得反应快但收尾柔和。
@export var tween_ease: Tween.EaseType = Tween.EASE_OUT
## 防止机关把系统窗口缩到不可操作。
@export var min_window_size: Vector2i = Vector2i(320, 180)
## 0 表示读取 LevelModule.current_level_id。
@export var level_id: int = 0

var _window: Window
var _base_position: Vector2i = Vector2i.ZERO
var _base_size: Vector2i = Vector2i(1280, 720)
var _target_rect: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(1280, 720))
var _base_window_captured: bool = false
var _permanent_edges: Dictionary = {}
var _temporary_edges: Dictionary = {}
var _timed_edges: Dictionary = {}
var _next_effect_id: int = 1
var _active_tween: Tween
var _animation_active: bool = false


func _ready() -> void:
	set_process(not _timed_edges.is_empty())
	add_to_group(GROUP_NAME)
	call_deferred("_capture_base_if_needed")


func _process(_delta: float) -> void:
	_prune_expired_timed_edges()


func capture_base_window(position_override: Variant = null, size_override: Variant = null) -> void:
	_window = get_window()
	if _window == null and is_inside_tree():
		_window = get_tree().root
	_base_position = position_override if position_override is Vector2i else (_window.position if _window != null else Vector2i.ZERO)
	_base_size = size_override if size_override is Vector2i else (_window.size if _window != null else Vector2i(1280, 720))
	_target_rect = Rect2i(_base_position, _base_size)
	_base_window_captured = true
	_load_saved_permanent_edges()
	_recompute_target_rect()


func set_level_id(next_level_id: int) -> void:
	level_id = next_level_id
	_load_saved_permanent_edges()
	_recompute_target_rect()


func get_target_rect() -> Rect2i:
	return _target_rect


func is_animating() -> bool:
	return _animation_active


func apply_permanent_edges(edges: Dictionary, effect_id: StringName = &"") -> int:
	if not effect_id.is_empty() and _is_permanent_effect_recorded(effect_id):
		return -1
	_permanent_edges = _add_edges(_permanent_edges, _normalize_edges(edges))
	_save_permanent_edges(effect_id, edges)
	_recompute_target_rect()
	return 0


func begin_temporary_edges(edges: Dictionary, token: int = 0) -> int:
	var effect_id := token if token != 0 else _next_effect_id
	if token == 0:
		_next_effect_id += 1
	_temporary_edges[effect_id] = _normalize_edges(edges)
	_recompute_target_rect()
	return effect_id


func end_temporary_edges(token: int) -> void:
	if _temporary_edges.erase(token):
		_recompute_target_rect()


func apply_timed_edges(edges: Dictionary, seconds: float) -> int:
	var effect_id := _next_effect_id
	_next_effect_id += 1
	_timed_edges[effect_id] = {
		"edges": _normalize_edges(edges),
		"expires_at_msec": Time.get_ticks_msec() + int(maxf(seconds, 0.0) * 1000.0),
	}
	_recompute_target_rect()
	if seconds <= 0.0:
		_on_timed_effect_timeout(effect_id)
	else:
		set_process(true)
	return effect_id


func _capture_base_if_needed() -> void:
	if not _base_window_captured:
		capture_base_window()


func _on_timed_effect_timeout(effect_id: int) -> void:
	if _timed_edges.erase(effect_id):
		_recompute_target_rect()
	if _timed_edges.is_empty():
		set_process(false)


func _prune_expired_timed_edges() -> void:
	if _timed_edges.is_empty():
		set_process(false)
		return
	var now_msec := Time.get_ticks_msec()
	var expired_ids: Array[int] = []
	for effect_id in _timed_edges.keys():
		var record := _timed_edges[effect_id] as Dictionary
		if int(record.get("expires_at_msec", 0)) <= now_msec:
			expired_ids.append(int(effect_id))
	if expired_ids.is_empty():
		return
	for effect_id in expired_ids:
		_timed_edges.erase(effect_id)
	_recompute_target_rect()
	if _timed_edges.is_empty():
		set_process(false)


func _load_saved_permanent_edges() -> void:
	if LevelModule.instance == null:
		return
	_permanent_edges = _normalize_edges(LevelModule.instance.get_stage_window_edges(_resolve_level_id()))


func _save_permanent_edges(effect_id: StringName, raw_edges: Dictionary) -> void:
	if LevelModule.instance == null:
		return
	var resolved_level_id := _resolve_level_id()
	if not effect_id.is_empty():
		if LevelModule.instance.record_stage_window_edge_effect(resolved_level_id, effect_id, _normalize_edges(raw_edges)):
			LevelModule.instance.set_stage_window_edges(resolved_level_id, _permanent_edges)
	else:
		LevelModule.instance.set_stage_window_edges(resolved_level_id, _permanent_edges)


func _is_permanent_effect_recorded(effect_id: StringName) -> bool:
	if effect_id.is_empty() or LevelModule.instance == null:
		return false
	return LevelModule.instance.has_stage_window_edge_effect(_resolve_level_id(), effect_id)


func _resolve_level_id() -> int:
	if level_id != 0:
		return level_id
	if LevelModule.instance != null:
		return LevelModule.instance.current_level_id
	return 0


func _recompute_target_rect() -> void:
	if not _base_window_captured:
		return
	var combined := _normalize_edges(_permanent_edges)
	for edges in _temporary_edges.values():
		combined = _add_edges(combined, edges)
	for record in _timed_edges.values():
		if record is Dictionary:
			combined = _add_edges(combined, (record as Dictionary).get("edges", {}) as Dictionary)
	_target_rect = _rect_from_edges(combined)
	target_rect_changed.emit(_target_rect)
	_apply_target_rect()


func _apply_target_rect() -> void:
	if _window == null:
		return
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()
	_animation_active = false
	if animation_duration <= 0.0:
		_window.position = _target_rect.position
		_window.size = _target_rect.size
		return
	_animation_active = true
	_active_tween = create_tween().set_parallel(true).set_trans(tween_trans).set_ease(tween_ease)
	_active_tween.tween_property(_window, "position", _target_rect.position, animation_duration)
	_active_tween.tween_property(_window, "size", _target_rect.size, animation_duration)
	_active_tween.finished.connect(_on_window_tween_finished, Object.CONNECT_ONE_SHOT)


func _on_window_tween_finished() -> void:
	_animation_active = false


func _rect_from_edges(edges: Dictionary) -> Rect2i:
	var left := int(edges["left"])
	var top := int(edges["top"])
	var right := int(edges["right"])
	var bottom := int(edges["bottom"])
	var next_position := _base_position - Vector2i(left, top)
	var next_size := Vector2i(
		maxi(min_window_size.x, _base_size.x + left + right),
		maxi(min_window_size.y, _base_size.y + top + bottom)
	)
	return Rect2i(next_position, next_size)


func _add_edges(left_edges: Dictionary, right_edges: Dictionary) -> Dictionary:
	var result := _normalize_edges(left_edges)
	var normalized_right := _normalize_edges(right_edges)
	for key in EDGE_KEYS:
		result[key] = int(result[key]) + int(normalized_right[key])
	return result


func _normalize_edges(edges: Dictionary) -> Dictionary:
	var normalized := {"left": 0, "top": 0, "right": 0, "bottom": 0}
	for key in EDGE_KEYS:
		normalized[key] = int(edges.get(key, 0))
	return normalized
