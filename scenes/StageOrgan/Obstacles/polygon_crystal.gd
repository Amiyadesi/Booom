extends Area2D
class_name PolygonCrystal

signal crystal_destroyed(crystal: Node2D)

const PLAYER_TEAM := &"player"
const LASER_CONTACT_GRACE := 0.18

@export var laser_break_seconds: float = 1.5
@export var spin_degrees_per_second: float = 34.0
@export var invalid_flash_decay: float = 7.0
@export var damage: int = 999999
@export var is_lethal: bool = true

var _visibility_state := MainViewportVisibility2D.VisibilityState.NONE
var _forced_visibility_for_test := false
var _destroyed := false
var _laser_exposure_seconds := 0.0
var _laser_contact_timer := 0.0
var _invalid_flash := 0.0

@onready var visibility_checker: MainViewportVisibility2D = $MainViewportVisibility2D
@onready var shell: Polygon2D = $Shell
@onready var core: Polygon2D = $Core
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var break_particles: GPUParticles2D = $BreakParticles


func _ready() -> void:
	collision_layer = 16
	collision_mask = 12
	monitoring = true
	monitorable = true
	area_entered.connect(_try_kill_player)
	if visibility_checker != null:
		visibility_checker.visibility_state_changed.connect(_on_visibility_state_changed)
		_visibility_state = visibility_checker.get_visibility_state()


func _process(delta: float) -> void:
	if _destroyed:
		return
	rotation_degrees += spin_degrees_per_second * delta
	_invalid_flash = maxf(0.0, _invalid_flash - delta * invalid_flash_decay)
	_apply_colors()

	if _laser_contact_timer > 0.0 and _visibility_state == MainViewportVisibility2D.VisibilityState.PARTIAL:
		_laser_exposure_seconds += delta
		if _laser_exposure_seconds >= laser_break_seconds:
			_break_crystal()
	else:
		_laser_exposure_seconds = maxf(0.0, _laser_exposure_seconds - delta * 0.85)
	_laser_contact_timer = maxf(0.0, _laser_contact_timer - delta)


func receive_hit(hitbox: Area2D) -> bool:
	if _destroyed:
		return false
	if _get_source_team(hitbox) not in [&"", PLAYER_TEAM]:
		return false

	if _visibility_state != MainViewportVisibility2D.VisibilityState.PARTIAL:
		_laser_exposure_seconds = 0.0
		_invalid_flash = 1.0
		_apply_colors()
		return false

	if _is_laser_hit(hitbox):
		_laser_contact_timer = LASER_CONTACT_GRACE
		return true

	_break_crystal()
	return true


func force_visibility_state_for_test(state: int) -> void:
	_forced_visibility_for_test = true
	_visibility_state = state


func is_destroyed() -> bool:
	return _destroyed


func _try_kill_player(area: Area2D) -> void:
	if _destroyed or area == null or not is_lethal:
		return
	if area.name != &"Hurtbox" or not area.has_method("receive_hit"):
		return
	area.call("receive_hit", self)


func _on_visibility_state_changed(state: MainViewportVisibility2D.VisibilityState, _previous_state: MainViewportVisibility2D.VisibilityState) -> void:
	if _forced_visibility_for_test:
		return
	_visibility_state = state


func _is_laser_hit(hitbox: Area2D) -> bool:
	return hitbox != null and (hitbox.is_in_group("laser_beams") or hitbox.has_method("get_segment_start"))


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


func _break_crystal() -> void:
	if _destroyed:
		return
	_destroyed = true
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if break_particles != null:
		break_particles.restart()
	crystal_destroyed.emit(self)
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(shell, "scale", Vector2(1.35, 1.35), 0.12)
	tween.tween_property(core, "scale", Vector2.ZERO, 0.12)
	tween.tween_property(self, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(queue_free)


func _apply_colors() -> void:
	var reject := _invalid_flash
	shell.color = Color(0.38, 0.16, 0.8, 0.9).lerp(Color(0.8, 1.0, 1.0, 1.0), reject)
	core.color = Color(1.0, 0.18, 0.72, 0.95).lerp(Color.WHITE, reject)
