extends Control

@export var game_packed:PackedScene
@export var window_manager_packed:PackedScene

@onready var start_button: ShaderButton = $ButtonLayer/StartButton
@onready var setting_button: ShaderButton = $ButtonLayer/SettingButton
@onready var exit_button: ShaderButton = $ButtonLayer/ExitButton
@onready var setting_screen: SettingScreen = $SettingScreen
@onready var thank_screen: ThankScreen = $ThankScreen
@onready var modular_balloon: ModularBalloon = $ModularBalloon
@onready var button_layer: Control = $ButtonLayer



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	
	setting_screen.is_in_menu_flag = true
	start_button.pressed.connect(_on_start_pressed)
	setting_button.pressed.connect(setting_screen.open_modal)
	setting_screen.thanks_requested.connect(_on_setting_thanks_requested)
	thank_screen.return_requested.connect(_on_thank_return_requested)
	exit_button.pressed.connect(get_tree().quit)
	#modular_balloon.start(preload("uid://dekvx88jbay0e"),"close_win")



func _on_start_pressed() -> void:
	StatsModule.instance.is_in_game_flag = true
	SceneManager.transition_start(preload("uid://bvmp0x7rklevr")).finished.connect(
		func() -> void:
			SceneManager.change_scene_to_packed(window_manager_packed, {"game_packed": game_packed})
	)

func _on_thank_return_requested() -> void:
	var close_tween := thank_screen.close_modal()
	if close_tween != null:
		await close_tween.finished
	setting_screen.open_modal()

func _on_setting_thanks_requested() -> void:
	var close_tween := setting_screen.close_modal()
	if close_tween != null:
		await close_tween.finished
	thank_screen.open_modal()
	
