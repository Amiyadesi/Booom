extends BossBaseState

func enter() -> void:
	boss.call("_finish_dash_move")
	
	# 结束冲刺，关闭本体伤害
	if boss.has_method("set_contact_damage_enabled"):
		boss.call("set_contact_damage_enabled", false)

func physics_update(delta: float) -> void:
	var timer = boss.get("_dash_timer") - delta
	boss.set("_dash_timer", timer)
	
	if timer <= 0.0:
		var remaining = boss.get("_dash_combo_remaining") - 1
		boss.set("_dash_combo_remaining", remaining)
		if remaining > 0:
			machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase2/phase2_pre_aim_state.gd").new(boss, machine))
		else:
			# 状态机版本以前没有在连击结束后重新设置休息计时，
			# 导致 rest_state 一进入就因为旧的负计时立即再次冲刺。
			if boss.has_method("_next_phase_2_dash_rest_seconds"):
				boss.set("_dash_rest_timer", boss.call("_next_phase_2_dash_rest_seconds"))
			else:
				boss.set("_dash_rest_timer", boss.get("phase_2_dash_rest_seconds"))
			machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase2/phase2_rest_state.gd").new(boss, machine))
