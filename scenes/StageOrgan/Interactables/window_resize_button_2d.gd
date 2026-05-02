extends MechanismButton2D
class_name WindowResizeButton2D

enum EffectMode {
	PERMANENT,
	ACTIVE,
}

## 选择窗口效果：永久保存，或在父类 activation_mode 的激活期间临时生效。
@export var effect_mode: EffectMode = EffectMode.PERMANENT
## 永久效果 ID。留空时用节点路径；同一关卡内同一个 ID 只会保存一次。
@export var effect_id: StringName = &""
## 左边界变化量。正数向左扩展窗口，负数从左侧缩小窗口。
@export var left_delta: int = 0
## 上边界变化量。正数向上扩展窗口，负数从上侧缩小窗口。
@export var top_delta: int = 0
## 右边界变化量。正数向右扩展窗口，负数从右侧缩小窗口。
@export var right_delta: int = 0
## 下边界变化量。正数向下扩展窗口，负数从下侧缩小窗口。
@export var bottom_delta: int = 0

var _temporary_token: int = 0


func _ready() -> void:
	if effect_mode == EffectMode.ACTIVE and activation_mode == ActivationMode.TRIGGER_ONLY:
		activation_mode = ActivationMode.WHILE_PRESSED
	super._ready()
	triggered.connect(_on_triggered)
	activation_started.connect(_on_activation_started)
	activation_ended.connect(_on_activation_ended)


func _on_triggered(_button: MechanismButton2D, _trigger_count: int) -> void:
	var manager := _resolve_manager()
	if manager == null:
		return
	match effect_mode:
		EffectMode.PERMANENT:
			manager.apply_permanent_edges(_edge_deltas(), _resolve_effect_id())
		_:
			pass


func _on_activation_started(_button: MechanismButton2D, _trigger_count: int) -> void:
	if effect_mode != EffectMode.ACTIVE or _temporary_token != 0:
		return
	var manager := _resolve_manager()
	if manager == null:
		return
	_temporary_token = manager.begin_temporary_edges(_edge_deltas(), get_instance_id())


func _on_activation_ended(_button: MechanismButton2D) -> void:
	if effect_mode != EffectMode.ACTIVE or _temporary_token == 0:
		return
	var manager := _resolve_manager()
	if manager != null:
		manager.end_temporary_edges(_temporary_token)
	_temporary_token = 0


func _edge_deltas() -> Dictionary:
	return {
		"left": left_delta,
		"top": top_delta,
		"right": right_delta,
		"bottom": bottom_delta,
	}


func _resolve_effect_id() -> StringName:
	if not effect_id.is_empty():
		return effect_id
	return StringName(str(get_path()))


func _resolve_manager() -> WindowBoundsManager:
	if get_tree() == null:
		return null
	return get_tree().get_first_node_in_group(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager
