extends BossPhaseState

var _tell_timer := 0.0


func enter() -> void:
	print("FinalBoss: Entering Phase UI Deception")
	_tell_timer = 0.0
	if boss.has_method("perform_ui_deception"):
		boss.call("perform_ui_deception")

func physics_update(delta: float) -> void:
	super(delta)
	_tell_timer -= delta
	if _tell_timer <= 0.0 and boss.has_method("perform_ui_deception"):
		boss.call("perform_ui_deception")
		_tell_timer = float(boss.get("ui_deception_interval"))
	if boss.current_health < boss.max_health * 0.5:
		var next_phase = load("res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_window.gd").new(boss, machine)
		machine.change_state(next_phase)
