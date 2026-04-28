extends CanvasLayer

signal command_executed(command_name: String, arguments: PackedStringArray, raw_input: String)

const COMMAND_PREFIX := "/"
const INPUT_PLACEHOLDER := "Type help or /help. '/' is added automatically."
const DEFAULT_COMMANDS := [
	"/alpha",
	"/clear",
	"/close",
	"/help",
	"/history"
]

const COLOR_MESSAGE := Color(0.92, 0.92, 0.92)
const COLOR_INFO := Color(0.55, 0.82, 1.0)
const COLOR_WARNING := Color(1.0, 0.84, 0.35)
const COLOR_ERROR := Color(1.0, 0.45, 0.45)
const COLOR_SUCCESS := Color(0.52, 0.9, 0.62)
const COLOR_INPUT := Color(0.65, 0.65, 0.65)

# Window sizes
var default_window_size: Vector2
var minimum_window_size: Vector2 = Vector2(200, 150)
var current_resizing_size: Vector2 = Vector2.ZERO

# Commands dictionary
var command_registry: Dictionary = {}
var command_lookup: Dictionary = {}
var command_history: Array[String] = []
var history_index: int = -1

# Console root
@onready var console_viewport: Control = $Control

# For console dragging
var dragging: bool = false
var drag_offset: Vector2 = Vector2.ZERO

# For console resizing
var is_resizing: bool = false

# Custom user properties
var settings_path: String = "dev_console/configuration/"
@onready var console_title_label: String = ProjectSettings.get_setting(settings_path + "title_label")
@onready var console_use_default_commands: bool = ProjectSettings.get_setting(settings_path + "use_default_commands")
@onready var console_use_history: bool = ProjectSettings.get_setting(settings_path + "use_command_history")
@onready var console_background_transparency: float = ProjectSettings.get_setting(settings_path + "background_transparency")
@onready var console_view_default_commands: bool = ProjectSettings.get_setting(settings_path + "view_default_commands")
@onready var console_keep_size_after_closing: bool = ProjectSettings.get_setting(settings_path + "keep_size_after_closing")
@onready var console_keep_position_after_closing: bool = ProjectSettings.get_setting(settings_path + "keep_position_after_closing")
@export var console_toggle_keybind: Key = KEY_QUOTELEFT

var shortcut_enabled: bool = true


# --------- Init ---------
func _ready() -> void:
	add_to_group("debug_console")
	_ensure_keybinds()

	visible = false
	%Input.release_focus()
	%Input.clear()
	%Input.placeholder_text = INPUT_PLACEHOLDER
	command_registry.clear()
	command_lookup.clear()
	command_history.clear()

	if !visibility_changed.is_connected(_on_visibility_changed):
		visibility_changed.connect(_on_visibility_changed)
	if !%CloseButton.pressed.is_connected(_on_close_button_pressed):
		%CloseButton.pressed.connect(_on_close_button_pressed)
	if !%Input.text_submitted.is_connected(_on_input_submitted):
		%Input.text_submitted.connect(_on_input_submitted)
	if !$Control/VBoxContainer/Panel.gui_input.is_connected(_on_panel_gui_input):
		$Control/VBoxContainer/Panel.gui_input.connect(_on_panel_gui_input)
	if !%ResizeAnchor.gui_input.is_connected(_on_anchor_gui_input):
		%ResizeAnchor.gui_input.connect(_on_anchor_gui_input)
	if !%ResizeAnchor.mouse_entered.is_connected(_on_anchor_mouse_entered):
		%ResizeAnchor.mouse_entered.connect(_on_anchor_mouse_entered)
	if !%ResizeAnchor.mouse_exited.is_connected(_on_anchor_mouse_exited):
		%ResizeAnchor.mouse_exited.connect(_on_anchor_mouse_exited)

	if console_use_default_commands:
		_load_default_commands()
	_load_project_commands()

	%TitleLabel.text = console_title_label
	$Control.modulate.a = console_background_transparency
	%ResizeAnchor.self_modulate.a = 0.7
	%CloseButton.focus_mode = Control.FOCUS_NONE
	%Output.focus_mode = Control.FOCUS_NONE

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var x: float = maxf(viewport_size.x * 0.5, minimum_window_size.x)
	var y: float = maxf(viewport_size.y * 0.5, minimum_window_size.y)
	console_viewport.custom_minimum_size = minimum_window_size
	default_window_size = Vector2(x, y)
	console_viewport.size = default_window_size

	add_info("DevConsole ready. Type help or /help. Commands are normalized to '/'.")


