extends Area2D
class_name LaserDeathZone

@export var damage: int = 999999
@export var is_lethal: bool = true
@export var pulse_seconds: float = 0.55

@onready var glow_line: Line2D = $GlowLine
@onready var core_line: Line2D = $CoreLine
@onready var spark_particles: GPUParticles2D = $SparkParticles


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	monitoring = true
	monitorable = false
	if spark_particles != null:
		spark_particles.emitting = true


func _process(_delta: float) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU / maxf(pulse_seconds, 0.01))
	if glow_line != null:
		glow_line.width = lerpf(18.0, 30.0, pulse)
		glow_line.default_color = Color(1.0, 0.05, 0.18, lerpf(0.18, 0.35, pulse))
	if core_line != null:
		core_line.width = lerpf(4.0, 8.0, pulse)
		core_line.default_color = Color(1.0, 0.82, 0.3, lerpf(0.72, 1.0, pulse))


func _on_body_entered(body: Node) -> void:
	if body == null or not (body.is_in_group("player") or body is CharacterBody2D):
		return
	if body.has_method("receive_hit"):
		body.call("receive_hit", self)
