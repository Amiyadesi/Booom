extends Node
class_name BossStateMachine

# 轻量状态机：切换时先 exit 旧状态，再 enter 新状态。
var current_state: BossBaseState

func change_state(new_state: BossBaseState) -> void:
	if current_state != null:
		current_state.exit()
	current_state = new_state
	if current_state != null:
		current_state.enter()

func update(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)

func physics_update(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)
