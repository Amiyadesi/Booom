extends StaticBody2D
class_name BossChaseEyePlatform

enum MotionMode { VERTICAL_DOWN, HORIZONTAL_RIGHT, HORIZONTAL_LEFT }

signal laser_teleport_requested(platform: BossChaseEyePlatform)

@export var laser_teleport_cooldown_seconds: float = 0.25
@export var laser_hit_flash_seconds: float = 0.18
@export var drift_down_speed: float = 42.0
@export var drift_right_speed: float = 92.0
@export var motion_mode: MotionMode = MotionMode.VERTICAL_DOWN

var _laser_teleport_cooldown := 0.0
var _hit_flash_timer := 0.0
var _motion_anchor := Vector2.ZERO

@onready var body_visual: Polygon2D = $VisualRoot/Body
@onready var eye_visual: Polygon2D = $VisualRoot/Eye
@onready var glow_line: Line2D = $VisualRoot/GlowLine


func _ready() -> void:
	collision_layer = 64
	collision_mask = 2
	_motion_anchor = global_position


func _physics_process(delta: float) -> void:
	_laser_teleport_cooldown = maxf(0.0, _laser_teleport_cooldown - delta)
	_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	match motion_mode:
		MotionMode.HORIZONTAL_RIGHT:
			global_position.x += drift_right_speed * delta
		MotionMode.HORIZONTAL_LEFT:
			global_position.x -= drift_right_speed * delta
		_:
			global_position.y += drift_down_speed * delta
	_update_visual(delta)


func receive_hit(hitbox: Area2D) -> bool:
	if _get_source_team(hitbox) != &"player":
		return false
	_hit_flash_timer = maxf(laser_hit_flash_seconds, 0.0)
	if _laser_teleport_cooldown <= 0.0:
		_laser_teleport_cooldown = maxf(laser_teleport_cooldown_seconds, 0.0)
		laser_teleport_requested.emit(self)
	return true


func reset_motion_anchor() -> void:
	_motion_anchor = global_position


func _update_visual(delta: float) -> void:
	var flash := 1.0 if _hit_flash_timer > 0.0 else 0.0
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * (2.0 + flash))
	body_visual.color = Color(0.09, 0.13, 0.18, 0.96).lerp(Color(0.16, 0.48, 0.56, 1.0), flash * 0.55)
	eye_visual.color = Color(0.25, 0.95, 1.0, 0.68 + pulse * 0.2)
	glow_line.width = lerpf(3.0, 6.0, flash)
	glow_line.default_color = Color(0.35, 1.0, 1.0, 0.18 + pulse * 0.28 + flash * 0.22)
	$VisualRoot.rotation = sin(Time.get_ticks_msec() / 1000.0 * 1.8) * 0.018


func _get_source_team(hitbox: Area2D) -> StringName:
	if hitbox == null:
		return &""
	if hitbox.has_method("get_team"):
		var team = hitbox.call("get_team")
		return team if team is StringName else StringName(str(team))
	var team_value = hitbox.get("team")
	if team_value == null:
		return &""
	return team_value if team_value is StringName else StringName(str(team_value))
