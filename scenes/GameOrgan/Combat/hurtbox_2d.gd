extends Area2D
class_name Hurtbox2D

signal hit_received(hitbox: Area2D)

## 留空时把命中转发给 owner；需要转发给别的节点时再指定。
@export var receiver_path: NodePath


func receive_hit(hitbox: Area2D) -> bool:
	hit_received.emit(hitbox)
	var receiver := owner if receiver_path.is_empty() else get_node(receiver_path)
	if receiver != null and receiver.has_method("receive_hit"):
		receiver.call("receive_hit", hitbox)
	return true
