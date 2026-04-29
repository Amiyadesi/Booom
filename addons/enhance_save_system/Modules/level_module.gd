class_name LevelModule
extends ISaveModule
## 槽位存档模块 — 关卡进度
##
## 存储当前槽位内的关卡解锁、最高分、完成状态等。
## 属于槽位存档（is_global = false），随槽位切换而改变。
##
## 用法：
##   SaveSystem.register_module(LevelModule.new())
##
## 解锁关卡：
##   LevelModule.instance.unlock_level("level_02")
##   SaveSystem.save_slot()
##
## 读取完成状态：
##   if LevelModule.instance.is_completed("level_01"):
##       show_star_rating()

## 单例引用
static var instance: LevelModule

## key = level_id，value = { "unlocked": bool, "completed": bool, "best_score": int, "stars": int, "state": Dictionary }
var _levels: Dictionary = {}

## 当前加载/激活的关卡 ID
var current_level_id:int = 1

func _init() -> void:
	instance = self

# ──────────────────────────────────────────────
# ISaveModule 接口
# ──────────────────────────────────────────────

func get_module_key() -> String: return "level"

func is_global() -> bool: return false

func collect_data() -> Dictionary:
	return {
		"levels":           _levels.duplicate(true),
		"current_level_id": current_level_id,
	}

func apply_data(data: Dictionary) -> void:
	_levels           = (data.get("levels", {}) as Dictionary).duplicate(true)
	current_level_id  = _int_or_default(data.get("current_level_id", 1), 1)

func get_default_data() -> Dictionary:
	return {
		"levels":           {},
		"current_level_id": 1,
	}

func on_new_game() -> void:
	_levels = {}
	current_level_id = 1

# ──────────────────────────────────────────────
# 公开 API
# ──────────────────────────────────────────────

## 解锁关卡
func unlock_level(level_id: String) -> void:
	var entry := _get_or_create(level_id)
	entry["unlocked"] = true
	_levels[level_id] = entry

## 标记关卡完成
func complete_level(level_id: String, score: int = 0, stars: int = 0) -> void:
	var entry := _get_or_create(level_id)
	entry["unlocked"]   = true
	entry["completed"]  = true
	entry["best_score"] = maxi(int(entry.get("best_score", 0)), score)
	entry["stars"]      = maxi(int(entry.get("stars", 0)), stars)
	_levels[level_id]   = entry

## 关卡是否已解锁
func is_unlocked(level_id: String) -> bool:
	return bool(_levels.get(level_id, {}).get("unlocked", false))

## 关卡是否已完成
func is_completed(level_id: String) -> bool:
	return bool(_levels.get(level_id, {}).get("completed", false))

## 获取关卡最高分
func get_best_score(level_id: String) -> int:
	return int(_levels.get(level_id, {}).get("best_score", 0))

## 获取关卡星级
func get_stars(level_id: String) -> int:
	return int(_levels.get(level_id, {}).get("stars", 0))

## 获取所有已解锁关卡 ID
func get_unlocked_levels() -> Array:
	return _levels.keys().filter(func(id): return is_unlocked(id))

## 获取所有已完成关卡 ID
func get_completed_levels() -> Array:
	return _levels.keys().filter(func(id): return is_completed(id))

## 获取完整关卡记录（用于 UI）
func get_level_record(level_id: String) -> Dictionary:
	return _levels.get(level_id, {}).duplicate()


## 记录关卡内检查点刷新，并返回该检查点累计触发次数。
func record_checkpoint(level_id: int, checkpoint_id: StringName, checkpoint_position: Vector2) -> int:
	var level_key := _stage_key(level_id)
	var entry := _get_or_create(level_key)
	var state := _get_entry_state(entry)
	var checkpoint_key := String(checkpoint_id)
	var trigger_counts := (state.get("checkpoint_trigger_counts", {}) as Dictionary).duplicate(true)
	var trigger_count := int(trigger_counts.get(checkpoint_key, 0)) + 1
	trigger_counts[checkpoint_key] = trigger_count

	state["checkpoint_id"] = checkpoint_key
	state["checkpoint_position"] = _vector_to_data(checkpoint_position)
	state["checkpoint_trigger_counts"] = trigger_counts
	entry["state"] = state
	_levels[level_key] = entry
	return trigger_count


func get_checkpoint_trigger_count(level_id: int, checkpoint_id: StringName) -> int:
	var state := get_stage_state(level_id)
	var trigger_counts := state.get("checkpoint_trigger_counts", {}) as Dictionary
	return int(trigger_counts.get(String(checkpoint_id), 0))


func get_stage_checkpoint_position(level_id: int, default_position: Vector2 = Vector2.ZERO) -> Vector2:
	var state := get_stage_state(level_id)
	var position_data = state.get("checkpoint_position", null)
	return _data_to_vector(position_data, default_position)


func has_stage_checkpoint(level_id: int) -> bool:
	return get_stage_state(level_id).has("checkpoint_position")