# --------- Input ---------
func _input(event: InputEvent) -> void:
	if shortcut_enabled and event.is_action_pressed("dev_console_toggle"):
		toggle_console()
		get_viewport().set_input_as_handled()
		return

	if visible and event is InputEventKey and event.pressed and !event.echo and event.keycode == KEY_ESCAPE:
		close_console()
		get_viewport().set_input_as_handled()
		return

	if visible and console_use_history and !command_history.is_empty():
		if event.is_action_pressed("dev_console_arrow_up"):
			_navigate_history(1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("dev_console_arrow_down"):
			_navigate_history(-1)
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_resize_console_window()


# --------- Public API ---------
func add_command(
	command_name: String,
	callback: Callable,
	description: String = "",
	usage: String = "",
	aliases: PackedStringArray = PackedStringArray(),
	min_args: int = 0,
	max_args: int = -1,
	hidden: bool = false
) -> void:
	var normalized_name := _normalize_command_name(command_name)
	if normalized_name.is_empty():
		_output_error("Cannot register an empty command name.")
		return
	if !callback.is_valid():
		_output_error("Cannot register command `%s`: callback is invalid." % normalized_name)
		return

	var normalized_aliases := PackedStringArray()
	for alias in aliases:
		var normalized_alias := _normalize_command_name(alias)
		if normalized_alias.is_empty() or normalized_alias == normalized_name or normalized_aliases.has(normalized_alias):
			continue
		normalized_aliases.append(normalized_alias)

	_clear_lookup_entries_for(normalized_name)
	if command_registry.has(normalized_name):
		_output_warning("Command `%s` already existed and has been replaced." % normalized_name)

	command_registry[normalized_name] = {
		"callback": callback,
		"description": description.strip_edges(),
		"usage": usage.strip_edges(),
		"aliases": normalized_aliases,
		"min_args": min_args,
		"max_args": max_args,
		"hidden": hidden
	}
	command_lookup[normalized_name] = normalized_name

	for alias in normalized_aliases:
		if command_lookup.has(alias) and command_lookup[alias] != normalized_name:
			_output_warning("Alias `%s` is being reassigned to `%s`." % [alias, normalized_name])
		command_lookup[alias] = normalized_name


func remove_command(command_name: String) -> void:
	var resolved_name := _resolve_command_name(command_name)
	if resolved_name.is_empty():
		resolved_name = _normalize_command_name(command_name)
	if resolved_name.is_empty() or !command_registry.has(resolved_name):
		return
	_clear_lookup_entries_for(resolved_name)
	command_registry.erase(resolved_name)


func add_signal(signal_name: String, target_signal: Signal) -> void:
	target_signal.connect(func(...args): _output_signal(signal_name, args))


func has_command(command_name: String) -> bool:
	return !_resolve_command_name(command_name).is_empty()


func open_console() -> void:
	visible = true


func close_console() -> void:
	visible = false


func toggle_console() -> void:
	visible = !visible


func set_shortcut_enabled(enabled: bool) -> void:
	shortcut_enabled = enabled


func set_console_alpha(value: float) -> void:
	$Control.modulate.a = clampf(value, 0.5, 1.0)


func clear_output() -> void:
	%Output.clear()


func add_message(message: String) -> void:
	_append_output_text(message, COLOR_MESSAGE)


func add_info(message: String) -> void:
	_append_output_text(message, COLOR_INFO)


func add_warning(message: String) -> void:
	_append_output_text(message, COLOR_WARNING)


func add_error(message: String) -> void:
	_append_output_text(message, COLOR_ERROR)


func add_success(message: String) -> void:
	_append_output_text(message, COLOR_SUCCESS)


func execute_command(command_line: String) -> Variant:
	var prepared_input := _prepare_input_for_execution(command_line)
	if prepared_input.is_empty():
		return null

	_output_input(prepared_input)

	var parse_result := _parse_command_input(prepared_input)
	if parse_result.has("error"):
		_output_error(str(parse_result["error"]))
		return null

	var command_name := str(parse_result["command"])
	var arguments: PackedStringArray = parse_result["args"]
	var resolved_name := _resolve_command_name(command_name)
	if resolved_name.is_empty():
		_output_unknown_command(command_name)
		return null

	var spec: Dictionary = command_registry[resolved_name]
	if !_validate_argument_count(resolved_name, arguments.size(), spec):
		return null

	var callback: Callable = spec["callback"]
	var result: Variant = callback.callv(Array(arguments))
	emit_signal("command_executed", resolved_name, arguments, prepared_input)

	if result != null:
		_output_callback(str(result))

	return result


# --------- Input submitted ---------
func _on_input_submitted(input: String) -> void:
	var prepared_input := _prepare_input_for_execution(input)
	if prepared_input.is_empty():
		_focus_input(true)
		return

	if command_history.is_empty() or command_history.back() != prepared_input:
		command_history.append(prepared_input)
	history_index = -1

	execute_command(prepared_input)
	_focus_input(true)


# --------- Close button ---------
func _on_close_button_pressed() -> void:
	close_console()


func _on_visibility_changed() -> void:
	if visible:
		_focus_input(true)
		return

	%Input.release_focus()
	%Input.clear()
	if !console_keep_position_after_closing:
		console_viewport.position = Vector2.ZERO
	if !console_keep_size_after_closing:
		console_viewport.size = default_window_size
	is_resizing = false
	dragging = false


# --------- Default commands ---------
func _load_default_commands() -> void:
	add_command(
		"close",
		func(..._args):
			close_console(),
		"Close the console.",
		"/close",
		PackedStringArray(["exit", "quit"]),
		0,
		0
	)
	add_command(
		"help",
		func(...args):
			return _help_command(args),
		"List commands or inspect one command.",
		"/help [command]",
		PackedStringArray(["commands", "h"]),
		0,
		1
	)
	add_command(
		"clear",
		func(..._args):
			clear_output(),
		"Clear the console output.",
		"/clear",
		PackedStringArray(["cls"]),
		0,
		0
	)
	add_command(
		"alpha",
		func(...args):
			return _set_transparency_command(args),
		"Set window opacity between 0.5 and 1.0.",
		"/alpha <0.5-1.0>",
		PackedStringArray(["set_alpha"]),
		1,
		1
	)
	add_command(
		"history",
		func(...args):
			return _history_command(args),
		"Show recent commands from history.",
		"/history [count]",
		PackedStringArray(["hist"]),
		0,
		1
	)


## 项目级扩展命令。
##
## 本轮新增：`/delete_save <slot_name>`
## - 这是一个非默认的项目命令，不属于通用控制台默认命令集合
## - 只能删除一个明确指定的槽位，不支持空参数、范围删除或批量删除
## - 推荐写法：`/delete_save slot_01`
## - 也兼容：`/delete_save slot1`、`/delete_save 槽位1`、`/delete_save 1`
## - 如果目标槽位不存在、名字格式错误或 SaveSystem 不可用，会直接给出错误提示
func _load_project_commands() -> void:
	add_command(
		"delete_save",
		func(...args):
			return _delete_save_command(args),
		"Delete exactly one save slot by slot name.",
		"/delete_save <slot_name>",
		PackedStringArray(["delete_slot_save", "remove_save"]),
		1,
		1
	)


func _help_command(args: Array) -> String:
	if args.is_empty():
		return _build_help_overview()

	var resolved_name := _resolve_command_name(str(args[0]))
	if resolved_name.is_empty():
		return "Unknown command `%s`. Type /help to view available commands." % _normalize_command_name(str(args[0]))
	var spec: Dictionary = command_registry.get(resolved_name, {})
	if bool(spec.get("hidden", false)):
		return "Unknown command `%s`. Type /help to view available commands." % _normalize_command_name(str(args[0]))
	return _build_command_help(resolved_name)


func _history_command(args: Array) -> String:
	if command_history.is_empty():
		return "No commands in history yet."

	var count := 10
	if !args.is_empty():
		var raw_count := str(args[0])
		if !raw_count.is_valid_int():
			return "History count must be a valid integer. Usage: /history [count]"
		count = maxi(raw_count.to_int(), 1)

	var start_index := maxi(command_history.size() - count, 0)
	var lines: Array[String] = ["Recent commands:"]
	for index in range(start_index, command_history.size()):
		lines.append("%d. %s" % [index + 1, command_history[index]])
	return "\n".join(lines)


func _set_transparency_command(args: Array) -> String:
	var value_text := str(args[0])
	if !value_text.is_valid_float():
		return "Opacity must be a number between 0.5 and 1.0. Usage: /alpha <0.5-1.0>"

	var alpha := clampf(value_text.to_float(), 0.5, 1.0)
	set_console_alpha(alpha)
	return "Console opacity set to %.2f" % alpha


func _delete_save_command(args: Array) -> String:
	var save_system := _get_save_system()
	if save_system == null:
		return "SaveSystem autoload is not available. This command only works in projects that expose SaveSystem."

	var slot_parse := _parse_slot_name(str(args[0]))
	if slot_parse.has("error"):
		return str(slot_parse["error"])

	var slot := int(slot_parse["slot"])
	var canonical_name := str(slot_parse["canonical"])
	if save_system.has_method("slot_exists") and !save_system.call("slot_exists", slot):
		return "Save `%s` does not exist, nothing was deleted." % canonical_name

	if !save_system.has_method("delete_slot"):
		return "SaveSystem.delete_slot is unavailable, command aborted."

	var deleted := bool(save_system.call("delete_slot", slot))
	if !deleted:
		return "Failed to delete `%s`. Check the SaveSystem error output for details." % canonical_name
	return "Deleted save `%s`." % canonical_name


func _get_save_system() -> Node:
	return get_node_or_null("/root/SaveSystem")


func _parse_slot_name(slot_name: String) -> Dictionary:
	var normalized := slot_name.strip_edges().to_lower()
	if normalized.is_empty():
		return {"error": "Slot name is required. Usage: /delete_save <slot_name>"}

	if normalized.ends_with(".json"):
		normalized = normalized.trim_suffix(".json")

	var digits := normalized
	if normalized.begins_with("slot_"):
		digits = normalized.trim_prefix("slot_")
	elif normalized.begins_with("slot"):
		digits = normalized.trim_prefix("slot")
	elif normalized.begins_with("槽位"):
		digits = normalized.trim_prefix("槽位")

	if !digits.is_valid_int():
		return {"error": "Invalid slot name `%s`. Expected formats like `slot_01`, `slot1`, `槽位1`, or `1`." % slot_name}

	var slot := digits.to_int()
	if slot <= 0:
		return {"error": "Slot name `%s` is invalid. Slot numbers must be greater than 0." % slot_name}

	return {
		"slot": slot,
		"canonical": "slot_%02d" % slot
	}


# --------- Output ---------
func _output_input(text: String) -> void:
	%Output.push_font_size(14)
	%Output.push_color(COLOR_INPUT)
	%Output.add_text("> " + text + "\n")
	%Output.pop()
	%Output.pop()


func _output_error(text: String) -> void:
	add_error(text)


func _output_warning(text: String) -> void:
	add_warning(text)


func _output_callback(text: String) -> void:
	add_message(text)


func _output_signal(name: String, args: Array) -> void:
	add_info("Signal emitted: %s" % name)
	if args.is_empty():
		add_message("(no arguments)")
		return

	var arg_texts: Array[String] = []
	for arg in args:
		arg_texts.append(str(arg))
	add_message(", ".join(arg_texts))


func _append_output_text(text: String, color: Color) -> void:
	%Output.push_color(color)
	%Output.add_text(text)
	if !text.ends_with("\n"):
		%Output.add_text("\n")
	%Output.pop()


# --------- Move console window ---------
func _on_panel_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if visible and dragging:
				_focus_input(false)
			drag_offset = console_viewport.get_global_mouse_position() - console_viewport.position
	elif event is InputEventMouseMotion and dragging:
		console_viewport.position = console_viewport.get_global_mouse_position() - drag_offset


# --------- Resize console window ---------
func _on_anchor_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			is_resizing = event.pressed
			if visible and is_resizing:
				current_resizing_size = console_viewport.size
				drag_offset = get_viewport().get_mouse_position()
				_focus_input(false)


func _on_anchor_mouse_entered() -> void:
	%ResizeAnchor.self_modulate.a = 1.0


func _on_anchor_mouse_exited() -> void:
	%ResizeAnchor.self_modulate.a = 0.7


func _resize_console_window() -> void:
	if is_resizing:
		if !visible:
			is_resizing = false
			return

		var mouse_pos: Vector2 = get_viewport().get_mouse_position()
		var diff: Vector2 = mouse_pos - drag_offset
		var target_size: Vector2 = current_resizing_size + diff
		console_viewport.size = Vector2(
			maxf(target_size.x, minimum_window_size.x),
			maxf(target_size.y, minimum_window_size.y)
		)

	if is_resizing and !Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		is_resizing = false


# --------- Command history ---------
func _navigate_history(direction: int) -> void:
	history_index += direction

	if history_index >= command_history.size():
		history_index = -1
		%Input.clear()
	elif history_index < 0:
		history_index = 0

	if history_index != -1:
		var command := command_history[(command_history.size() - 1) - history_index]
		%Input.text = command

	_focus_input(false)


# --------- Helpers ---------
func _focus_input(clear_text: bool) -> void:
	if clear_text:
		%Input.clear()
	%Input.grab_focus()
	%Input.caret_column = %Input.text.length()


func _prepare_input_for_execution(input: String) -> String:
	var clean_input := input.strip_edges()
	if clean_input.is_empty():
		return ""

	var first_space := clean_input.find(" ")
	var head := clean_input
	if first_space >= 0:
		head = clean_input.substr(0, first_space)

	if head.begins_with(COMMAND_PREFIX):
		return clean_input
	return COMMAND_PREFIX + clean_input


func _parse_command_input(input: String) -> Dictionary:
	var tokens: Array[String] = []
	var current := ""
	var in_quotes := false
	var quote_char := ""
	var index := 0

	while index < input.length():
		var character: String = input[index]
		if in_quotes:
			if character == quote_char:
				in_quotes = false
			elif character == "\\" and index + 1 < input.length() and input[index + 1] == quote_char:
				current += input[index + 1]
				index += 1
			else:
				current += character
		elif character == "\"" or character == "'":
			in_quotes = true
			quote_char = character
		elif character == " " or character == "\t":
			if !current.is_empty():
				tokens.append(current)
				current = ""
		else:
			current += character
		index += 1

	if in_quotes:
		return {"error": "Unclosed quote in command input."}
	if !current.is_empty():
		tokens.append(current)
	if tokens.is_empty():
		return {"error": "Command is empty."}

	var command_name := _normalize_command_name(tokens[0])
	if command_name.is_empty():
		return {"error": "Command is empty."}

	var args := PackedStringArray()
	for token_index in range(1, tokens.size()):
		args.append(tokens[token_index])

	return {
		"command": command_name,
		"args": args
	}


func _normalize_command_name(command_name: String) -> String:
	var normalized := command_name.strip_edges().to_lower()
	while normalized.begins_with(COMMAND_PREFIX):
		normalized = normalized.substr(1)
	if normalized.is_empty():
		return ""
	return COMMAND_PREFIX + normalized


func _resolve_command_name(command_name: String) -> String:
	var normalized_name := _normalize_command_name(command_name)
	if normalized_name.is_empty() or !command_lookup.has(normalized_name):
		return ""
	return str(command_lookup[normalized_name])


func _clear_lookup_entries_for(command_name: String) -> void:
	for key in command_lookup.keys():
		if command_lookup[key] == command_name:
			command_lookup.erase(key)


func _validate_argument_count(command_name: String, argument_count: int, spec: Dictionary) -> bool:
	var min_args: int = spec.get("min_args", 0)
	var max_args: int = spec.get("max_args", -1)
	if argument_count < min_args:
		_output_error("`%s` expects at least %d argument(s). %s" % [command_name, min_args, _usage_hint(spec, command_name)])
		return false
	if max_args >= 0 and argument_count > max_args:
		_output_error("`%s` expects at most %d argument(s). %s" % [command_name, max_args, _usage_hint(spec, command_name)])
		return false
	return true


func _usage_hint(spec: Dictionary, fallback_command_name: String) -> String:
	var usage := str(spec.get("usage", "")).strip_edges()
	if usage.is_empty():
		return "Usage: %s" % fallback_command_name
	return "Usage: %s" % usage


func _build_help_overview() -> String:
	var lines: Array[String] = [
		"Available commands:",
		"- You can type commands with or without '/'."
	]
	var command_names: Array = command_registry.keys()
	command_names.sort()

	for command_name_variant in command_names:
		var command_name := str(command_name_variant)
		if !console_view_default_commands and DEFAULT_COMMANDS.has(command_name):
			continue
		var spec: Dictionary = command_registry[command_name]
		if bool(spec.get("hidden", false)):
			continue

		var description := str(spec.get("description", ""))
		var aliases: PackedStringArray = spec.get("aliases", PackedStringArray())
		var suffix := ""
		if !description.is_empty():
			suffix = " - %s" % description
		if !aliases.is_empty():
			suffix += " (aliases: %s)" % ", ".join(aliases)
		lines.append("  %s%s" % [command_name, suffix])

	return "\n".join(lines)


func _build_command_help(command_name: String) -> String:
	var spec: Dictionary = command_registry[command_name]
	var lines: Array[String] = [command_name]
	var description := str(spec.get("description", "")).strip_edges()
	if !description.is_empty():
		lines.append(description)
	lines.append(_usage_hint(spec, command_name))

	var aliases: PackedStringArray = spec.get("aliases", PackedStringArray())
	if !aliases.is_empty():
		lines.append("Aliases: %s" % ", ".join(aliases))

	return "\n".join(lines)


func _output_unknown_command(command_name: String) -> void:
	var suggestions := _collect_command_suggestions(command_name)
	if suggestions.is_empty():
		_output_error("Unknown command `%s`. Type /help to view available commands." % command_name)
		return
	_output_error(
		"Unknown command `%s`. Did you mean: %s ?" % [command_name, ", ".join(suggestions)]
	)


func _collect_command_suggestions(command_name: String) -> PackedStringArray:
	var normalized_name := _normalize_command_name(command_name)
	var suggestions := PackedStringArray()
	if normalized_name.is_empty():
		return suggestions

	var command_names: Array = command_registry.keys()
	command_names.sort()
	for command_name_variant in command_names:
		var candidate := str(command_name_variant)
		if candidate.begins_with(normalized_name) or normalized_name in candidate:
			suggestions.append(candidate)
			if suggestions.size() >= 3:
				break
	return suggestions


# --------- Keybinds mapping ---------
func _ensure_keybinds() -> void:
	_ensure_action_has_default_key("dev_console_toggle", console_toggle_keybind)
	if console_use_history:
		_ensure_action_has_default_key("dev_console_arrow_up", KEY_UP)
		_ensure_action_has_default_key("dev_console_arrow_down", KEY_DOWN)


func _ensure_action_has_default_key(action_name: String, keycode: Key) -> void:
	if !InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	if !InputMap.action_get_events(action_name).is_empty():
		return

	var event_key := InputEventKey.new()
	event_key.physical_keycode = keycode
	InputMap.action_add_event(action_name, event_key)
