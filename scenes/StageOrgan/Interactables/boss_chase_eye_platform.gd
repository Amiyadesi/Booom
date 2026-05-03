extends StaticBody2D
class_name BossChaseEyePlatform

@export var stasis_seconds: float = 1.1
@export var drift_down_speed: float = 42.0
@export var stasis_glow_multiplier: float = 1.6

var _stasis_timer := 0.0
var _base_y := 0.0

@onready var body_visual: Polygon2D = $VisualRoot/Body
@onready var eye_visual: Polygon2D = $VisualRoot/Eye
@onready var glow_line: Line2D = $VisualRoot/GlowLine


func _ready() -> void:
	collision_layer = 64
	collision_mask = 2
	_base_y = global_position.y


func _physics_process(delta: float) -> void:
	if _stasis_timer > 0.0:
		_stasis_timer = maxf(0.0, _stasis_timer - delta)
	else:
		global_position.y += drift_down_speed * delta
	_update_visual(delta)


func receive_hit(hitbox: Area2D) -> bool:
	if _get_source_team(hitbox) != &"player":
		return false
	_stasis_timer = stasis_seconds
	return true


func is_in_stasis() -> bool:
	return _stasis_timer > 0.0


func reset_motion_anchor() -> void:
	_base_y = global_position.y


func _update_visual(delta: float) -> void:
	var stasis := 1.0 if is_in_stasis() else 0.0
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * (2.0 + stasis))
	body_visual.color = Color(0.09, 0.13, 0.18, 0.96).lerp(Color(0.16, 0.48, 0.56, 1.0), stasis * 0.55)
	eye_visual.color = Color(0.25, 0.95, 1.0, 0.68 + pulse * 0.2)
	glow_line.width = lerpf(3.0, 6.0 * stasis_glow_multiplier, stasis)
	glow_line.default_color = Color(0.35, 1.0, 1.0, 0.18 + pulse * 0.28 + stasis * 0.22)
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
