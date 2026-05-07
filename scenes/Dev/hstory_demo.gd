extends Node

const GENERATED_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/generated/hstory_demo.dialogue"
const GENERATED_CSV := "res://assets/i18n/dialogue_hstory_demo.csv"

@export var dialogue_resource: DialogueResource
@export var dialogue_title := "popup_demo"
@export var auto_start := true
@export_enum("gdscript", "csharp") var start_lane := "csharp"

@onready var _demo_window: Window = $DemoWindow
@onready var _gd_balloon: Node = $DemoWindow/DemoRoot/GDScriptBalloonDemo/HStoryGdBalloon
@onready var _cs_balloon: Node = $DemoWindow/DemoRoot/CSharpBalloonDemo/HStoryCsBalloon
@onready var _language_button: Button = $DemoWindow/DemoRoot/Toolbar/LanguageButton
@onready var _replay_button: Button = $DemoWindow/DemoRoot/Toolbar/ReplayButton
@onready var _lane_button: Button = $DemoWindow/DemoRoot/Toolbar/LaneButton


func _ready() -> void:
	_load_hstory_csv_translations()
	if dialogue_resource == null:
		dialogue_resource = load(GENERATED_DIALOGUE)
	_language_button.pressed.connect(_toggle_language)
	_replay_button.pressed.connect(start_selected_lane)
	_lane_button.pressed.connect(_toggle_lane)
	_demo_window.visible = true
	_update_toolbar()
	if auto_start:
		call_deferred("start_selected_lane")


func start_selected_lane() -> void:
	_force_end(_gd_balloon)
	_force_end(_cs_balloon)
	if start_lane == "csharp":
		start_csharp()
	else:
		start_gdscript()
	_update_toolbar()


func start_gdscript() -> void:
	if is_instance_valid(_gd_balloon):
		_gd_balloon.call("start", dialogue_resource, dialogue_title)


func start_csharp() -> void:
	if is_instance_valid(_cs_balloon):
		_cs_balloon.set("DialogueResource", dialogue_resource)
		_cs_balloon.set("StartFromTitle", dialogue_title)
		_cs_balloon.call("start_demo")


func _toggle_language() -> void:
	var next_locale := "en_US" if TranslationServer.get_locale() != "en_US" else "zh_CN"
	TranslationServer.set_locale(next_locale)
	start_selected_lane()


func _toggle_lane() -> void:
	start_lane = "gdscript" if start_lane == "csharp" else "csharp"
	start_selected_lane()


func _update_toolbar() -> void:
	_language_button.text = "语言: %s" % TranslationServer.get_locale()
	_replay_button.text = "再来一次"
	_lane_button.text = "运行: %s" % ("C#" if start_lane == "csharp" else "GDS")


func _force_end(balloon: Node) -> void:
	if is_instance_valid(balloon) and balloon.has_method("force_end"):
		balloon.call("force_end")
	elif is_instance_valid(balloon) and balloon.has_method("force_end_demo"):
		balloon.call("force_end_demo")
	elif is_instance_valid(balloon) and balloon.has_method("ForceEnd"):
		balloon.call("ForceEnd")


func _load_hstory_csv_translations() -> void:
	var file := FileAccess.open(GENERATED_CSV, FileAccess.READ)
	if file == null:
		return

	var zh := Translation.new()
	zh.locale = "zh_CN"
	var en := Translation.new()
	en.locale = "en_US"

	var is_header := true
	while not file.eof_reached():
		var row := _parse_csv_line(file.get_line())
		if is_header:
			is_header = false
			continue
		if row.size() < 3 or str(row[0]).is_empty():
			continue
		var key := str(row[0])
		if str(row[1]) != "":
			zh.add_message(key, str(row[1]))
		if str(row[2]) != "":
			en.add_message(key, str(row[2]))

	TranslationServer.add_translation(zh)
	TranslationServer.add_translation(en)


func _parse_csv_line(line: String) -> PackedStringArray:
	var values := PackedStringArray()
	var current := ""
	var quoted := false
	var index := 0
	while index < line.length():
		var character := line[index]
		if quoted:
			if character == '"' and index + 1 < line.length() and line[index + 1] == '"':
				current += '"'
				index += 1
			elif character == '"':
				quoted = false
			else:
				current += character
		elif character == '"':
			quoted = true
		elif character == ",":
			values.append(current)
			current = ""
		else:
			current += character
		index += 1
	values.append(current)
	return values
