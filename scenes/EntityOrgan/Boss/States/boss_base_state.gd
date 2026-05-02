extends Node
class_name BossBaseState

# 所有 Boss 状态的基类。
# boss 指向 PolygonBoss，本状态只负责调度，不直接保存玩法数据。
var boss: Node2D
var machine: BossStateMachine

func _init(p_boss: Node2D, p_machine: BossStateMachine) -> void:
	boss = p_boss
	machine = p_machine

func enter() -> void:
	pass

func exit() -> void:
	pass

func update(_delta: float) -> void:
	pass

func physics_update(_delta: float) -> void:
	pass
