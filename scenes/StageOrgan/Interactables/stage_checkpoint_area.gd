extends Area2D
class_name StageCheckpointArea

## 当前检查点 ID。LevelModule 会用它记录本检查点被触发了几次。
@export var checkpoint_id: StringName = &"checkpoint"
## 0 表示使用 LevelModule.current_level_id；非 0 时强制写入指定关卡。
@export var level_id: int = 0
## 存档时额外加到玩家当前位置上的偏移；通常保持 Vector2.ZERO。
@export var save_offset: Vector2 = Vector2.ZERO

var trigger_count: int = 0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body is PlayerComponent:
		return

	var checkpoint_position := body.global_position + save_offset
	PlayerModule.instance.position = checkpoint_position

	if LevelModule.instance != null:
		trigger_count = LevelModule.instance.record_checkpoint(_resolve_level_id(), checkpoint_id, checkpoint_position)


func _resolve_level_id() -> int:
	if level_id != 0:
		return level_id
	if LevelModule.instance != null:
		return LevelModule.instance.current_level_id
	return 0
