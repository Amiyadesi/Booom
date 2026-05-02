extends CharacterComponentBase
class_name HealthComponent

signal health_changed(current_health: int, max_health: int)
signal damaged(amount: int, current_health: int, max_health: int)
signal healed(amount: int, current_health: int, max_health: int)
signal died

@export var max_health: int = 10
@export var current_health: int = 10


func _component_ready() -> void:
	max_health = maxi(max_health, 1)
	current_health = clampi(current_health, 0, max_health)
	_emit_health_changed()


func set_max_health(value: int, refill_current: bool = false) -> void:
	max_health = maxi(value, 1)
	if refill_current:
		current_health = max_health
	else:
		current_health = clampi(current_health, 0, max_health)
	_emit_health_changed()


func set_health(value: int) -> void:
	current_health = clampi(value, 0, max_health)
	_emit_health_changed()
	if current_health <= 0:
		died.emit()


func damage(amount: int) -> void:
	if amount <= 0:
		return
	current_health = clampi(current_health - amount, 0, max_health)
	damaged.emit(amount, current_health, max_health)
	_emit_health_changed()
	if current_health <= 0:
		died.emit()


func heal(amount: int) -> void:
	if amount <= 0:
		return
	current_health = clampi(current_health + amount, 0, max_health)
	healed.emit(amount, current_health, max_health)
	_emit_health_changed()


func revive(fill_to_max: bool = true) -> void:
	if fill_to_max:
		current_health = max_health
	else:
		current_health = maxi(current_health, 1)
	_emit_health_changed()


func get_component_data() -> Dictionary:
	return {
		"enabled": enabled,
		"max_health": max_health,
		"current_health": current_health,
	}


func _emit_health_changed() -> void:
	health_changed.emit(current_health, max_health)
