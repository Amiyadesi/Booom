@tool
class_name PauseScreen
extends SceneManagerBackdrop

signal setting_pressed
signal quit_pressed

@onready var continue_button: ShaderButton = $Panel/VBoxContainer/ContinueButton
@onready var setting_button: ShaderButton = $Panel/VBoxContainer/SettingButton
@onready var quit_button: ShaderButton = $Panel/VBoxContainer/QuitButton

func _ready() -> void:
	super._ready()
	continue_button.pressed.connect(func():
		close_modal()
		get_tree().paused = false)
	setting_button.pressed.connect(setting_pressed.emit)
	quit_button.pressed.connect(quit_pressed.emit)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE && event.pressed:
			if visible:
				close_modal()
				get_tree().paused = false
			else:
				open_modal()
				get_tree().paused = true
