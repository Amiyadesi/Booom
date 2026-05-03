extends Sprite2D
class_name EyeVisual2D

## 眼睛视觉组件 - 配合 eyes.gdshader 使用
##
## 1. 监听 EyeObservedState 的 visual_update_requested 信号来切换睁眼闭眼。
## 2. 每一帧计算瞳孔位置，使其看向玩家。

@export var eye_state_path: NodePath
@export var max_pupil_offset: float = 0.18
@export var open_amount_open: float = 0.48
@export var open_amount_closed: float = 0.0
@export var lerp_speed: float = 8.0

var _eye_state: Node
var _player: Node2D
var _current_pupil_pos: Vector2 = Vector2(0.5, 0.5)

func _ready() -> void:
	# 材质独立化，防止所有眼睛共享同一个 Shader 状态
	if material != null:
		material = material.duplicate()
		
	_eye_state = get_node_or_null(eye_state_path)
	if _eye_state and _eye_state.has_signal("visual_update_requested"):
		_eye_state.connect("visual_update_requested", _on_visual_update_requested)
		# 初始化状态
		var observed := bool(_eye_state.call("is_observed")) if _eye_state.has_method("is_observed") else false
		var stasis := bool(_eye_state.call("is_in_stasis")) if _eye_state.has_method("is_in_stasis") else false
		_on_visual_update_requested(not observed or stasis)
	
	_player = get_tree().get_first_node_in_group("player")


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null: return
	
	# 计算相对于眼睛中心的玩家方向
	var to_player = _player.global_position - global_position
	var dir = to_player.normalized()
	
	# 瞳孔位置映射。0.5 是中心。
	var target_pupil_pos = Vector2(0.5, 0.5) + dir * max_pupil_offset
	
	# 平滑移动瞳孔
	_current_pupil_pos = _current_pupil_pos.lerp(target_pupil_pos, delta * lerp_speed)
	
	if material is ShaderMaterial:
		material.set_shader_parameter("pupil_position", _current_pupil_pos)


func _on_visual_update_requested(eye_open: bool) -> void:
	var target_open = open_amount_open if eye_open else open_amount_closed
	
	if material is ShaderMaterial:
		var tween = create_tween()
		# 睁眼闭眼的过渡动画
		tween.tween_property(material, "shader_parameter/open_amount", target_open, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		
		# 辅助颜色反馈
		if eye_open:
			tween.parallel().tween_property(self, "modulate", Color.WHITE, 0.2)
		else:
			tween.parallel().tween_property(self, "modulate", Color(0.6, 0.6, 0.7, 1.0), 0.2)
