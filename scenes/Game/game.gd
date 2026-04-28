extends Node2D

@export var stage_entered_transition:SceneTransition
@export var stage_exiteded_transition:SceneTransition

const StagePath := "res://scenes/Game/Stage/stage%d.tscn"

var current_stage:BaseStage
var current_stage_id:int = 1
var is_stage_changing:bool
var is_camera_pause_flag:bool
# Called when the node enters the scene tree for the first time.
@onready var player: PlayerComponent = $PlayerComponent
@onready var pause_screen: PauseScreen = $CanvasLayer/PauseScreen
@onready var setting_screen: SettingScreen = $CanvasLayer/SettingScreen
@onready var game_camera: Camera2D = $GameCamera
@onready var modular_balloon: ModularBalloon = $ModularBalloon

func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	connect_signals()
	
	lode_progress()
	change_stage(current_stage_id, &"", true)

func connect_signals() -> void:
	get_window().close_requested.connect(_on_close_requested)
	player.pause_pressed.connect(_on_pause_pressed)
	pause_screen.setting_pressed.connect(_on_pause_setting_pressed)

func lode_progress() -> void:
	current_stage_id = LevelModule.instance.current_level_id

func change_stage(next_stage_id:int, spawn_door_id:StringName = &"", restore_saved_position:bool = false) -> void:
	if is_stage_changing:
		return
	is_stage_changing = true
	var next_stage_scene := load(StagePath % [next_stage_id]) as PackedScene
	if next_stage_scene == null:
		push_error("Game: stage %d not found" % next_stage_id)
		is_stage_changing = false
		return
	var old_stage := current_stage
	if old_stage != null:
		await SceneManager.transition_start(stage_exiteded_transition).finished
		old_stage.exit()
	var next_stage := next_stage_scene.instantiate() as BaseStage
	add_child(next_stage)
	current_stage = next_stage
	current_stage_id = next_stage_id
	current_stage.player = player
	current_stage.camera = game_camera
	current_stage.door_travel_requested.connect(_on_stage_door_travel_requested)
	current_stage.enter(spawn_door_id, restore_saved_position)
	save_progress()
	await SceneManager.transition_start(stage_entered_transition,true).finished
	is_stage_changing = false


func save_progress() -> void:
	LevelModule.instance.current_level_id = current_stage_id
	PlayerModule.instance.position = player.global_position


func _on_stage_door_travel_requested(next_stage_id:int, target_door_id:StringName) -> void:
	change_stage(next_stage_id, target_door_id)

func _on_pause_pressed() -> void:
	if game_camera.process_mode == Node.PROCESS_MODE_INHERIT:
		game_camera.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		game_camera.process_mode = Node.PROCESS_MODE_INHERIT
	

func _on_close_requested() -> void:
	save_progress()
	modular_balloon.start()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE && event.pressed:
			if setting_screen.visible:
				setting_screen.close_modal()
			elif pause_screen.visible:
				pause_screen.close_modal()
			else:
				pause_screen.open_modal()


func _on_pause_setting_pressed() -> void:
	pause_screen.close_modal()
	setting_screen.open_modal()
