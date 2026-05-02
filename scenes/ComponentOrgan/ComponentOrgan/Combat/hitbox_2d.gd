extends Area2D
class_name Hitbox2D

signal hit_landed(hurtbox: Area2D)

## 命中后传给受击者的伤害值；玩家目前一击死亡，所以保持 1 即可。
@export var damage: int = 1
## true 时命中一次后关闭 monitoring，适合一次性攻击帧。
@export var one_shot: bool = false
## true 时此攻击为秒杀陷阱（无视血量/观测值）。
@export var is_lethal: bool = false


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area2D) -> void:
	if not area.has_method("receive_hit"):
		return

	if area.call("receive_hit", self):
		hit_landed.emit(area)
		if one_shot:
			set_deferred("monitoring", false)
