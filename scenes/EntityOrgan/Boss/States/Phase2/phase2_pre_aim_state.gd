extends BossBaseState

func enter() -> void:
	# 进入预瞄时，复用旧 helper 初始化方向、计时器和流线型外观。
	boss.call("_begin_phase_2_dash")

func physics_update(delta: float) -> void:
	# 预瞄期间持续瞄准玩家，并按旧逻辑发射准备弹幕。
	boss.call("_update_dash_pre_aim", delta)

	var timer := float(boss.get("_dash_timer")) - delta
	boss.set("_dash_timer", timer)
	
	# 准备冲刺时沿“视口环绕路径”继续滑行，但速度按 smoothstep 逐渐降低，最后近乎停住。
	var speed_scale := float(boss.call("_get_dash_pre_aim_move_scale"))
	var speed := float(boss.get("phase_2_speed")) * float(boss.call("_get_phase_speed_multiplier")) * speed_scale

	boss.call("_update_phase_2_target", delta)
	boss.call("_move_toward", boss.get("_phase_2_target"), speed, delta)

	if timer <= 0.0:
		machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase2/phase2_move_state.gd").new(boss, machine))
