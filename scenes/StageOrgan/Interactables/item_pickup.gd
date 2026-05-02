extends Area2D

@export var item_id: String = "rusty_knife"
@export var dialogue_title: String = "find_knife"
@export var show_image:Sprite2D

var _in_range: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _input(event: InputEvent) -> void:
	if _in_range and event.is_action_pressed("interact"):
		_collect()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body is PlayerComponent:
		_in_range = true
		show_image.show()

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") or body is PlayerComponent:
		_in_range = false
		show_image.hide()

func _collect() -> void:
	var tree := get_tree()
	if tree == null: return
	var current_scene = tree.current_scene
	var current_stage = current_scene.get("current_stage")
	
	if current_stage != null and current_stage.has_signal("dialogue_requested"):
		current_stage.dialogue_requested.emit(current_stage.dialogue_resource, dialogue_title)
	
	queue_free()
