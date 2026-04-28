extends CharacterComponentBase
class_name FallDamageComponent

const HEALTH_COMPONENT_SCRIPT := preload("uid://dkmasl50w1ywq")

signal fall_impact(start_y: float, end_y: float, fall_distance: float, damage: int)

@export var safe_fall_distance: float = 180.0
@export var damage_per_pixel: float = 0.10
@export var health_component_path: NodePath
@export var auto_apply_damage: bool = true

var _was_on_floor: bool = true
var _tracking_fall: bool = false
var _fall_start_y: float = 0.0
var _highest_point_y: float = 0.0
var health_component: Node = null


func _component_ready() -> void:
	if not health_component_path.is_empty():
		health_component = get_node_or_null(health_component_path)
	if not health_component:
		health_component = find_component(HEALTH_COMPONENT_SCRIPT)
	if character != null:
		_was_on_floor = character.is_on_floor()


func _on_disable() -> void:
	_tracking_fall = false
	_was_on_floor = true
	_highest_point_y = 0.0

func _physics_process(delta: float) -> void:
	if not self_driven: return
	physics_tick(delta)


func physics_tick(_delta: float) -> void:
	if not enabled or character == null:
		return

	var on_floor := character.is_on_floor()

	if not on_floor and _was_on_floor:
		_tracking_fall = true
		_fall_start_y = character.global_position.y
		_highest_point_y = character.global_position.y
	elif not on_floor and _tracking_fall:
		_highest_point_y = minf(_highest_point_y, character.global_position.y)
	elif on_floor and not _was_on_floor and _tracking_fall:
		var end_y := character.global_position.y
		var fall_distance := maxf(end_y - _highest_point_y, 0.0)
		var damage := _calculate_damage(fall_distance)
		if auto_apply_damage and damage > 0 and health_component != null:
			health_component.damage(damage)
		fall_impact.emit(_fall_start_y, end_y, fall_distance, damage)
		_tracking_fall = false
		_highest_point_y = 0.0

	_was_on_floor = on_floor


func _calculate_damage(fall_distance: float) -> int:
	if fall_distance <= safe_fall_distance:
		return 0
	return maxi(int(round((fall_distance - safe_fall_distance) * damage_per_pixel)), 1)


func get_component_data() -> Dictionary:
	return {
		"enabled": enabled,
		"safe_fall_distance": safe_fall_distance,
		"damage_per_pixel": damage_per_pixel,
		"tracking_fall": _tracking_fall,
		"fall_start_y": _fall_start_y,
		"highest_point_y": _highest_point_y,
	}
