extends MechanismButton2D
class_name WindowResizeButton2D

enum EffectMode {
	PERMANENT,
	WHILE_PRESSED,
	TIMED,
}

## 选择窗口效果：永久保存、踩住生效、或触发后持续一段时间。
@export var effect_mode: EffectMode = EffectMode.PERMANENT
## 永久效果 ID。留空时用节点路径；同一关卡内同一个 ID 只会保存一次。
@export var effect_id: StringName = &""
## 可手动指定 WindowBoundsManager；留空时从 window_bounds_manager group 查找。
@export var manager_path: NodePath
## 左边界变化量。正数向左扩展窗口，负数从左侧缩小窗口。
@export var left_delta: int = 0
## 上边界变化量。正数向上扩展窗口，负数从上侧缩小窗口。
@export var top_delta: int = 0
## 右边界变化量。正数向右扩展窗口，负数从右侧缩小窗口。
@export var right_delta: int = 0
## 下边界变化量。正数向下扩展窗口，负数从下侧缩小窗口。
@export var bottom_delta: int = 0
## TIMED 模式持续时间。
@export_range(0.0, 30.0, 0.05, "suffix:s") var timed_seconds: float = 1.5

var _temporary_token: int = 0


func _ready() -> void:
	super._ready()
	if not triggered.is_connected(_on_triggered):
		triggered.connect(_on_triggered)
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	if not released.is_connected(_on_released):
		released.connect(_on_released)


func _on_triggered(_button: MechanismButton2D, _trigger_count: int) -> void:
	var manager := _resolve_manager()
	if manager == null:
		return
	match effect_mode:
		EffectMode.PERMANENT:
			manager.apply_permanent_edges(_edge_deltas(), _resolve_effect_id())
		EffectMode.TIMED:
			manager.apply_timed_edges(_edge_deltas(), timed_seconds)
		_:
			pass


func _on_pressed(_button: MechanismButton2D) -> void:
	if effect_mode != EffectMode.WHILE_PRESSED or _temporary_token != 0:
		return
	var manager := _resolve_manager()
	if manager == null:
		return
	_temporary_token = manager.begin_temporary_edges(_edge_deltas(), get_instance_id())


func _on_released(_button: MechanismButton2D) -> void:
	if effect_mode != EffectMode.WHILE_PRESSED or _temporary_token == 0:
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
	if not manager_path.is_empty():
		return get_node_or_null(manager_path) as WindowBoundsManager
	if get_tree() == null:
		return null
	return get_tree().get_first_node_in_group(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager
