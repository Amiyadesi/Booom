extends BaseStage

@onready var phantom_camera_2d: PhantomCamera2D = $CameraZone/PhantomCamera2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

func enter(spawn_door_id:StringName = &"", restore_saved_position:bool = false) -> void:
	super.enter(spawn_door_id, restore_saved_position)
	phantom_camera_2d.follow_target = player


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
