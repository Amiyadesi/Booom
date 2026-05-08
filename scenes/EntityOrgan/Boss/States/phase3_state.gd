extends BossPhaseState
class_name Phase3State

# 三阶段总控：追逐 / 相机抢夺仍交给子状态机，额外负责召唤护卫多边形。
# 护卫最多 3 个，会排在 Boss 左侧，和横向追逐的玩家/Boss 站位保持一致。
var _minions: Array[Node2D] = []
var _summon_timer: float = 0.0

func enter() -> void:
	# 三阶段从逃跑状态开始；逃跑状态内部会负责首次抢相机和开墙信号。
	var escape_state = load("res://scenes/EntityOrgan/Boss/States/Phase3/phase3_escape_state.gd").new(boss, sub_machine)
	sub_machine.change_state(escape_state)
	_summon_timer = 1.2


func exit() -> void:
	super.exit()
	clear_minions_for_boss_death()


func clear_minions_for_boss_death() -> void:
	for minion in _minions:
		if is_instance_valid(minion):
			if minion.has_method("destroy_from_boss_death"):
				minion.call("destroy_from_boss_death")
			else:
				minion.queue_free()
	_minions.clear()


func physics_update(delta: float) -> void:
	# polygon_boss.gd 每帧调用的是 physics_update，所以护卫召唤也必须放在这里。
	super.physics_update(delta)
	_update_minion_logic(delta)


func _update_minion_logic(delta: float) -> void:
	if bool(boss.get("_defeated")):
		return

	_cleanup_minions()
	_update_minion_slots()

	var max_minions := int(boss.get("phase3_max_minions"))
	if max_minions <= 0 or _minions.size() >= max_minions:
		return

	_summon_timer -= delta
	if _summon_timer <= 0.0:
		_summon_minion()
		var min_seconds := float(boss.get("phase3_minion_summon_min_seconds"))
		var max_seconds := float(boss.get("phase3_minion_summon_max_seconds"))
		_summon_timer = randf_range(min_seconds, maxf(min_seconds, max_seconds))


func _cleanup_minions() -> void:
	for i in range(_minions.size() - 1, -1, -1):
		if not is_instance_valid(_minions[i]) or _minions[i].is_queued_for_deletion():
			_minions.remove_at(i)


func _update_minion_slots() -> void:
	for i in range(_minions.size()):
		var minion := _minions[i]
		if is_instance_valid(minion) and minion.has_method("set_guard_slot"):
			minion.call("set_guard_slot", i, _minions.size())


func _summon_minion() -> void:
	var minion_scene := boss.get("phase3_minion_scene") as PackedScene
	if minion_scene == null:
		minion_scene = load("res://scenes/EntityOrgan/Boss/boss_minion.tscn") as PackedScene
	if minion_scene == null or boss.get_parent() == null:
		return

	var minion := minion_scene.instantiate() as Node2D
	if minion == null:
		return
	boss.get_parent().add_child(minion)

	var player := boss.get("_player") as Node2D

	minion.global_position = boss.global_position + Vector2(-175.0, 0.0)
	if minion.has_method("set_guard_layout_left_of_boss"):
		minion.call("set_guard_layout_left_of_boss", true)
	if minion.has_method("setup_guard"):
		minion.call("setup_guard", boss, player, _minions.size(), maxi(1, _minions.size() + 1))
	if minion.has_signal("minion_destroyed"):
		minion.connect("minion_destroyed", Callable(self, "_on_minion_destroyed"))
	_minions.append(minion)
	_update_minion_slots()


func _on_minion_destroyed(minion: Node2D) -> void:
	_minions.erase(minion)
	_update_minion_slots()


func reset_minions_for_chase_loop() -> void:
	_cleanup_minions()
	_update_minion_slots()
	for i in range(_minions.size()):
		var minion := _minions[i]
		if not is_instance_valid(minion):
			continue
		if minion.has_method("set_guard_layout_left_of_boss"):
			minion.call("set_guard_layout_left_of_boss", true)
		if minion.has_method("set_guard_slot"):
			minion.call("set_guard_slot", i, _minions.size())
		if minion.has_method("force_guard_position"):
			minion.call("force_guard_position")
