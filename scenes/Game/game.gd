extends Node2D

@export var stage_entered_transition:SceneTransition
@export var stage_exiteded_transition:SceneTransition

const StagePath := "res://scenes/Game/Stage/stage%d.tscn"

var current_stage:BaseStage
var current_stage_id:int = 1
# Called when the node enters the scene tree for the first time.
@onready var player: PlayerComponent = $PlayerComponent

func _ready() -> void:
	current_stage_id = LevelModule.instance.current_level_id
	change_stage(current_stage_id)

func change_stage(next_stage_id:int) -> void:
	var next_stage :BaseStage= load(StagePath % [next_stage_id]).instantiate()
	SceneManager.transition_start(stage_exiteded_transition).finished.connect(
		func():
			current_stage.exit()
	)
	add_child(next_stage)
	current_stage = next_stage
	current_stage_id = next_stage_id
	current_stage.player = player
	current_stage.enter()
	SceneManager.transition_start(stage_entered_transition,true)
	
