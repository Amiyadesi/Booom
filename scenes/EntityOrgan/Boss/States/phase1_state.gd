extends BossPhaseState
class_name Phase1State

func enter() -> void:
	# 一阶段从巡逻状态开始；攻击由巡逻状态检测冷却后切到对应攻击状态。
	var move_state = load("res://scenes/EntityOrgan/Boss/States/Phase1/phase1_move_state.gd").new(boss, sub_machine)
	sub_machine.change_state(move_state)
