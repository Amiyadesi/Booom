extends BossBaseState

func enter() -> void:
	# 正常流程中，MoveState 已经调用 _start_next_attack() 开始弹幕预警。
	# 这个兜底用于调试时直接切进本状态。
	if int(boss.get("_attack_mode")) == 0: # ATTACK_NONE
		boss.call("_begin_projectile_warning")

func physics_update(delta: float) -> void:
	# 弹幕准备期间 Boss 继续按一阶段规则移动。
	boss.call("_update_phase_1_motion_logic", delta)
	boss.call("_update_attack_state", delta)

	if int(boss.get("_attack_mode")) == 0: # ATTACK_NONE
		machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase1/phase1_move_state.gd").new(boss, machine))
