class_name HStoryOverlay
extends CanvasLayer

signal popup_closed

const HINT_LABEL_SCENE := preload("res://addons/hstory_runtime/hstory_hint_label.tscn")
const POPUP_PANEL_SCENE := preload("res://addons/hstory_runtime/hstory_popup_panel.tscn")
const BREADCRUMB_ITEM_SCENE := preload("res://addons/hstory_runtime/hstory_breadcrumb_item.tscn")

@onready var _breadcrumb_feed: Control = %BreadcrumbFeed
@onready var _hint_feed: Control = %HintFeed
@onready var _popup_layer: Control = %PopupLayer

var _hints: Dictionary = {}
var _breadcrumb_items: Array[Control] = []
var _popup_open := false
var _popup_panel: Control


func show_toast(seconds: float, title: String, text: String, layout_spec: String = "top_right") -> void:
	var item := BREADCRUMB_ITEM_SCENE.instantiate() as Control
	_breadcrumb_feed.add_child(item)
	_breadcrumb_items.append(item)
	_set_label_text(item, "BreadcrumbTitle", title)
	_set_label_text(item, "BreadcrumbText", text)
	_apply_breadcrumb_layouts(layout_spec)

	var life_bar := item.get_node_or_null("%LifeBar") as ProgressBar
	if life_bar != null:
		life_bar.value = 1.0
		var tween := item.create_tween()
		tween.tween_property(life_bar, "value", 0.0, maxf(seconds, 0.05))

	await get_tree().create_timer(maxf(seconds, 0.05)).timeout
	if is_instance_valid(item):
		_breadcrumb_items.erase(item)
		item.queue_free()
		_apply_breadcrumb_layouts(layout_spec)


func show_hint(channel: String, text: String, mode: String = "show", layout_spec: String = "right") -> void:
	if mode == "hide":
		hide_hint(channel)
		return

	var item: Control = _hints.get(channel) as Control
	if item == null:
		item = HINT_LABEL_SCENE.instantiate() as Control
		_hint_feed.add_child(item)
		_hints[channel] = item

	_set_label_text(item, "HintText", text)
	apply_canvas_layout_spec(item, layout_spec)
	item.show()


func hide_hint(channel: String) -> void:
	var item: Control = _hints.get(channel) as Control
	if item == null:
		return
	item.queue_free()
	_hints.erase(channel)


func clear_hints() -> void:
	for item in _hints.values():
		if is_instance_valid(item):
			item.queue_free()
	_hints.clear()


func show_popup_confirm(layout_spec: String, title: String, text: String) -> void:
	await _show_popup(layout_spec, title, text, 0.0, true)


func show_popup_timed(layout_spec: String, seconds: float, title: String, text: String) -> void:
	await _show_popup(layout_spec, title, text, seconds, false)


func show_popup_confirm_or_timed(layout_spec: String, seconds: float, title: String, text: String) -> void:
	await _show_popup(layout_spec, title, text, seconds, true)


func apply_canvas_layout_spec(target: Control, layout_spec: String, stack_index: int = 0) -> void:
	var parsed := _parse_layout_spec(layout_spec, target.custom_minimum_size)
	var size: Vector2 = parsed["size"]
	var offset: Vector2 = parsed["offset"]
	offset.y += float(stack_index) * (size.y + 8.0)
	target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	target.custom_minimum_size = size
	target.size = size

	var viewport_size := get_viewport().get_visible_rect().size
	var anchor: String = parsed["anchor"]
	var position := _anchor_to_position(anchor, viewport_size, size) + offset
	target.position = position


