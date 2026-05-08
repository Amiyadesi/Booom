class_name HStoryGdBalloon
extends BaseBalloon

@export_group("Dialogue")
@export var dialogue_resource: DialogueResource
@export var start_from_title := ""
@export var auto_start := false
@export var will_block_other_input := true

@export_group("Flow")
@export var next_action: StringName = &"ui_accept"
@export var skip_action: StringName = &"ui_cancel"

@onready var _frame: Control = $HStoryBalloonFrame
@onready var _balloon: Control = $HStoryBalloonFrame/Balloon
@onready var _character_label: RichTextLabel = $HStoryBalloonFrame/Balloon/Margin/VBox/CharacterLabel
@onready var _dialogue_label: DialogueLabel = $HStoryBalloonFrame/Balloon/Margin/VBox/DialogueLabel
@onready var _responses_menu: DialogueResponsesMenu = $HStoryBalloonFrame/Balloon/Margin/VBox/ResponsesMenu
@onready var _continue_button: Button = $HStoryBalloonFrame/Balloon/Margin/VBox/ContinueButton

var _locale := ""

var dialogue_line: DialogueLine:
	get:
		return get_current_line()


func _ready() -> void:
	super._ready()
	_locale = TranslationServer.get_locale()
	_balloon.gui_input.connect(_on_balloon_gui_input)
	_continue_button.pressed.connect(_continue)
	_responses_menu.response_selected.connect(_on_response_selected)
	_responses_menu.next_action = next_action
	dialogue_line_changed.connect(_apply_line)
	dialogue_ended.connect(_on_dialogue_ended)
	_hide_balloon()
	if auto_start and dialogue_resource != null:
		start(dialogue_resource, start_from_title)


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED:
		return
	var current_line := get_current_line()
	if _locale == TranslationServer.get_locale() or current_line == null:
		return
	_locale = TranslationServer.get_locale()
	var visible_ratio := _dialogue_label.visible_ratio
	_current_line = await dialogue_resource.get_next_dialogue_line(current_line.id, _temporary_game_states)
	_apply_line(_current_line)
	if visible_ratio < 1.0:
		_dialogue_label.skip_typing()


func _unhandled_input(event: InputEvent) -> void:
	if forward_input(event):
		get_viewport().set_input_as_handled()
		return
	if will_block_other_input and get_current_line() != null:
		get_viewport().set_input_as_handled()


func start(with_dialogue_resource: DialogueResource = null, title: String = "", extra_states: Array = []) -> void:
	if with_dialogue_resource != null:
		dialogue_resource = with_dialogue_resource
	if title != "":
		start_from_title = title
	if dialogue_resource == null:
		push_error("HStoryGdBalloon: dialogue_resource is required.")
		return

	_bind_runtime_host()
	super.start(dialogue_resource, start_from_title, extra_states)


func force_end() -> void:
	super.force_end()
	_clear_runtime_hints()
	_hide_balloon()


func _apply_line(line: DialogueLine) -> void:
	_is_waiting_for_input = false
	_responses_menu.hide()
	_continue_button.hide()

	if line == null:
		_on_dialogue_ended()
		return

	_character_label.text = tr(line.character, &"dialogue") if line.character != "" else ""
	_character_label.visible = _character_label.text != ""
	_dialogue_label.hide()
	_dialogue_label.dialogue_line = line
	_responses_menu.responses = line.responses
	show()
	_frame.show()
	_balloon.show()
	_dialogue_label.show()

	if line.text != "":
		_dialogue_label.type_out()
		await _dialogue_label.finished_typing

	if get_current_line() != line:
		return

	if line.responses.size() > 0:
		_responses_menu.show()
	elif line.time != "":
		var seconds := line.time.to_float()
		if seconds <= 0.0:
			seconds = line.text.length() * 0.02
		await get_tree().create_timer(seconds).timeout
		if get_current_line() == line:
			next(line.next_id)
	else:
		_is_waiting_for_input = true
		_continue_button.show()
		_balloon.grab_focus()


func _continue() -> void:
	var current_line := get_current_line()
	if current_line == null:
		return
	if _dialogue_label.is_typing:
		_dialogue_label.skip_typing()
	elif _is_waiting_for_input:
		next(current_line.next_id)


func _on_response_selected(response: DialogueResponse) -> void:
	next(response.next_id)


func _on_balloon_gui_input(event: InputEvent) -> void:
	var current_line := get_current_line()
	if current_line == null:
		return
	if _dialogue_label.is_typing:
		var mouse_clicked := false
		if event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			mouse_clicked = mouse.button_index == MOUSE_BUTTON_LEFT and mouse.is_pressed()
		if mouse_clicked or event.is_action_pressed(skip_action):
			get_viewport().set_input_as_handled()
			_dialogue_label.skip_typing()
			return
	if not _is_waiting_for_input or current_line.responses.size() > 0:
		return
	var mouse_next := false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		mouse_next = mouse.button_index == MOUSE_BUTTON_LEFT and mouse.is_pressed()
	if mouse_next or event.is_action_pressed(next_action):
		get_viewport().set_input_as_handled()
		next(current_line.next_id)


func _on_dialogue_ended() -> void:
	_clear_runtime_hints()
	_hide_balloon()


func _on_mutation_visibility_cooldown_finished() -> void:
	if is_instance_valid(_balloon):
		_balloon.hide()


func _hide_balloon() -> void:
	_balloon.hide()
	_frame.hide()
	hide()


func _bind_runtime_host() -> void:
	var runtime := get_node_or_null("/root/HStoryRuntime")
	if runtime != null and runtime.has_method("set_dialogue_host"):
		runtime.call("set_dialogue_host", self)


func _clear_runtime_hints() -> void:
	var runtime := get_node_or_null("/root/HStoryRuntime")
	if runtime != null and runtime.has_method("clear_hints"):
		runtime.call("clear_hints")
