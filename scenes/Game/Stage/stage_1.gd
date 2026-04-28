extends BaseStage

@onready var phantom_camera_2d: PhantomCamera2D = $CameraZone/PhantomCamera2D
@export var dialogue_resource:DialogueResource
@onready var walk_edge_area: Area2D = $Mechanism/WalkEdgeArea

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	walk_edge_area.body_entered.connect(_on_walk_edge_entered)

func enter(spawn_door_id:StringName = &"", restore_saved_position:bool = false) -> void:
	super.enter(spawn_door_id, restore_saved_position)
	phantom_camera_2d.follow_target = player
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_walk_edge_entered() -> void:
	pass
