class_name GameDoor
extends Area2D

signal door_actived(next_stage_id:int)

@export_range(1,10) var next_stage:int
var is_player_in_flag:bool
var is_in_transition_flag:bool

@onready var button_sprite: Sprite2D = $ButtonSprite
@onready var door_animated_sprite_2d: AnimatedSprite2D = $DoorAnimatedSprite2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	body_entered.connect(func(_body): 
		is_player_in_flag=true
		button_sprite.show()
		)
	body_exited.connect(func(_body): 
		is_player_in_flag=false
		button_sprite.hide()
		)


func _unhandled_key_input(event: InputEvent) -> void:
	if !is_player_in_flag: return
	
	if event.is_action_pressed("interact") && is_in_transition_flag == false:
		door_animated_sprite_2d.play("door_open")
		is_in_transition_flag = true
		door_actived.emit(next_stage)
		
