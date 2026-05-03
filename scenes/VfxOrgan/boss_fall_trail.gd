extends Area2D
class_name BossFallTrail

@export var slide_velocity: Vector2 = Vector2(0.0, 520.0)
@export var trail_width: float = 82.0

var _active := false

@onready var glow_line: Line2D = $GlowLine
@onready var core_line: Line2D = $CoreLine
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var particles: GPUParticles2D = $TrailParticles


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	activate(false)


func set_trail(start_global: Vector2, end_global: Vector2) -> void:
	global_position = start_global
	var local_end := end_global - start_global
	glow_line.points = PackedVector2Array([Vector2.ZERO, local_end])
	core_line.points = PackedVector2Array([Vector2.ZERO, local_end])
	var length := maxf(local_end.length(), 1.0)
	var shape := collision_shape.shape as RectangleShape2D
	if shape == null:
		shape = RectangleShape2D.new()
		collision_shape.shape = shape
	shape.size = Vector2(length, trail_width)
	collision_shape.position = local_end * 0.5
	collision_shape.rotation = local_end.angle()
	particles.position = local_end * 0.5
	particles.rotation = local_end.angle() + PI * 0.5


func activate(active: bool = true) -> void:
	_active = active
	visible = active
	monitoring = active
	monitorable = false
	if collision_shape != null:
		collision_shape.disabled = not active
	if particles != null:
		particles.emitting = active


func is_active() -> bool:
	return _active


func _physics_process(_delta: float) -> void:
	if not _active:
		return
	for body in get_overlapping_bodies():
		_apply_slide(body)


func _on_body_entered(body: Node) -> void:
	_apply_slide(body)


func _on_body_exited(_body: Node) -> void:
	pass


func _apply_slide(body: Node) -> void:
	if body == null or not (body.is_in_group("player") or body is CharacterBody2D):
		return
	if body is CharacterBody2D:
		var character := body as CharacterBody2D
		character.velocity = character.velocity.lerp(slide_velocity, 0.45)
