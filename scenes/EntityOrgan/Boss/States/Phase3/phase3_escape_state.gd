extends BossBaseState

func enter() -> void:
	# 第一次进入三阶段时发出抢相机 / 开墙 / 逃跑信号。
	if not bool(boss.get("_phase3_started")):
		boss.call("_begin_phase3_escape")

func physics_update(delta: float) -> void:
	# 逃跑速度会受激光前摇 / 发射状态影响，保持旧版节奏。
	boss.call("_update_phase_3_escape_motion", delta, boss.call("_get_laser_attack_move_scale"))
	boss.call("_update_attack_state", delta)

	if bool(boss.get("_phase3_stuck")):
		machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase3/phase3_stuck_state.gd").new(boss, machine))
