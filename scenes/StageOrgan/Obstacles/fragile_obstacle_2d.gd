extends StaticBody2D
class_name FragileObstacle2D

signal destroyed

## 破坏此障碍物所需的物品 ID。留空表示不需要物品即可破坏。
@export var required_item_id: StringName = &""
## 如果缺少物品，尝试破坏时触发的对话标题。
@export var fail_dialogue_title: String = "obstacle_fail"
## 破坏时生成的粒子效果或碎片场景。
@export var debris_scene: PackedScene
## 破坏时的音效名（SoundManager）。
@export var destroy_sound: String = ""

@onready var hurtbox: Area2D = _resolve_hurtbox()

func _ready() -> void:
	if hurtbox:
		hurtbox.area_entered.connect(_on_area_entered)


func _resolve_hurtbox() -> Area2D:
	var authored_hurtbox := get_node_or_null("Hurtbox") as Area2D
	if authored_hurtbox != null:
		return authored_hurtbox
	return get_node_or_null("Hurtbox2D") as Area2D


func _on_area_entered(area: Area2D) -> void:
	# 检查是否是玩家的攻击判定
	if area.is_in_group("player_attack") or area.name == "AttackBox":
		attempt_destroy()


func attempt_destroy() -> void:
	if not required_item_id.is_empty():
		if not PlayerModule.instance.has_item(str(required_item_id)):
			_trigger_fail_dialogue()
			return
	
	_perform_destroy()


func _trigger_fail_dialogue() -> void:
	var tree := get_tree()
	if tree == null: return
	var current_stage = tree.current_scene.get("current_stage")
	if current_stage != null and current_stage.has_signal("dialogue_requested"):
		current_stage.dialogue_requested.emit(current_stage.dialogue_resource, fail_dialogue_title)


func _perform_destroy() -> void:
	if !destroy_sound.is_empty():
		# 假设 SoundManager 已作为 Autoload 存在
		if get_tree().root.has_node("SoundManager"):
			get_tree().root.get_node("SoundManager").call("play_sound", destroy_sound)
	
	if debris_scene:
		var debris = debris_scene.instantiate()
		get_parent().add_child(debris)
		if debris is Node2D:
			debris.global_position = global_position
	
	destroyed.emit()
	queue_free()
