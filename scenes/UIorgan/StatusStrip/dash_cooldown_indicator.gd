extends Control
class_name DashCooldownIndicator

@onready var _circle: ColorRect = $Circle
@onready var _label: Label = $Label

var _shader_material: ShaderMaterial
var _on_cooldown: bool = false


func _ready() -> void:
	if _circle != null and _circle.material is ShaderMaterial:
		_shader_material = _circle.material as ShaderMaterial
	visible = true
	_set_progress(1.0)


func set_cooldown(remaining: float, total: float) -> void:
	if total <= 0.0:
		_set_progress(1.0)
		_on_cooldown = false
		return
	var ratio := clampf(1.0 - (remaining / total), 0.0, 1.0)
	_set_progress(ratio)
	_on_cooldown = remaining > 0.0


func _set_progress(value: float) -> void:
	if _shader_material != null:
		_shader_material.set_shader_parameter("progress", value)
