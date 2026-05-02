extends Node2D
class_name FinalBoss

signal health_changed(current: int, max: int)
signal phase_changed(phase: String)
signal defeated

@export var max_health: int = 200
@export var window_id: StringName = &"game"
@export var ui_deception_interval: float = 2.6
@export var window_attack_interval: float = 3.2
@export var window_shift_offset: Vector2i = Vector2i(180, -64)
@export var crush_edges: Dictionary = {"left": -96, "top": -48, "right": -96, "bottom": -72}
@export var crush_duration: float = 0.28
@export var crush_hold_seconds: float = 0.65
@export var teaser_window_count: int = 3

var current_health: int
var state_machine: Node
var _phase := &"ui"
var _fake_ui_layer: CanvasLayer
var _shift_sign := 1
var _active_crush_token := 0
var _defeated := false

const BossStateMachineScript := preload("res://scenes/EntityOrgan/Boss/States/boss_state_machine.gd")
const PhaseUIScript := preload("res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_ui.gd")
const PhaseWindowScript := preload("res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_window.gd")

func _ready() -> void:
	current_health = max_health
	state_machine = BossStateMachineScript.new()
	state_machine.name = "BossStateMachine"
	add_child(state_machine)
	var initial_phase = PhaseUIScript.new(self, state_machine)
	state_machine.change_state(initial_phase)
	health_changed.emit(current_health, max_health)
	phase_changed.emit(String(_phase))

func _physics_process(delta: float) -> void:
	if state_machine != null and state_machine.has_method("physics_update"):
		state_machine.call("physics_update", delta)

func _process(delta: float) -> void:
	if state_machine != null and state_machine.has_method("update"):
		state_machine.call("update", delta)


func receive_hit(hitbox: Area2D) -> bool:
	if _defeated:
		return false
	if hitbox != null and hitbox.has_method("get_team") and hitbox.call("get_team") != &"player":
		return false
	var damage_value = hitbox.get("damage") if hitbox != null else 1
	take_damage(maxi(int(damage_value), 1))
	return true


func take_damage(amount: int) -> void:
	if _defeated:
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, max_health)
	if current_health <= 0:
		trigger_defeat()
		return
	if current_health <= int(max_health * 0.67) and _phase == &"ui":
		_change_phase(&"window")


func perform_ui_deception() -> void:
	spawn_fake_error("Boundary access violation", Vector2(320.0 + randf() * 420.0, 110.0 + randf() * 220.0))
	var controller := _resolve_window_controller()
	if controller != null and controller.has_method("shake"):
		controller.call("shake", Vector2i(10, 0), 0.16, 2)

func spawn_fake_error(message: String, pos: Vector2) -> void:
	var layer := _ensure_fake_ui_layer()
	var panel := PanelContainer.new()
	panel.position = pos
	panel.custom_minimum_size = Vector2(280.0, 86.0)
	panel.modulate.a = 0.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.06, 0.92)
	style.border_color = Color(0.92, 0.15, 0.08, 0.95)
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = "ERROR\n%s" % message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.72, 1.0))
	panel.add_child(label)
	layer.add_child(panel)
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.08)
	tween.tween_interval(1.15)
	tween.tween_property(panel, "modulate:a", 0.0, 0.18)
	tween.tween_callback(panel.queue_free)


func perform_window_crush() -> void:
	crush_window(crush_edges, crush_hold_seconds, crush_duration)


func perform_window_shift() -> void:
	_shift_sign *= -1
	shift_window(window_shift_offset * _shift_sign, 0.24)


func crush_window(edges: Dictionary = {}, hold_seconds: float = -1.0, duration: float = -1.0) -> void:
	var bounds := _resolve_window_bounds_manager()
	if bounds == null or not bounds.has_method("begin_temporary_edges"):
		return
	if _active_crush_token != 0 and bounds.has_method("end_temporary_edges"):
		bounds.call("end_temporary_edges", _active_crush_token)
		_active_crush_token = 0

	var resolved_edges := crush_edges if edges.is_empty() else edges
	_active_crush_token = _call_bounds_with_duration(bounds, "begin_temporary_edges", [resolved_edges], duration)
	if hold_seconds < 0.0:
		hold_seconds = crush_hold_seconds
	if hold_seconds <= 0.0:
		return
	await get_tree().create_timer(hold_seconds).timeout
	if _defeated:
		return
	if is_instance_valid(bounds) and _active_crush_token != 0 and bounds.has_method("end_temporary_edges"):
		_call_bounds_with_duration(bounds, "end_temporary_edges", [_active_crush_token], duration)
		_active_crush_token = 0


func shift_window(offset: Vector2i, duration: float = 0.24) -> void:
	var bounds := _resolve_window_bounds_manager()
	if bounds != null and bounds.has_method("shift_window"):
		bounds.call("shift_window", offset, duration)
		return
	var controller := _resolve_window_controller()
	var target_window := _resolve_managed_window()
	if controller != null and target_window != null and controller.has_method("animate_position"):
		controller.call("animate_position", target_window.position + offset, duration)


func restore_window(duration: float = 0.24) -> void:
	var bounds := _resolve_window_bounds_manager()
	if bounds != null and bounds.has_method("restore_base_window"):
		bounds.call("restore_base_window", duration)
		return
	var controller := _resolve_window_controller()
	if controller != null and controller.has_method("restore_base_rect"):
		controller.call("restore_base_rect", duration)


func show_multi_window_teaser() -> void:
	var manager := _resolve_window_manager()
	if manager != null and manager.has_method("spawn_observation_teaser_windows"):
		manager.call("spawn_observation_teaser_windows", teaser_window_count)


func trigger_defeat() -> void:
	if _defeated:
		return
	_defeated = true
	restore_window(0.22)
	show_multi_window_teaser()
	defeated.emit()


func _change_phase(next_phase: StringName) -> void:
	_phase = next_phase
	phase_changed.emit(String(_phase))
	if state_machine == null:
		return
	if next_phase == &"window":
		state_machine.call("change_state", PhaseWindowScript.new(self, state_machine))


func _ensure_fake_ui_layer() -> CanvasLayer:
	if _fake_ui_layer != null:
		return _fake_ui_layer
	_fake_ui_layer = CanvasLayer.new()
	_fake_ui_layer.name = "FakeErrorLayer"
	_fake_ui_layer.layer = 40
	add_child(_fake_ui_layer)
	return _fake_ui_layer


func _resolve_window_bounds_manager() -> Node:
	var managers := get_tree().get_nodes_in_group(&"window_bounds_manager")
	for manager in managers:
		if manager.get("window_id") == window_id:
			return manager
	return get_tree().get_first_node_in_group(&"window_bounds_manager")


func _resolve_window_controller() -> Node:
	var manager := _resolve_window_manager()
	if manager == null or not manager.has_method("get_controller_by_id"):
		return null
	return manager.call("get_controller_by_id", window_id) as Node


func _resolve_managed_window() -> Window:
	var manager := _resolve_window_manager()
	if manager == null or not manager.has_method("get_window_by_id"):
		return null
	return manager.call("get_window_by_id", window_id) as Window


func _resolve_window_manager() -> Node:
	return get_tree().get_first_node_in_group(&"window_manager")


func _call_bounds_with_duration(bounds: Node, method: StringName, args: Array, duration: float) -> int:
	var previous_duration = bounds.get("animation_duration")
	if duration >= 0.0:
		bounds.set("animation_duration", duration)
	var result = bounds.callv(method, args)
	if duration >= 0.0:
		bounds.set("animation_duration", previous_duration)
	return int(result) if result != null else 0
