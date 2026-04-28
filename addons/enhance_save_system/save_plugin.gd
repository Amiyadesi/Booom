@tool
class_name SavePlugin
extends EditorPlugin

static var instance: SavePlugin

var _editor_panel: Control
var _slot_tree: Tree
var _status_label: Label

const _SAVE_DIR     := "user://saves"
const _SLOT_PATTERN := "user://saves/slot_%02d.json"
const _MAX_SLOTS    := 8

func _init() -> void:
	instance = self

func _enable_plugin() -> void:
	add_autoload_singleton("SaveSystem", get_plugin_path() + "/core/save_system.gd")

func _disable_plugin() -> void:
	remove_autoload_singleton("SaveSystem")

func _enter_tree() -> void:
	_editor_panel = _build_editor_panel()
	add_control_to_bottom_panel(_editor_panel, "存档管理")

func _exit_tree() -> void:
	if is_instance_valid(_editor_panel):
		remove_control_from_bottom_panel(_editor_panel)
		_editor_panel.queue_free()

# ──────────────────────────────────────────────
# 编辑器面板构建
# ──────────────────────────────────────────────

func _build_editor_panel() -> Control:
	var root := VBoxContainer.new()
	root.name = "SaveEditorPanel"
	root.custom_minimum_size = Vector2(0, 180)

	# 工具栏
	var toolbar := HBoxContainer.new()
	root.add_child(toolbar)

	var refresh_btn := Button.new()
	refresh_btn.text = "🔄 刷新"
	refresh_btn.pressed.connect(_refresh_slot_list)
	toolbar.add_child(refresh_btn)

	var export_btn := Button.new()
	export_btn.text = "导出选中"
	export_btn.pressed.connect(_on_export_pressed_toolbar)
	toolbar.add_child(export_btn)

	var import_btn := Button.new()
	import_btn.text = "导入到选中"
	import_btn.pressed.connect(_on_import_pressed_toolbar)
	toolbar.add_child(import_btn)

	var delete_btn := Button.new()
	delete_btn.text = "🗑 删除选中"
	delete_btn.pressed.connect(_on_delete_pressed_toolbar)
	toolbar.add_child(delete_btn)

	# 弹性空白
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(spacer)

	_status_label = Label.new()
	_status_label.text = "就绪"
	toolbar.add_child(_status_label)

	# 槽位树
	_slot_tree = Tree.new()
	_slot_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slot_tree.columns = 8
	_slot_tree.set_column_title(0, "槽位")
	_slot_tree.set_column_title(1, "存档时间")
	_slot_tree.set_column_title(2, "游戏版本")
	_slot_tree.set_column_title(3, "格式版本")
	_slot_tree.set_column_title(4, "Payload")
	_slot_tree.set_column_title(5, "容器")
	_slot_tree.set_column_title(6, "加密")
	_slot_tree.set_column_title(7, "压缩")
	_slot_tree.set_column_expand(0, false)
	_slot_tree.set_column_custom_minimum_width(0, 80)
	_slot_tree.set_column_custom_minimum_width(4, 110)
	_slot_tree.set_column_custom_minimum_width(5, 90)
	_slot_tree.column_titles_visible = true
	root.add_child(_slot_tree)

	# 初始刷新
	_refresh_slot_list.call_deferred()
	return root

# ──────────────────────────────────────────────
# 槽位列表刷新（直接读文件，不依赖 SaveSystem 运行时）
# ──────────────────────────────────────────────

func _refresh_slot_list() -> void:
	if not is_instance_valid(_slot_tree):
		return
	_slot_tree.clear()
	var root_item := _slot_tree.create_item()

	var found := 0
	for i in range(1, _MAX_SLOTS + 1):
		var path := _SLOT_PATTERN % i
		var exists := FileAccess.file_exists(path)

		var item := _slot_tree.create_item(root_item)
		item.set_text(0, "槽位 %d" % i)
		item.set_metadata(0, i)

		if not exists:
			item.set_text(1, "（空）")
			item.set_text(2, "—")
			item.set_text(3, "—")
			item.set_text(4, "—")
			item.set_text(5, "—")
			item.set_text(6, "—")
			item.set_text(7, "—")
			item.set_custom_color(1, Color(0.5, 0.5, 0.5))
			continue

		found += 1
		var info := SaveWriter.inspect_file(path)
		var meta := info.get("meta", {}) as Dictionary
		var saved_at: float = float(meta.get("saved_at", 0))
		if saved_at > 0:
			item.set_text(1,format_datetime_dict(Time.get_datetime_dict_from_unix_time(saved_at)).replace("  ", " "))
		else:
			item.set_text(1, "未知时间")
		item.set_text(2, str(meta.get("game_version", "—")))
		item.set_text(3, str(meta.get("version", "—")))
		item.set_text(4, _format_payload_label(str(meta.get("payload_format", ""))))
		item.set_text(5, _format_storage_label(str(meta.get("storage_kind", ""))))
		item.set_text(6, str(meta.get("encryption_type", "无")))
		item.set_text(7, str(meta.get("compression", "无")))

	_set_status("共 %d 个存档（最多 %d 槽）" % [found, _MAX_SLOTS])

