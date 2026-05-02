extends CharacterComponentBase
class_name JumpComponent
## 跳跃组件 - 相位化跳跃（Grounded / Rising / Falling）+ 曲线化手感
## 参考 time-runner 的组件边界：
##   - 输入只来自 InputComponent
##   - 重力互斥由 StateCoordinator 协调
##   - JumpComponent 自己只负责跳跃相位、曲线和垂直速度

signal jumped
signal landed
signal phase_changed(new_phase: int)

enum JumpPhase { GROUNDED, RISING, FALLING }

@export_group("Jump Shape")
@export var max_rise_height: float = 50.0
@export var min_rise_height: float = 28.0
@export var rise_time: float = 0.20
@export var fall_time: float = 0.15

@export_group("Jump Feel Curves")
@export var rise_curve: Curve
@export var fall_curve: Curve

@export_group("Jump Settings")
@export var max_jump_count: int = 1

@export_group("Assist")
@export var coyote_time: float = 0.12
@export var pre_jump_time: float = 0.12

@export_group("Dependencies")
@export var input_component: InputComponent
@export var gravity_component: GravityComponent

var is_jumping: bool = false
var current_phase: JumpPhase = JumpPhase.GROUNDED
var current_jump_count: int = 0
var active_rise_height: float = 0.0
var jump_height_multiplier: float = 1.0

var _rise_timer: float = 0.0
var _fall_timer: float = 0.0
var _coyote_timer: float = 0.0
var _pre_jump_timer: float = 0.0
var _was_on_floor: bool = true
var _min_height_reached: bool = false
var _jump_released_early: bool = false

func _component_ready() -> void:
	if not input_component:
		input_component = find_component(InputComponent) as InputComponent
	if not gravity_component:
		gravity_component = find_component(GravityComponent) as GravityComponent

	if input_component:
		input_component.jump_pressed.connect(_on_jump_pressed)
		input_component.jump_released.connect(_on_jump_released)

func _on_disable() -> void:
	is_jumping = false
	current_jump_count = 0
	_rise_timer = 0.0
	_fall_timer = 0.0
	_coyote_timer = 0.0
	_pre_jump_timer = 0.0
	_min_height_reached = false
	_jump_released_early = false
	_set_phase(JumpPhase.GROUNDED)

func _on_enable() -> void:
	if character and character.is_on_floor():
		_was_on_floor = true
		_coyote_timer = coyote_time
	else:
		_was_on_floor = false
		_coyote_timer = 0.0
	_set_phase(JumpPhase.GROUNDED if _was_on_floor else JumpPhase.FALLING)

func _physics_process(delta: float) -> void:
	if not self_driven:
		return
	physics_tick(delta)

func physics_tick(delta: float) -> void:
	if not enabled or not character:
		return

	var on_floor := character.is_on_floor()

	if on_floor:
		_coyote_timer = coyote_time
		current_jump_count = 0
		if not _was_on_floor:
			_handle_landed()
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		if _coyote_timer <= 0.0 and current_jump_count == 0:
			current_jump_count = 1

	if _pre_jump_timer > 0.0:
		_pre_jump_timer -= delta
		if on_floor:
			_execute_jump()
			_was_on_floor = on_floor
			return

	match current_phase:
		JumpPhase.RISING:
			_update_rising(delta)
		JumpPhase.FALLING:
			if not on_floor:
				_update_falling(delta)

	_was_on_floor = on_floor

func _on_jump_pressed() -> void:
	if not enabled or not character:
		return

	if character.is_on_wall() and not character.is_on_floor():
		return

	if _coyote_timer > 0.0 or current_jump_count < max_jump_count:
		_execute_jump()
	else:
		_pre_jump_timer = pre_jump_time

func _on_jump_released() -> void:
	if current_phase != JumpPhase.RISING:
		return

	if _min_height_reached:
		_transition_to_fall()
	else:
		_jump_released_early = true

