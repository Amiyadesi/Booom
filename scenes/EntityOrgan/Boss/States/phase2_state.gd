extends BossPhaseState
class_name Phase2State

func enter() -> void:
	# 二阶段从休息 / 走位状态开始，之后循环进入预瞄、冲刺、恢复。
	var rest_state = load("res://scenes/EntityOrgan/Boss/States/Phase2/phase2_rest_state.gd").new(boss, sub_machine)
	sub_machine.change_state(rest_state)
