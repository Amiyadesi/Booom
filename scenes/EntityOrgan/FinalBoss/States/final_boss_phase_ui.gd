extends BossPhaseState

func enter() -> void:
	print("FinalBoss: Entering Phase UI Deception")
	# 设置子状态机初始状态
	# var idle = load("res://scenes/EntityOrgan/FinalBoss/States/final_boss_ui_idle.gd").new(boss, sub_machine)
	# sub_machine.change_state(idle)

func physics_update(delta: float) -> void:
	super(delta)
	# 检查阶段转换逻辑
	if boss.current_health < boss.max_health * 0.5:
		var next_phase = load("res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_window.gd").new(boss, machine)
		machine.change_state(next_phase)
