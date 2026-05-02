extends BossPhaseState

var _attack_timer := 0.0
var _attack_index := 0


func enter() -> void:
	print("FinalBoss: Entering Phase Window Crush")
	_attack_timer = 0.0
	_attack_index = 0
	if boss.has_method("perform_window_crush"):
		boss.call("perform_window_crush")

func physics_update(delta: float) -> void:
	super(delta)
	_attack_timer -= delta
	if _attack_timer > 0.0:
		return
	if _attack_index % 2 == 0:
		if boss.has_method("perform_window_crush"):
			boss.call("perform_window_crush")
	else:
		if boss.has_method("perform_window_shift"):
			boss.call("perform_window_shift")
	_attack_index += 1
	_attack_timer = float(boss.get("window_attack_interval"))
