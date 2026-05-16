extends Node

@export var dialogue_label_path: NodePath = NodePath("../Balloon/Margin/VBox/DialogueLabel")
@export var typing_sound: AudioStream
@export_range(0.5, 2.0, 0.1) var default_pitch := 0.72
@export_range(0.0, 0.3, 0.05) var pitch_variance := 0.06
@export_range(1, 8, 1) var sound_interval := 2

var _audio_player: AudioStreamPlayer


func _ready() -> void:
	_audio_player = AudioStreamPlayer.new()
	_audio_player.stream = typing_sound
	add_child(_audio_player)
	var dialogue_label := get_node_or_null(dialogue_label_path)
	if dialogue_label != null and dialogue_label.has_signal("spoke"):
		dialogue_label.connect("spoke", Callable(self, "_on_spoke"))


func _on_spoke(letter: String, letter_index: int, _speed: float) -> void:
	if not _should_play_sound(letter, letter_index):
		return
	if not is_instance_valid(_audio_player) or typing_sound == null:
		return
	_audio_player.pitch_scale = clampf(default_pitch + randf_range(-pitch_variance, pitch_variance), 0.1, 4.0)
	_audio_player.play()


func _should_play_sound(letter: String, letter_index: int) -> bool:
	if letter in [" ", ".", ",", "!", "?", "\n", "，", "。", "！", "？"]:
		return false
	return letter_index % sound_interval == 0