# ──────────────────────────────────────────────
# 工具栏操作
# ──────────────────────────────────────────────

func _on_export_pressed_toolbar() -> void:
	var slot := _get_selected_slot()
	if slot < 0:
		_set_status("请先选择一个槽位")
		return
	var path := _SLOT_PATTERN % slot
	if not FileAccess.file_exists(path):
		_set_status("槽位 %d 无存档" % slot)
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.use_native_dialog = true
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = ["*.json ; 存档文件", "*.* ; 所有文件"]
	dialog.current_file = "slot_%02d.json" % slot
	dialog.title = "导出槽位 %d 存档" % slot
	dialog.file_selected.connect(func(dst: String):
		var ok := DirAccess.copy_absolute(path, dst) == OK
		_set_status("导出%s：%s" % ["成功" if ok else "失败", dst])
		dialog.queue_free()
	)
	get_editor_interface().get_base_control().add_child(dialog)
	dialog.popup_centered(Vector2(700, 450))

func _on_import_pressed_toolbar() -> void:
	var slot := _get_selected_slot()
	if slot < 0:
		_set_status("请先选择一个槽位")
		return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.use_native_dialog = true
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = ["*.json ; 存档文件", "*.* ; 所有文件"]
	dialog.title = "导入到槽位 %d" % slot
	dialog.file_selected.connect(func(src: String):
		var dst := _SLOT_PATTERN % slot
		_ensure_save_dir()
		var ok := DirAccess.copy_absolute(src, dst) == OK
		_set_status("导入%s：%s" % ["成功" if ok else "失败", src])
		_refresh_slot_list()
		dialog.queue_free()
	)
	get_editor_interface().get_base_control().add_child(dialog)
	dialog.popup_centered(Vector2(700, 450))

func _on_delete_pressed_toolbar() -> void:
	var slot := _get_selected_slot()
	if slot < 0:
		_set_status("请先选择一个槽位")
		return
	var path := _SLOT_PATTERN % slot
	if not FileAccess.file_exists(path):
		_set_status("槽位 %d 无存档可删除" % slot)
		return
	# 确认对话框
	var confirm := ConfirmationDialog.new()
	confirm.title = "确认删除"
	confirm.dialog_text = "确定要删除槽位 %d 的存档吗？" % slot
	confirm.confirmed.connect(func():
		var abs_path := ProjectSettings.globalize_path(path)
		var err := OS.move_to_trash(abs_path)
		if err != OK:
			# 回退：直接删除
			err = DirAccess.remove_absolute(path)
		_set_status("删除槽位 %d %s" % [slot, "成功" if err == OK else "失败"])
		_refresh_slot_list()
		confirm.queue_free()
	)
	confirm.canceled.connect(func(): confirm.queue_free())
	get_editor_interface().get_base_control().add_child(confirm)
	confirm.popup_centered()

# ──────────────────────────────────────────────
# 内部工具
# ──────────────────────────────────────────────

func _get_selected_slot() -> int:
	if not is_instance_valid(_slot_tree):
		return -1
	var selected := _slot_tree.get_selected()
	if selected == null:
		return -1
	return int(selected.get_metadata(0))

func _set_status(text: String) -> void:
	if is_instance_valid(_status_label):
		_status_label.text = text

func _ensure_save_dir() -> void:
	if not DirAccess.dir_exists_absolute(_SAVE_DIR):
		DirAccess.make_dir_recursive_absolute(_SAVE_DIR)

func _format_payload_label(value: String) -> String:
	match value:
		SaveWriter.PAYLOAD_FORMAT_VARIANT_BINARY:
			return "variant_binary"
		SaveWriter.PAYLOAD_FORMAT_JSON_COMPACT:
			return "json_compact"
		SaveWriter.PAYLOAD_FORMAT_LEGACY_JSON:
			return "legacy_json"
		_:
			return "—"

func _format_storage_label(value: String) -> String:
	match value:
		SaveWriter.STORAGE_KIND_CONTAINER:
			return "新容器"
		SaveWriter.STORAGE_KIND_PLAIN_TEXT_JSON:
			return "文本"
		SaveWriter.STORAGE_KIND_LEGACY_TEXT_JSON:
			return "旧文本"
		_:
			return "—"

static func get_plugin_path() -> String:
	if not is_instance_valid(instance):
		return ""
	return instance.get_script().resource_path.get_base_dir()

func format_datetime_dict(datetime_dict: Dictionary) -> String:
	return "%04d-%02d-%02d  %02d:%02d" % [
		int(datetime_dict.get("year", 0)),
		int(datetime_dict.get("month", 0)),
		int(datetime_dict.get("day", 0)),
		int(datetime_dict.get("hour", 0)),
		int(datetime_dict.get("minute", 0)),
	]
