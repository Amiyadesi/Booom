extends BossBaseState

func enter() -> void:
	boss.set("_dash_state", 2) # DASH_MOVE
	boss.set("_dash_timer", boss.get("dash_seconds"))
	boss.set("_dash_elapsed", 0.0)
	var is_outside := bool(boss.call("_is_position_outside_viewport", boss.global_position, 0.0))
	boss.set("_dash_started_outside", is_outside)
	boss.set("_dash_has_entered_viewport", not is_outside)
	var dash_direction: Vector2 = boss.get("_dash_direction")
	var dash_speed := float(boss.get("dash_speed")) * float(boss.call("_get_phase_speed_multiplier"))
	boss.set("_dash_velocity", dash_direction * dash_speed)
	boss.call("_hide_dash_warning_line")
	
	# 开启本体碰撞伤害。
	if boss.has_method("set_contact_damage_enabled"):
		boss.call("set_contact_damage_enabled", true)


func physics_update(delta: float) -> void:
	var elapsed := float(boss.get("_dash_elapsed")) + delta
	boss.set("_dash_elapsed", elapsed)
	var dash_velocity: Vector2 = boss.get("_dash_velocity")
	boss.global_position += dash_velocity * delta
	
	if not bool(boss.call("_is_position_outside_viewport", boss.global_position, 0.0)):
		boss.set("_dash_has_entered_viewport", true)
	
	var timer := float(boss.get("_dash_timer")) - delta
	boss.set("_dash_timer", timer)
	
	var can_finish := elapsed >= float(boss.get("dash_min_seconds"))
	if bool(boss.get("_dash_started_outside")) and not bool(boss.get("_dash_has_entered_viewport")):
		can_finish = false
	
	if (can_finish and bool(boss.call("_is_position_outside_viewport", boss.global_position, boss.get("dash_outside_viewport_margin")))) or timer <= 0.0:
		machine.change_state(load("res://scenes/EntityOrgan/Boss/States/Phase2/phase2_recover_state.gd").new(boss, machine))
