extends Area2D
class_name MechanismButton2D

signal pressed(button: MechanismButton2D)
signal released(button: MechanismButton2D)
signal triggered(button: MechanismButton2D, trigger_count: int)

enum TriggerMode {
	ONE_SHOT,
	REPEATABLE,
}

## ONE_SHOT 只触发一次 triggered；REPEATABLE 每次从未按下变为按下都会触发。
@export var trigger_mode: TriggerMode = TriggerMode.REPEATABLE
## true 时只接受 PlayerComponent。需要其它物体踩按钮时关闭它，改用 required_group。
@export var player_only: bool = true
## 非空时，进入区域的 body 还必须属于这个 group。
@export var required_group: StringName = &""
## false 时忽略进入/离开，但不会清空已经记录的触发次数。
@export var enabled: bool = true

var trigger_count: int = 0
var _has_triggered: bool = false
var _is_pressed: bool = false
var _pressing_bodies: Dictionary = {}


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func reset_button() -> void:
	trigger_count = 0
	_has_triggered = false
	_is_pressed = false
	_pressing_bodies.clear()


func is_pressed() -> bool:
	return _is_pressed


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


func _try_trigger() -> void:
	if trigger_mode == TriggerMode.ONE_SHOT and _has_triggered:
		return
	_has_triggered = true
	trigger_count += 1
	triggered.emit(self, trigger_count)


func _accepts_body(body: Node) -> bool:
	if body == null:
		return false
	if player_only and not (body is PlayerComponent) and not (body is CharacterBody2D):
		return false
	if not required_group.is_empty() and not body.is_in_group(required_group):
		return false
	return body is Node2D