func set_stage_window_edges(level_id: int, edges: Dictionary) -> void:
	var level_key := _stage_key(level_id)
	var entry := _get_or_create(level_key)
	var state := _get_entry_state(entry)
	state["window_edges"] = _normalize_window_edges(edges)
	entry["state"] = state
	_levels[level_key] = entry


func get_stage_window_edges(level_id: int) -> Dictionary:
	var state := get_stage_state(level_id)
	return _normalize_window_edges(state.get("window_edges", {}) as Dictionary)


func record_stage_window_edge_effect(level_id: int, effect_id: StringName, edges: Dictionary) -> bool:
	if effect_id.is_empty():
		set_stage_window_edges(level_id, _sum_window_edges(get_stage_window_edges(level_id), edges))
		return true

	var level_key := _stage_key(level_id)
	var entry := _get_or_create(level_key)
	var state := _get_entry_state(entry)
	var effects := (state.get("window_edge_effects", {}) as Dictionary).duplicate(true)
	var effect_key := String(effect_id)
	if effects.has(effect_key):
		return false
	effects[effect_key] = _normalize_window_edges(edges)
	state["window_edge_effects"] = effects
	state["window_edges"] = _sum_window_edge_effects(effects)
	entry["state"] = state
	_levels[level_key] = entry
	return true


func has_stage_window_edge_effect(level_id: int, effect_id: StringName) -> bool:
	var effects := get_stage_window_edge_effects(level_id)
	return effects.has(String(effect_id))


func get_stage_window_edge_effects(level_id: int) -> Dictionary:
	var state := get_stage_state(level_id)
	return (state.get("window_edge_effects", {}) as Dictionary).duplicate(true)


func mark_stage_intro_seen(level_id: int) -> void:
	set_stage_flag(level_id, &"intro_seen", true)


func has_seen_stage_intro(level_id: int) -> bool:
	return bool(get_stage_flag(level_id, &"intro_seen", false))


func set_stage_flag(level_id: int, flag: StringName, value: Variant = true) -> void:
	var level_key := _stage_key(level_id)
	var entry := _get_or_create(level_key)
	var state := _get_entry_state(entry)
	var flags := (state.get("flags", {}) as Dictionary).duplicate(true)
	flags[String(flag)] = value
	state["flags"] = flags
	entry["state"] = state
	_levels[level_key] = entry


func get_stage_flag(level_id: int, flag: StringName, default_value: Variant = false) -> Variant:
	var state := get_stage_state(level_id)
	var flags := state.get("flags", {}) as Dictionary
	return flags.get(String(flag), default_value)


func get_stage_state(level_id: int) -> Dictionary:
	var entry := _levels.get(_stage_key(level_id), {}) as Dictionary
	return _get_entry_state(entry)

# ──────────────────────────────────────────────
# 内部辅助
# ──────────────────────────────────────────────

func _get_or_create(level_id: String) -> Dictionary:
	if not _levels.has(level_id):
		_levels[level_id] = {
			"unlocked":   false,
			"completed":  false,
			"best_score": 0,
			"stars":      0,
		}
	return _levels[level_id]


func _stage_key(level_id: int) -> String:
	return str(level_id)


func _get_entry_state(entry: Dictionary) -> Dictionary:
	return (entry.get("state", {}) as Dictionary).duplicate(true)


func _vector_to_data(value: Vector2) -> Dictionary:
	return {"x": value.x, "y": value.y}


func _data_to_vector(data: Variant, default_value: Vector2 = Vector2.ZERO) -> Vector2:
	if data is Vector2:
		return data
	if data is Dictionary:
		return Vector2(float(data.get("x", default_value.x)), float(data.get("y", default_value.y)))
	return default_value


func _normalize_window_edges(edges: Dictionary) -> Dictionary:
	return {
		"left": int(edges.get("left", 0)),
		"top": int(edges.get("top", 0)),
		"right": int(edges.get("right", 0)),
		"bottom": int(edges.get("bottom", 0)),
	}


func _sum_window_edges(left_edges: Dictionary, right_edges: Dictionary) -> Dictionary:
	var left_normalized := _normalize_window_edges(left_edges)
	var right_normalized := _normalize_window_edges(right_edges)
	return {
		"left": int(left_normalized["left"]) + int(right_normalized["left"]),
		"top": int(left_normalized["top"]) + int(right_normalized["top"]),
		"right": int(left_normalized["right"]) + int(right_normalized["right"]),
		"bottom": int(left_normalized["bottom"]) + int(right_normalized["bottom"]),
	}


func _sum_window_edge_effects(effects: Dictionary) -> Dictionary:
	var result := _normalize_window_edges({})
	for edges in effects.values():
		if edges is Dictionary:
			result = _sum_window_edges(result, edges)
	return result


func _int_or_default(value: Variant, default_value: int) -> int:
	if value is String and value.is_empty():
		return default_value
	return int(value)
