extends BossBaseState

func physics_update(delta: float) -> void:
	# 卡住态仍调用原本三阶段 motion helper；它会累计卡住时间并在超时后触发冲击波解锁。
	boss.call("_update_phase_3_escape_motion", delta, 0.0)

	if not bool(boss.get("_phase3_stuck")):
		machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase3/phase3_escape_state.gd").new(boss, machine))
