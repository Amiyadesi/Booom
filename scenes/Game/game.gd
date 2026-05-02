extends Node2D

@export var stage_entered_transition:SceneTransition
@export var stage_exiteded_transition:SceneTransition

const StagePath := "res://scenes/Game/Stage/stage%d.tscn"
const GLOBAL_DIALOGUE_RESOURCE := preload("res://addons/dialogue_manager/dialogue_file/global.dialogue")
const BASE_GAME_WINDOW_SIZE := Vector2i(1280, 720)

var current_stage:BaseStage
var current_stage_id:int = 1
var is_stage_changing:bool
var is_camera_pause_flag:bool
var is_player_reviving:bool
var _active_stage_dialogue_title:String
var _game_entry_dialogue_checked: bool = false
# Called when the node enters the scene tree for the first time.
@onready var player: PlayerComponent = $PlayerComponent
@onready var pause_screen: PauseScreen = $CanvasLayer/PauseScreen
@onready var setting_screen: SettingScreen = $CanvasLayer/SettingScreen
@onready var game_camera: Camera2D = $GameCamera
@onready var modular_balloon: ModularBalloon = $ModularBalloon
@onready var window_bounds_manager: WindowBoundsManager = $WindowBoundsManager
@onready var ctr: ColorRect = %CTR

func _ready() -> void:
	add_to_group("game")
	get_tree().set_auto_accept_quit(false)
	if is_running_in_managed_window():
		window_bounds_manager.capture_base_window()
	else:
		window_bounds_manager.animate_from_screen_cover_to_base_window(BASE_GAME_WINDOW_SIZE)
	StatsModule.instance.is_in_game_flag = true
	_mark_active_session_unclean()
	connect_signals()
	lode_progress()
	window_bounds_manager.set_level_id(current_stage_id)
	change_stage(current_stage_id, &"", true)



func connect_signals() -> void:
	var game_window := get_window()
	if not game_window.close_requested.is_connected(_on_close_requested):
		game_window.close_requested.connect(_on_close_requested)
	player.pause_pressed.connect(_on_pause_pressed)
	player.died.connect(_on_player_died)
	pause_screen.setting_pressed.connect(_on_pause_setting_pressed)


func is_running_in_managed_window() -> bool:
	var manager := get_tree().get_first_node_in_group(&"window_manager")
	if manager == null or not manager.has_method("get_window_by_id"):
		return false
	return manager.call("get_window_by_id", &"game") == get_window()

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
	window_bounds_manager.set_level_id(current_stage_id)
	current_stage.player = player
	current_stage.camera = game_camera
	current_stage.door_travel_requested.connect(_on_stage_door_travel_requested)
	current_stage.dialogue_requested.connect(_on_stage_dialogue_requested)
	current_stage.enter(spawn_door_id, restore_saved_position)
	current_stage.snap_camera_to_player()
	save_progress()
	await SceneManager.transition_start(stage_entered_transition,true).finished
	is_stage_changing = false
	_play_game_entry_dialogue_once()


func save_progress() -> void:
	LevelModule.instance.current_level_id = current_stage_id
	PlayerModule.instance.position = player.global_position


func _mark_active_session_unclean() -> void:
	StatsModule.instance.clean_exit = false
	SaveSystem.save_global()


func _play_game_entry_dialogue_once() -> void:
	if _game_entry_dialogue_checked or not LevelModule.instance.has_seen_stage_intro(1):
		return
	_game_entry_dialogue_checked = true
	var title := "error_quit" if StatsModule.instance.had_unclean_exit() else "open_game"
	modular_balloon.start(GLOBAL_DIALOGUE_RESOURCE, title)


func _on_stage_door_travel_requested(next_stage_id:int, target_door_id:StringName) -> void:
	change_stage(next_stage_id, target_door_id)


func _on_stage_dialogue_requested(dialogue_resource:DialogueResource, title:String) -> void:
	_active_stage_dialogue_title = title
	modular_balloon.dialogue_ended.connect(_on_stage_dialogue_ended, Object.CONNECT_ONE_SHOT)
	modular_balloon.start(dialogue_resource, title)


func _on_stage_dialogue_ended() -> void:
	current_stage.dialogue_finished.emit(_active_stage_dialogue_title)
	_active_stage_dialogue_title = ""


func _on_player_died() -> void:
	if is_player_reviving:
		return
	is_player_reviving = true
	player.can_pause = false
	PlayerModule.instance.death_count += 1
	var should_play_first_revive_dialogue := PlayerModule.instance.death_count == 1
	await player.play_death_and_revive(PlayerModule.instance.position)
	player.can_pause = true
	if should_play_first_revive_dialogue:
		modular_balloon.start(GLOBAL_DIALOGUE_RESOURCE, "revive")
	is_player_reviving = false


func _on_pause_pressed() -> void:
	# 普通玩家输入只走这里；Boss 三阶段封印期间不允许切换相机暂停。
	if player.can_use_camera_pause() == false:
		force_camera_pause(false)
		return
	force_camera_pause(game_camera.process_mode == Node.PROCESS_MODE_INHERIT)


func force_camera_pause(paused: bool) -> void:
	var tween := create_tween()
	if paused:
		game_camera.process_mode = Node.PROCESS_MODE_DISABLED
		tween.tween_property(ctr.material, "shader_parameter/alpha", 1, 0.3)
	else:
		game_camera.process_mode = Node.PROCESS_MODE_INHERIT
		tween.tween_property(ctr.material, "shader_parameter/alpha", 0.0, 0.3)


func seal_camera_pause(seconds: float) -> void:
	# Boss 冲击波调用：强制解除当前暂停，并在一段时间内禁止再次暂停相机。
	force_camera_pause(false)
	if player != null and player.has_method("seal_camera_pause"):
		player.call("seal_camera_pause", seconds)



func _on_close_requested() -> void:
	save_progress()
	if current_stage == null or current_stage.dialogue_resource == null:
		return
	modular_balloon.start(current_stage.dialogue_resource, "global/close_win")




func _on_pause_setting_pressed() -> void:
	pause_screen.close_modal()
	setting_screen.open_modal()