func _show_popup(layout_spec: String, title: String, text: String, seconds: float, can_confirm: bool) -> void:
	if _popup_open:
		_close_popup()

	_popup_open = true
	_popup_panel = POPUP_PANEL_SCENE.instantiate() as Control
	_popup_layer.add_child(_popup_panel)
	_set_label_text(_popup_panel, "PopupTitle", title)
	_set_label_text(_popup_panel, "PopupText", text)

	var button := _popup_panel.get_node_or_null("%PopupButton") as Button
	if button != null:
		button.visible = can_confirm
		button.pressed.connect(_close_popup)

	var timer_label := _popup_panel.get_node_or_null("%PopupTimerLabel") as Label
	if timer_label != null:
		timer_label.text = "%.1fs" % seconds if seconds > 0.0 else ""

	apply_canvas_layout_spec(_popup_panel, layout_spec)
	_popup_panel.show()

	if seconds > 0.0:
		get_tree().create_timer(seconds).timeout.connect(_close_popup, CONNECT_ONE_SHOT)

	await popup_closed


func _close_popup() -> void:
	if not _popup_open:
		return
	_popup_open = false
	if is_instance_valid(_popup_panel):
		_popup_panel.queue_free()
	popup_closed.emit()


func _apply_breadcrumb_layouts(layout_spec: String) -> void:
	for index in _breadcrumb_items.size():
		var item := _breadcrumb_items[index]
		if is_instance_valid(item):
			apply_canvas_layout_spec(item, layout_spec, index)


func _set_label_text(root: Node, node_name: String, value: String) -> void:
	var node := root.get_node_or_null("%" + node_name)
	if node == null:
		return
	if node is RichTextLabel:
		node.text = value
	elif node is Label:
		node.text = value


func _parse_layout_spec(layout_spec: String, fallback_size: Vector2) -> Dictionary:
	var spec := layout_spec.strip_edges()
	if spec.is_empty():
		spec = "center"

	var anchor_part := spec
	var size := fallback_size
	if size.x <= 0.0 or size.y <= 0.0:
		size = Vector2(360, 84)

	var at_index := spec.find("@")
	if at_index >= 0:
		anchor_part = spec.substr(0, at_index)
		var size_part := spec.substr(at_index + 1)
		size = _parse_size(size_part, size)

	var anchor := anchor_part
	var offset := Vector2.ZERO
	var plus_index := anchor_part.find("+")
	if plus_index >= 0:
		anchor = anchor_part.substr(0, plus_index)
		offset = _parse_offset(anchor_part.substr(plus_index + 1))
	elif anchor_part.find("-") > 0:
		var minus_index := anchor_part.find("-")
		anchor = anchor_part.substr(0, minus_index)
		offset = -_parse_offset(anchor_part.substr(minus_index + 1))

	return {
		"anchor": anchor.strip_edges(),
		"offset": offset,
		"size": size,
	}


func _parse_size(value: String, fallback: Vector2) -> Vector2:
	var parts := value.to_lower().split("x", false)
	if parts.size() != 2:
		return fallback
	var width := parts[0].to_float()
	var height := parts[1].to_float()
	if width <= 0.0 or height <= 0.0:
		return fallback
	return Vector2(width, height)


func _parse_offset(value: String) -> Vector2:
	var parts := value.split(",", false)
	if parts.size() != 2:
		return Vector2.ZERO
	return Vector2(parts[0].to_float(), parts[1].to_float())


func _anchor_to_position(anchor: String, viewport_size: Vector2, size: Vector2) -> Vector2:
	match anchor:
		"center":
			return (viewport_size - size) * 0.5
		"top":
			return Vector2((viewport_size.x - size.x) * 0.5, 24)
		"bottom":
			return Vector2((viewport_size.x - size.x) * 0.5, viewport_size.y - size.y - 24)
		"left":
			return Vector2(24, (viewport_size.y - size.y) * 0.5)
		"right":
			return Vector2(viewport_size.x - size.x - 24, (viewport_size.y - size.y) * 0.5)
		"top_left":
			return Vector2(24, 24)
		"top_right":
			return Vector2(viewport_size.x - size.x - 24, 24)
		"bottom_left":
			return Vector2(24, viewport_size.y - size.y - 24)
		"bottom_right":
			return Vector2(viewport_size.x - size.x - 24, viewport_size.y - size.y - 24)
		_:
			return (viewport_size - size) * 0.5
