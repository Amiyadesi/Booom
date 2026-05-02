extends StaticBody2D
class_name EyeTeleportPlatform

@export var teleport_point_id: StringName = &"":
	set(value):
		teleport_point_id = value
		_sync_observed_state()
## 随平台一起传送的节点列表（如：小刀道具）。
@export var carried_node_paths: Array[NodePath] = []


@onready var observed_state: EyeObservedState = %EyeObservedState
@onready var visual: Polygon2D = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _is_teleporting: bool = false
var _base_scale: Vector2 = Vector2.ONE


func _ready() -> void:
	_base_scale = scale
	# 设置碰撞层：保留原有层（如 1:世界），额外增加第 7 层 (64) 用于挡激光
	collision_layer = collision_layer | 64
	
	_sync_observed_state()
	(visual.material as ShaderMaterial).set_shader_parameter("seed", randi_range(0,100))


## 供 EyeObservedState 调用的跳变动画
func play_teleport_animation(is_appearing: bool) -> void:
	_is_teleporting = true
	var tween = create_tween()
	tween.set_parallel(true)
	
	# 获取所有携带物节点
	var carried_nodes = _get_carried_nodes()
	
	if is_appearing:
		# 出现动画：Y 轴从小恢复到 base_scale.y
		scale.y = 0.0
		modulate.a = 0.0
		tween.tween_property(self, "scale:y", _base_scale.y, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "modulate:a", 1.0, 0.1)
		
		# 携带物同步恢复
		for node in carried_nodes:
			node.scale.y = 0.0
			tween.tween_property(node, "scale:y", node.get_meta("base_scale_y", 1.0), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		# 消失动画：Y 轴压扁到 0
		tween.tween_property(self, "scale:y", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(self, "modulate:a", 0.0, 0.1)
		
		# 携带物同步压扁
		for node in carried_nodes:
			# 保存携带物的原始 Y 缩放以便恢复
			node.set_meta("base_scale_y", node.scale.y)
			tween.tween_property(node, "scale:y", 0.0, 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	
	await tween.finished
	_is_teleporting = false


func _get_carried_nodes() -> Array[Node2D]:
	var nodes: Array[Node2D] = []
	for path in carried_node_paths:
		var node = get_node_or_null(path)
		if node is Node2D:
			nodes.append(node)
	return nodes


func _sync_observed_state() -> void:
	if observed_state == null:
		return
	observed_state.teleport_point_id = teleport_point_id
	observed_state.carried_node_paths = carried_node_paths