func _execute_jump() -> void:
	is_jumping = true
	current_jump_count += 1
	active_rise_height = max_rise_height * maxf(jump_height_multiplier, 0.01)
	_rise_timer = 0.0
	_fall_timer = 0.0
	_coyote_timer = 0.0
	_pre_jump_timer = 0.0
	_min_height_reached = false
	_jump_released_early = false
	character.velocity.y = -_get_initial_jump_velocity()
	_set_phase(JumpPhase.RISING)
	jumped.emit()

	if input_component:
		input_component.consume_buffered_input("jump")

func _update_rising(delta: float) -> void:
	_rise_timer += delta
	var t := clampf(_rise_timer / maxf(rise_time, 0.001), 0.0, 1.0)
	var curve_value := _sample_rise_curve(1.0 - t)
	character.velocity.y = -_get_initial_jump_velocity() * curve_value

	var min_ratio := clampf(_get_effective_min_rise_height() / maxf(active_rise_height, 0.001), 0.0, 1.0)
	if t >= min_ratio:
		_min_height_reached = true
		if _jump_released_early:
			_transition_to_fall()
			return

	if t >= 1.0:
		_transition_to_fall()

func _update_falling(delta: float) -> void:
	_fall_timer += delta
	var t := clampf(_fall_timer / maxf(fall_time, 0.001), 0.0, 1.0)
	var gravity_multiplier := _sample_fall_curve(t)
	var fall_gravity := _get_fall_gravity() * gravity_multiplier
	character.velocity.y += fall_gravity * delta
	if gravity_component:
		character.velocity.y = minf(character.velocity.y, gravity_component.max_fall_speed)

func _transition_to_fall() -> void:
	_set_phase(JumpPhase.FALLING)
	_fall_timer = 0.0
	character.velocity.y = maxf(character.velocity.y, 0.0)

func release_to_normal_gravity() -> void:
	## 空中冲刺结束时使用：停止跳跃曲线继续接管 Y 轴，但不额外施加下落速度。
	is_jumping = false
	_rise_timer = 0.0
	_fall_timer = 0.0
	_coyote_timer = 0.0
	_pre_jump_timer = 0.0
	_min_height_reached = false
	_jump_released_early = false
	if character and not character.is_on_floor():
		current_jump_count = maxi(current_jump_count, 1)
	_set_phase(JumpPhase.GROUNDED)

func _handle_landed() -> void:
	is_jumping = false
	_rise_timer = 0.0
	_fall_timer = 0.0
	_min_height_reached = false
	_jump_released_early = false
	_set_phase(JumpPhase.GROUNDED)
	landed.emit()

func _set_phase(next_phase: JumpPhase) -> void:
	if current_phase == next_phase:
		return
	current_phase = next_phase
	phase_changed.emit(int(current_phase))

func _sample_rise_curve(x: float) -> float:
	var clamped_x := clampf(x, 0.0, 1.0)
	if rise_curve == null:
		return clamped_x
	return clampf(rise_curve.sample(clamped_x), 0.0, 1.0)

func _sample_fall_curve(x: float) -> float:
	var clamped_x := clampf(x, 0.0, 1.0)
	if fall_curve == null:
		return clamped_x
	return clampf(fall_curve.sample(clamped_x), 0.0, 1.0)

func _get_initial_jump_velocity() -> float:
	return 2.0 * active_rise_height / maxf(rise_time, 0.001)

func _get_fall_gravity() -> float:
	return 2.0 * active_rise_height / maxf(fall_time * fall_time, 0.001)

func _get_effective_min_rise_height() -> float:
	var safe_max := maxf(active_rise_height, 1.0)
	return clampf(min_rise_height * maxf(jump_height_multiplier, 0.01), 1.0, safe_max - 1.0)

func get_component_data() -> Dictionary:
	return {
		"enabled": enabled,
		"phase": JumpPhase.keys()[current_phase],
		"is_jumping": is_jumping,
		"current_jump_count": current_jump_count,
		"active_rise_height": active_rise_height,
		"jump_height_multiplier": jump_height_multiplier,
		"rise_timer": _rise_timer,
		"fall_timer": _fall_timer,
		"coyote_timer": _coyote_timer,
		"pre_jump_timer": _pre_jump_timer,
		"initial_jump_velocity": _get_initial_jump_velocity(),
		"fall_gravity": _get_fall_gravity(),
		"is_on_floor": character.is_on_floor() if character else false,
	}
