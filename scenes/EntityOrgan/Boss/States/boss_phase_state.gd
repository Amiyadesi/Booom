extends BossBaseState
class_name BossPhaseState

# 大阶段状态：内部再套一层子状态机，用来管理本阶段的移动 / 攻击 / 冲刺。
var sub_machine: BossStateMachine

func _init(p_boss: Node2D, p_machine: BossStateMachine) -> void:
	super(p_boss, p_machine)
	sub_machine = BossStateMachine.new()

func enter() -> void:
	# 子类在 enter() 里设置自己的初始子状态。
	pass

func exit() -> void:
	if sub_machine.current_state != null:
		sub_machine.current_state.exit()
		sub_machine.current_state = null

func update(delta: float) -> void:
	sub_machine.update(delta)

func physics_update(delta: float) -> void:
	sub_machine.physics_update(delta)
