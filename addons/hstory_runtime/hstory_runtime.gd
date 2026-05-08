extends Node

const OVERLAY_SCENE := preload("res://addons/hstory_runtime/hstory_overlay.tscn")

var _active_window: Window
var _overlays_by_window: Dictionary = {}


func _ready() -> void:
	_active_window = get_tree().root


func _exit_tree() -> void:
	for overlay in _overlays_by_window.values():
		if is_instance_valid(overlay):
			overlay.queue_free()
	_overlays_by_window.clear()


func set_dialogue_host(host: Node) -> void:
	var window := _resolve_window(host)
	if window == null:
		return
	_active_window = window
	_ensure_overlay(window)


func toast(seconds: float, title: String, text: String, layout_spec: String = "top_right") -> void:
	_ensure_overlay().call("show_toast", seconds, _localize(title), _localize(text), layout_spec)


func hint(channel: String, text: String, mode: String = "show", layout_spec: String = "right") -> void:
	_ensure_overlay().call("show_hint", channel, _localize(text), mode, layout_spec)


func hide_hint(channel: String) -> void:
	_ensure_overlay().call("hide_hint", channel)


func clear_hints() -> void:
	var target_window := _active_window
	if target_window == null:
		target_window = get_tree().root
	var overlay: HStoryOverlay = _overlays_by_window.get(target_window) as HStoryOverlay
	if is_instance_valid(overlay):
		overlay.clear_hints()


func popup_confirm(layout_spec: String, title: String, text: String) -> void:
	await _ensure_overlay().call("show_popup_confirm", layout_spec, _localize(title), _localize(text))


func popup_timed(layout_spec: String, seconds: float, title: String, text: String) -> void:
	await _ensure_overlay().call("show_popup_timed", layout_spec, seconds, _localize(title), _localize(text))


func popup_confirm_or_timed(layout_spec: String, seconds: float, title: String, text: String) -> void:
	await _ensure_overlay().call("show_popup_confirm_or_timed", layout_spec, seconds, _localize(title), _localize(text))


func _ensure_overlay(window: Window = null) -> HStoryOverlay:
	var target_window := window if window != null else _active_window
	if target_window == null:
		target_window = get_tree().root

	var overlay: HStoryOverlay = _overlays_by_window.get(target_window) as HStoryOverlay
	if is_instance_valid(overlay):
		return overlay

	overlay = OVERLAY_SCENE.instantiate() as HStoryOverlay
	overlay.name = "HStoryOverlay"
	target_window.add_child(overlay)
	_overlays_by_window[target_window] = overlay
	return overlay


func _resolve_window(host: Node) -> Window:
	if host == null:
		return get_tree().root
	var viewport := host.get_viewport()
	if viewport is Window:
		return viewport as Window
	return get_tree().root


func _localize(value: String) -> String:
	var translated := tr(value)
	if translated == value:
		translated = tr(value, &"dialogue")
	return translated
