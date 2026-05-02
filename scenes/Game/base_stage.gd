extends Node2D
class_name BaseStage

signal door_travel_requested(next_stage_id:int, target_door_id:StringName)
signal dialogue_requested(dialogue_resource:DialogueResource, title:String)
signal dialogue_finished(title:String)

@export var doors:Array[GameDoor]
@export var dialogue_resource:DialogueResource


var player:PlayerComponent
var camera:Camera2D

func enter(spawn_door_id:StringName = &"", restore_saved_position:bool = false) -> void:
	_connect_doors()
	if restore_saved_position:
		lode_progress()
		return
	if spawn_door_id == &"":
		push_warning("BaseStage: entered without a door id; falling back to saved player position.")
		lode_progress()
		return
	player.global_position = get_spawn_position(spawn_door_id)


func snap_camera_to_player() -> void:
	if player == null or camera == null:
		return
	await get_tree().process_frame
	var host := camera.get_node_or_null("PhantomCameraHost") as PhantomCameraHost
	if host != null:
		host.force_snap_to_active_pcam()

func exit() -> void:
	SaveSystem.quick_save()
	queue_free()

func lode_progress() -> void:
	player.global_position = PlayerModule.instance.position


func get_spawn_position(door_id:StringName) -> Vector2:
	var door := get_door(door_id)
	if door == null:
		push_warning("BaseStage: door_id '%s' not found in %s" % [door_id, scene_file_path])
		return PlayerModule.instance.position
	return door.get_spawn_position()


func get_door(door_id:StringName) -> GameDoor:
	for door in doors:
		if door != null and door.get_door_id() == door_id:
			return door
	return null


func _connect_doors() -> void:
	for door in doors:
		if door != null and not door.door_activated.is_connected(_on_door_activated):
			door.door_activated.connect(_on_door_activated)


func _on_door_activated(_source_door_id:StringName, next_stage_id:int, target_door_id:StringName) -> void:
	door_travel_requested.emit(next_stage_id, target_door_id)
