extends Node2D
class_name BaseStage

@export var doors:Array[GameDoor]

var player:PlayerComponent

func enter() -> void:
	pass

func exit() -> void:
	SaveSystem.quick_save()
	queue_free()
