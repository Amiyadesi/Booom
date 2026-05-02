extends Node2D
class_name FinalBoss

## 最终 Boss - 核心机制：窗口操纵者 + 第四面墙破坏者
##
## 职责：
## - 控制真实 OS 窗口的尺寸与位置 (通过 WindowBoundsManager)
## - 制造虚假的系统反馈（假报错、假 UI）
## - 引导玩家利用“观测”机制识破伪装

signal health_changed(current: int, max: int)
signal phase_changed(phase: String)

@export var max_health: int = 200
var current_health: int
var state_machine: BossStateMachine

func _ready() -> void:
	current_health = max_health
	state_machine = BossStateMachine.new()
	add_child(state_machine)
	
	# 初始状态：UI 欺骗阶段
	var initial_phase = load("res://scenes/EntityOrgan/FinalBoss/States/final_boss_phase_ui.gd").new(self, state_machine)
	state_machine.change_state(initial_phase)
	
	health_changed.emit(current_health, max_health)

func _physics_process(delta: float) -> void:
	state_machine.physics_update(delta)

func _process(delta: float) -> void:
	state_machine.update(delta)

## 制造假报错弹窗（示例能力）
func spawn_fake_error(message: String, pos: Vector2) -> void:
	# TODO: 实例化一个看起来像 Windows/Godot 报错的 UI
	print("FinalBoss: Spawning fake error: ", message, " at ", pos)

## 强行偏移窗口（示例能力）
func shift_window(offset: Vector2i, duration: float) -> void:
	var manager = get_tree().get_first_node_in_group("window_bounds_manager")
	if manager:
		# 这里需要 WindowBoundsManager 支持相对偏移或直接目标设置
		print("FinalBoss: Shifting window by ", offset)
