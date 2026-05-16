extends Control
class_name LaserReadyIndicator

@onready var _panel: Panel = $Panel
@onready var _label: Label = $Panel/Label

var _unlocked: bool = false
var _firing: bool = false


func _ready() -> void:
	visible = false
	modulate.a = 0.0


func set_unlocked(unlocked: bool) -> void:
	if _unlocked == unlocked:
		return
	_unlocked = unlocked
	if unlocked:
		visible = true
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.22)
	else:
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.22)
		tween.tween_callback(func(): visible = false)


func set_firing(firing: bool) -> void:
	if _firing == firing:
		return
	_firing = firing
	var target_modulate := Color(1.0, 0.92, 0.62, 1.0) if firing else Color(0.86, 0.66, 0.32, 1.0)
	if _label != null:
		var tween := create_tween()
		tween.tween_property(_label, "modulate", target_modulate, 0.14)
