extends BossBaseState

func physics_update(delta: float) -> void:
	# 一阶段普通巡逻移动。
	boss.call("_update_phase_1_motion_logic", delta)

	# 保留原本攻击状态机的冷却和出招顺序，只在这里根据结果切换子状态。
	boss.call("_update_attack_state", delta)

	match int(boss.get("_attack_mode")):
		1, 2: # ATTACK_SCAN_WARNING / ATTACK_SCAN_HOLD
			machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase1/phase1_laser_state.gd").new(boss, machine))
		3: # ATTACK_PROJECTILE_BURST
			machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase1/phase1_projectile_state.gd").new(boss, machine))
