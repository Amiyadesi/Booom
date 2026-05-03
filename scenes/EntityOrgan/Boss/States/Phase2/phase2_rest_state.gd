extends BossBaseState

func enter() -> void:
	# 休息态等价于旧版 DASH_NONE。
	boss.set("_dash_state", 0) # DASH_NONE
	boss.set("_shape_mode", 0) # SHAPE_NORMAL
	boss.call("_hide_dash_warning_line")
	# 初次进入二阶段时外层会给一个很短的 0.25s 起手延迟；
	# 从一套连冲结束进入休息时，recover_state 会设置完整休息时间。
	if float(boss.get("_dash_rest_timer")) <= 0.0:
		if boss.has_method("_next_phase_2_dash_rest_seconds"):
			boss.set("_dash_rest_timer", boss.call("_next_phase_2_dash_rest_seconds"))
		else:
			boss.set("_dash_rest_timer", boss.get("phase_2_dash_rest_seconds"))

func physics_update(delta: float) -> void:
	# 休息期间保留二阶段原本左右走位逻辑。
	boss.call("_update_phase_2_target", delta)
	boss.call("_move_toward", boss.get("_phase_2_target"), float(boss.get("phase_2_speed")) * float(boss.call("_get_phase_speed_multiplier")), delta)

	var rest_timer := float(boss.get("_dash_rest_timer")) - delta
	boss.set("_dash_rest_timer", rest_timer)

	if rest_timer <= 0.0:
		boss.set("_dash_combo_remaining", maxi(1, int(boss.get("phase_2_dash_combo_count"))))
		machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase2/phase2_pre_aim_state.gd").new(boss, machine))
