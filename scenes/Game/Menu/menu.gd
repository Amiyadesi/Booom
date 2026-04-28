extends Control

@export var game_packed:PackedScene

@onready var start_button: ShaderButton = $ButtonLayer/StartButton
@onready var setting_button: ShaderButton = $ButtonLayer/SettingButton
@onready var exit_button: ShaderButton = $ButtonLayer/ExitButton
@onready var setting_screen: SceneManagerBackdrop = $SettingScreen
@onready var thank_screen: SceneManagerBackdrop = $ThankScreen
@onready var modular_balloon: ModularBalloon = $ModularBalloon

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	SaveSystem.quick_load()
	setting_screen.is_in_menu_flag = true
	start_button.pressed.connect(_on_start_pressed)
	setting_button.pressed.connect(setting_screen.open_modal)
	exit_button.pressed.connect(get_tree().quit)
	


func _on_start_pressed() -> void:
	SceneManager.transition_start(preload("uid://bvmp0x7rklevr")).finished.connect(
		SceneManager.change_scene_to_packed.bind(game_packed)
	)
	
