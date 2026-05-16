extends Control
class_name CameraSealIndicator

@onready var _panel: Panel = $Panel
@onready var _label: Label = $Panel/Label
@onready var _timer_label: Label = $Panel/TimerLabel

var _seconds_left: float = 0.0


func _ready() -> void:
	visible = false
	modulate.a = 0.0


func set_active(active: bool, seconds_left: float = 0.0) -> void:
	_seconds_left = seconds_left
	if active:
		visible = true
		_update_timer_text()
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.18)
	else:
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.22)
		tween.tween_callback(func(): visible = false)


func update_timer(seconds_left: float) -> void:
	_seconds_left = max(seconds_left, 0.0)
	_update_timer_text()


func _update_timer_text() -> void:
	if _timer_label != null:
		_timer_label.text = "%0.1fs" % _seconds_left
