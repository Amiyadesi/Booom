extends Area2D
class_name MechanismButton2D

signal pressed(button: MechanismButton2D)
signal released(button: MechanismButton2D)
signal triggered(button: MechanismButton2D, trigger_count: int)
signal activation_started(button: MechanismButton2D, trigger_count: int)
signal activation_refreshed(button: MechanismButton2D, trigger_count: int)
signal activation_ended(button: MechanismButton2D)

enum TriggerMode {
	ONE_SHOT,
	REPEATABLE,
}

enum ActivationMode {
	TRIGGER_ONLY,
	WHILE_PRESSED,
	TIMED,
}

## ONE_SHOT 只触发一次 triggered；REPEATABLE 每次从未按下变为按下都会触发。
@export var trigger_mode: TriggerMode = TriggerMode.REPEATABLE
## TRIGGER_ONLY 只发 triggered；WHILE_PRESSED 在踩住期间保持激活；TIMED 在触发后保持一段时间。
@export var activation_mode: ActivationMode = ActivationMode.TRIGGER_ONLY
## TIMED 模式下的激活持续时间。激活期间再次触发会刷新剩余时间。
@export_range(0.0, 30.0, 0.05, "suffix:s") var activation_seconds: float = 1.5
## true 时只接受 PlayerComponent。需要其它物体踩按钮时关闭它，改用 required_group。
@export var player_only: bool = true
## 非空时，进入区域的 body 还必须属于这个 group。
@export var required_group: StringName = &""
## false 时忽略进入/离开，但不会清空已经记录的触发次数。
@export var enabled: bool = true

var trigger_count: int = 0
var _has_triggered: bool = false
var _is_pressed: bool = false
var _is_active: bool = false
var _activation_expires_at_msec: int = 0
var _pressing_bodies: Dictionary = {}


func _ready() -> void:
	set_process(false)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	if activation_mode != ActivationMode.TIMED or not _is_active:
		set_process(false)
		return
	if Time.get_ticks_msec() >= _activation_expires_at_msec:
		_end_activation()


func reset_button() -> void:
	trigger_count = 0
	_has_triggered = false
	_is_pressed = false
	_is_active = false
	_activation_expires_at_msec = 0
	_pressing_bodies.clear()
	set_process(false)


func is_pressed() -> bool:
	return _is_pressed


func is_active() -> bool:
	return _is_active


func _on_body_entered(body: Node2D) -> void:
	if not enabled or not _accepts_body(body):
		return
	var body_id := body.get_instance_id()
	if _pressing_bodies.has(body_id):
		return
	_pressing_bodies[body_id] = body
	if not _is_pressed:
		_set_pressed(true)


func _on_body_exited(body: Node2D) -> void:
	if not _accepts_body(body):
		return
	_pressing_bodies.erase(body.get_instance_id())
	if _is_pressed and _pressing_bodies.is_empty():
		_set_pressed(false)


func _set_pressed(value: bool) -> void:
	_is_pressed = value
	if _is_pressed:
		pressed.emit(self)
		_try_trigger()
	else:
		released.emit(self)
		if activation_mode == ActivationMode.WHILE_PRESSED:
			_end_activation()


func _try_trigger() -> void:
	if trigger_mode == TriggerMode.ONE_SHOT and _has_triggered:
		return
	_has_triggered = true
	trigger_count += 1
	triggered.emit(self, trigger_count)
	_update_activation_from_trigger()


func _update_activation_from_trigger() -> void:
	match activation_mode:
		ActivationMode.WHILE_PRESSED:
			_begin_or_refresh_activation()
		ActivationMode.TIMED:
			_activation_expires_at_msec = Time.get_ticks_msec() + int(maxf(activation_seconds, 0.0) * 1000.0)
			_begin_or_refresh_activation()
			if activation_seconds <= 0.0:
				_end_activation()
			else:
				set_process(true)
		_:
			pass


func _begin_or_refresh_activation() -> void:
	if _is_active:
		activation_refreshed.emit(self, trigger_count)
		return
	_is_active = true
	activation_started.emit(self, trigger_count)


func _end_activation() -> void:
	if not _is_active:
		return
	_is_active = false
	_activation_expires_at_msec = 0
	if activation_mode == ActivationMode.TIMED:
		set_process(false)
	activation_ended.emit(self)


func _accepts_body(body: Node) -> bool:
	if body == null:
		return false
	if player_only and not (body is PlayerComponent) and not (body is CharacterBody2D):
		return false
	if not required_group.is_empty() and not body.is_in_group(required_group):
		return false
	return body is Node2D
