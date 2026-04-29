extends BaseStage

const STAGE_LEVEL_ID := 1
const WALK_EDGE_CHECKPOINT_ID := &"walk_edge"
const START_DIALOGUE_TITLE := "start"
const WALK_EDGE_DIALOGUE_TITLE := "walk_edge"

@onready var phantom_camera_2d: PhantomCamera2D = $CameraZone/PhantomCamera2D
@onready var walk_edge_area: Area2D = $Mechanism/WalkEdgeArea
@onready var ani_mark_point: Marker2D = $AniMarkPoint

var _walk_edge_dialogue_active := false
var _first_entry_dialogue_active := false


func _ready() -> void:
	walk_edge_area.body_entered.connect(_on_walk_edge_entered)
	dialogue_finished.connect(_on_dialogue_finished)


func enter(spawn_door_id:StringName = &"", restore_saved_position:bool = false) -> void:
	super.enter(spawn_door_id, restore_saved_position)
	phantom_camera_2d.follow_target = player
	if not LevelModule.instance.has_seen_stage_intro(STAGE_LEVEL_ID):
		_run_first_entry_sequence()

func start_ani() -> void:
	player.animation_component.play(&"start", AnimationComponent.Priority.INTRO, true)


func _run_first_entry_sequence() -> void:
	_first_entry_dialogue_active = true
	player.can_pause = false
	_set_player_input_enabled(false)
	_set_player_gravity_enabled(false)
	player.global_position = ani_mark_point.global_position
	player.velocity = Vector2.ZERO
	if player.animation_component.play(&"start", AnimationComponent.Priority.INTRO, true):
		await player.animation_component.animation_finished
	_set_player_gravity_enabled(true)
	dialogue_requested.emit(dialogue_resource, "start")

func _on_walk_edge_entered(body: Node2D) -> void:
	if body != player:
		return
	call_deferred("_try_request_walk_edge_dialogue")


func _try_request_walk_edge_dialogue() -> void:
	if _walk_edge_dialogue_active:
		return
	if LevelModule.instance.get_checkpoint_trigger_count(STAGE_LEVEL_ID, WALK_EDGE_CHECKPOINT_ID) != 1:
		return
	_walk_edge_dialogue_active = true
	player.freeze()
	player.can_pause = false
	dialogue_requested.emit(dialogue_resource, "walk_edge")


func _on_dialogue_finished(title: String) -> void:
	match title:
		START_DIALOGUE_TITLE:
			_finish_first_entry_dialogue()
		WALK_EDGE_DIALOGUE_TITLE:
			_finish_walk_edge_dialogue()


func _finish_first_entry_dialogue() -> void:
	if not _first_entry_dialogue_active:
		return
	_first_entry_dialogue_active = false
	LevelModule.instance.mark_stage_intro_seen(STAGE_LEVEL_ID)
	player.can_pause = true
	_set_player_input_enabled(true)


func _finish_walk_edge_dialogue() -> void:
	_walk_edge_dialogue_active = false
	player.can_pause = true
	player.set_paused(false)


func _set_player_input_enabled(enabled: bool) -> void:
	var input := player.get_component(InputComponent) as InputComponent
	input.enabled = enabled


func _set_player_gravity_enabled(enabled: bool) -> void:
	var gravity := player.get_component(GravityComponent) as GravityComponent
	gravity.enabled = enabled
