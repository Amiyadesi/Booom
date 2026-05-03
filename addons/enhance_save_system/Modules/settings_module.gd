class_name SettingsModule
extends ISaveModule
## 全局存档模块 — 游戏设置
##
## 负责存储所有与设备/账号绑定的设置，
## 属于全局存档（is_global = true），不随槽位切换而改变。
##
## 用法：
##   SaveSystem.register_module(SettingsModule.new())
##
## 读取设置：
##   var vol = SettingsModule.instance.get_value("master_volume", 0.8)
##
## 修改设置：
##   SettingsModule.instance.set_value("master_volume", 0.5)
##   SaveSystem.save_global()   # 立即落盘

signal settings_changed(key: String, value: Variant)

## 单例引用（注册后自动赋值）
static var instance: SettingsModule

# ──────────────────────────────────────────────
# 默认值（新游戏 / 重置用）
# ──────────────────────────────────────────────
const DEFAULTS := {
	"master_volume"  : 0.8,
	"music_volume"   : 0.8,
	"sfx_volume"     : 0.8,
	"ambient_volume" : 0.8,
	"screen_shake"   : 0.5,
	"vsync_enabled"  : true,
	"controls_help_seen": false,
}

var _values: Dictionary = {}
var _save_request_serial: int = 0

func _init() -> void:
	_values = DEFAULTS.duplicate(true)
	instance = self
	var save_system := _get_save_system()
	if save_system != null and save_system.has_signal("global_loaded"):
		save_system.global_loaded.connect(_on_global_loaded)

# ──────────────────────────────────────────────
# ISaveModule 接口
# ──────────────────────────────────────────────

func get_module_key() -> String: return "settings"

func is_global() -> bool: return true

func collect_data() -> Dictionary:
	return _values.duplicate(true)

func apply_data(data: Dictionary) -> void:
	_values = DEFAULTS.duplicate(true)
	for key in data:
		_values[key] = data[key]
	_migrate_legacy_settings(data)
	_normalize_values()

func get_default_data() -> Dictionary:
	return DEFAULTS.duplicate(true)

func on_new_game() -> void:
	_values = DEFAULTS.duplicate(true)
	apply_all()


func on_win_closed() -> void:
	var save_system := _get_save_system()
	if save_system != null and save_system.has_method("save_global"):
		save_system.call("save_global")

# ──────────────────────────────────────────────
# 公开 API
# ──────────────────────────────────────────────

func get_value(key: String, fallback: Variant = null) -> Variant:
	return _values.get(key, fallback if fallback != null else DEFAULTS.get(key))

func set_value(key: String, value: Variant) -> void:
	if _values.get(key) == value:
		return
	_values[key] = value
	_normalize_values()
	apply_setting(key, _values[key])
	settings_changed.emit(key, _values[key])
	_queue_save()

func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate(true)
	apply_all()
	_queue_save()

func get_all() -> Dictionary:
	return _values.duplicate(true)


func apply_all() -> void:
	_normalize_values()
	for key in DEFAULTS.keys():
		apply_setting(key, _values.get(key, DEFAULTS[key]))


func apply_setting(key: String, value: Variant) -> void:
	match key:
		"language":
			_apply_language(str(value))
		"master_volume":
			_apply_master_volume(float(value))
		"music_volume":
			_apply_music_volume(float(value))
		"sfx_volume":
			_apply_sfx_volume(float(value))
		"ambient_volume":
			_apply_ambient_volume(float(value))
		"vsync_enabled":
			_apply_vsync(_is_truthy(value))



func _on_global_loaded(_ok: bool) -> void:
	apply_all()


func _migrate_legacy_settings(data: Dictionary) -> void:
	if data.has("fullscreen") and not data.has("display_mode"):
		_values["display_mode"] = "fullscreen" if _is_truthy(data.get("fullscreen", false)) else "windowed"
	if str(data.get("display_mode", "")) == "borderless":
		_values["display_mode"] = "windowed"
		_values["borderless_enabled"] = true
	_values.erase("fullscreen")
	_values.erase("timezone_offset_minutes")


func _normalize_values() -> void:
	_values["master_volume"] = clampf(float(_values.get("master_volume", DEFAULTS["master_volume"])), 0.0, 1.0)
	_values["music_volume"] = clampf(float(_values.get("music_volume", DEFAULTS["music_volume"])), 0.0, 1.0)
	_values["sfx_volume"] = clampf(float(_values.get("sfx_volume", DEFAULTS["sfx_volume"])), 0.0, 1.0)
	_values["ambient_volume"] = clampf(float(_values.get("ambient_volume", DEFAULTS["ambient_volume"])), 0.0, 1.0)
	_values["screen_shake"] = clampf(float(_values.get("screen_shake", DEFAULTS["screen_shake"])), 0.0, 1.0)
	_values["vsync_enabled"] = _is_truthy(_values.get("vsync_enabled", DEFAULTS["vsync_enabled"]))





func _apply_language(language_code: String) -> void:
	TranslationServer.set_locale(language_code)




func _apply_master_volume(volume_between_0_and_1: float) -> void:
	var master_bus_index := AudioServer.get_bus_index("Master")
	if master_bus_index >= 0:
		AudioServer.set_bus_volume_db(master_bus_index, linear_to_db(volume_between_0_and_1))


func _apply_music_volume(volume_between_0_and_1: float) -> void:
	var sound_manager := _get_sound_manager()
	if sound_manager != null and sound_manager.has_method("set_music_volume"):
		sound_manager.call("set_music_volume", volume_between_0_and_1)


func _apply_sfx_volume(volume_between_0_and_1: float) -> void:
	var sound_manager := _get_sound_manager()
	if sound_manager != null and sound_manager.has_method("set_sound_volume"):
		sound_manager.call("set_sound_volume", volume_between_0_and_1)


func _apply_ambient_volume(volume_between_0_and_1: float) -> void:
	var sound_manager := _get_sound_manager()
	if sound_manager != null and sound_manager.has_method("set_ambient_sound_volume"):
		sound_manager.call("set_ambient_sound_volume", volume_between_0_and_1)





func _apply_vsync(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED
	)


func _queue_save() -> void:
	var save_system := _get_save_system()
	if save_system == null:
		return
	var tree := save_system.get_tree()
	if tree == null:
		return
	_save_request_serial += 1
	var serial := _save_request_serial
	tree.create_timer(0.35).timeout.connect(_flush_debounced_save.bind(serial), CONNECT_ONE_SHOT)


func _flush_debounced_save(serial: int) -> void:
	if serial != _save_request_serial:
		return
	var save_system := _get_save_system()
	if save_system != null and save_system.has_method("save_global"):
		save_system.call("save_global")


func _get_save_system() -> Node:
	var main_loop := Engine.get_main_loop()
	if not (main_loop is SceneTree):
		return null
	var root := (main_loop as SceneTree).root
	if root == null:
		return null
	return root.get_node_or_null("SaveSystem")


func _get_sound_manager() -> Node:
	var main_loop := Engine.get_main_loop()
	if not (main_loop is SceneTree):
		return null
	var root := (main_loop as SceneTree).root
	if root == null:
		return null
	return root.get_node_or_null("SoundManager")


func _get_system_time_seed() -> Dictionary:
	return Time.get_datetime_dict_from_system()



func _is_truthy(value: Variant) -> bool:
	if value is bool:
		return value
	if value is int:
		return value != 0
	if value is float:
		return not is_zero_approx(value)
	if value is String:
		var trimmed := String(value).strip_edges().to_lower()
		return trimmed in ["true", "1", "yes", "on"]
	return false
