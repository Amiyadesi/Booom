extends Control

@onready var animation_player: AnimationPlayer = $AnimationPlayer

@export var menu_packed:PackedScene
@export var game_packed:PackedScene
@export var window_manager_packed:PackedScene

func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MAXIMIZE_DISABLED,true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MINIMIZE_DISABLED,true)
	get_window().mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	SaveSystem.quick_load()
	animation_player.animation_finished.connect(on_intro_finished.unbind(1))


func on_intro_finished() -> void:
	if StatsModule.instance.is_in_game_flag == false:
		SceneManager.change_scene_to_packed(menu_packed)
	else:
		SceneManager.change_scene_to_packed(window_manager_packed, {"game_packed": game_packed})
