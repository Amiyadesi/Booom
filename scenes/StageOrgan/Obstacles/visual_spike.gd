extends Node2D

const MAIN_VIEWPORT_VISIBILITY_NONE := 0
const GHOST_ALPHA := 0.3

@onready var main_viewport_visibility: Node = $MainViewportVisibility2D
@onready var sprite: CanvasItem = $Sprite2D
@onready var hitbox: Area2D = $Hitbox
@onready var collision_shape_2d: CollisionShape2D = $Hitbox/CollisionShape2D

var _sprite_base_modulate := Color.WHITE

func _ready() -> void:
	if sprite != null:
		_sprite_base_modulate = sprite.modulate
	if main_viewport_visibility != null:
		main_viewport_visibility.visibility_state_changed.connect(_on_main_viewport_visibility_changed)
		_apply_main_viewport_visibility(main_viewport_visibility.get_visibility_state())


func _on_main_viewport_visibility_changed(state: int, _previous_state: int) -> void:
	_apply_main_viewport_visibility(state)


func _apply_main_viewport_visibility(state: int) -> void:
	var active := state != MAIN_VIEWPORT_VISIBILITY_NONE
	sprite.visible = true
	var next_modulate := _sprite_base_modulate
	next_modulate.a = _sprite_base_modulate.a * (1.0 if active else GHOST_ALPHA)
	sprite.modulate = next_modulate
	hitbox.set_deferred("monitoring", active)
	hitbox.set_deferred("monitorable", active)
	if collision_shape_2d != null:
		collision_shape_2d.set_deferred("disabled", not active)
