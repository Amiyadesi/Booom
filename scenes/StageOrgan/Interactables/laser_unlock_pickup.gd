extends Area2D
class_name LaserUnlockPickup

signal laser_unlocked(player: Node)

const LASER_UNLOCK_AUDIO_NOTE := "AudioCue.LaserUnlock"
const LASER_UNLOCK_STREAM := preload("uid://b03m32npujr3g")
const LASER_UNLOCK_KEY := "laser_unlocked"

@export var dialogue_title: String = "laser_unlock"
@export var float_amplitude: float = 7.0
@export var float_seconds: float = 1.8
@export var collect_shrink_seconds: float = 0.18

var _player_in_range: Node
var _collected := false
var _base_visual_y := 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var core_visual: Polygon2D = $VisualRoot/Core
@onready var prompt: CanvasItem = $Prompt
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_base_visual_y = visual_root.position.y
	prompt.hide()
	monitoring = true
	monitorable = true


func _process(delta: float) -> void:
	if _collected:
		return
	var period := maxf(float_seconds, 0.01)
	var pulse := sin(Time.get_ticks_msec() / 1000.0 * TAU / period)
	visual_root.position.y = _base_visual_y + pulse * float_amplitude
	visual_root.rotation += delta * 0.35
	core_visual.rotation -= delta * 1.15


func _on_body_entered(body: Node) -> void:
	if _collected or not _is_player(body):
		return
	_player_in_range = body
	prompt.show()


func _on_body_exited(body: Node) -> void:
	if body != _player_in_range:
		return
	_player_in_range = null
	prompt.hide()


func _unhandled_input(event: InputEvent) -> void:
	if _collected or _player_in_range == null:
		return
	if event.is_action_pressed("interact"):
		_collect()


func _collect() -> void:
	if _collected:
		return
	_collected = true
	prompt.hide()
	monitoring = false
	monitorable = false
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)

	var player := _player_in_range
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("unlock_laser"):
		player.call("unlock_laser")
	else:
		_persist_laser_unlock_flag()

	_play_unlock_audio()
	laser_unlocked.emit(player)
	_request_stage_dialogue(dialogue_title)
	visual_root.scale = Vector2.ZERO
	modulate.a = 0.0
	queue_free()


func _persist_laser_unlock_flag() -> void:
	if PlayerModule.instance == null:
		PlayerModule.new()
	PlayerModule.instance.custom[LASER_UNLOCK_KEY] = true


func _play_unlock_audio() -> void:
	var audio := AudioStreamPlayer.new()
	audio.stream = LASER_UNLOCK_STREAM
	get_tree().root.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


func _request_stage_dialogue(title: String) -> void:
	if title.is_empty():
		return
	var current_scene: Node = get_tree().current_scene
	if current_scene == null:
		return
	var current_stage: Object = current_scene.get("current_stage") as Object
	if current_stage == null:
		return
	if not current_stage.has_signal("dialogue_requested"):
		return
	current_stage.emit_signal("dialogue_requested", current_stage.get("dialogue_resource"), title)


func _is_player(body: Node) -> bool:
	return body != null and (body.is_in_group("player") or body is CharacterBody2D)
