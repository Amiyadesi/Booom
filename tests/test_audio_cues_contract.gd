extends SceneTree

const AUDIO_CUES_PATH := "res://scripts/csharp/CoreOrgan/Audio/AudioCues.cs"
const POLYGON_BOSS_AUDIO_HOOKS_PATH := "res://scripts/csharp/EntityOrgan/Boss/PolygonBossAudioHooks.cs"
const POLYGON_BOSS_SCENE_PATH := "res://scenes/EntityOrgan/Boss/polygon_boss.tscn"
const POLYGON_BOSS_SCRIPT_PATH := "res://scenes/EntityOrgan/Boss/polygon_boss.gd"
const FRAGILE_OBSTACLE_PATH := "res://scripts/csharp/StageOrgan/Obstacles/FragileObstacle2D.cs"

const REQUIRED_CUES := [
	"LaserUnlock",
	"PlayerLaserShot",
	"PlayerLaserShutdown",
	"PlayerLaserLoop",
	"PlayerCameraStop",
	"BossAppear",
	"BossPreAttack",
	"BossDash",
	"BossLaser",
	"BossDeath1",
	"BossDeath2",
]

const REQUIRED_AUDIO_PATHS := [
	"res://assets/sfx/laser_unlock.wav",
	"res://assets/sfx/player_laser_shot.wav",
	"res://assets/sfx/player_laser_shotdown.wav",
	"res://assets/sfx/laser_loop.wav",
	"res://assets/sfx/player_camera_stop.wav",
	"res://assets/sfx/polygon_boss/boss_appear.wav",
	"res://assets/sfx/polygon_boss/pre_attack.wav",
	"res://assets/sfx/polygon_boss/boss_dash.wav",
	"res://assets/sfx/polygon_boss/boss_laser.wav",
	"res://assets/sfx/polygon_boss/boss_death1.wav",
	"res://assets/sfx/polygon_boss/boss_death2.wav",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_audio_cues_source_contract(failures)
	_test_polygon_boss_audio_hooks_contract(failures)
	_test_audio_resources_load(failures)
	_test_no_string_soundmanager_calls(failures)

	if failures.is_empty():
		print("AUDIO_CUES_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_audio_cues_source_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(AUDIO_CUES_PATH), failures, "AudioCues C# helper should exist.")
	var source := _read_text(AUDIO_CUES_PATH)
	for cue in REQUIRED_CUES:
		_expect(source.contains(cue), failures, "AudioCues should declare cue %s." % cue)
	_expect(source.contains("StartLoop"), failures, "AudioCues should expose StartLoop for sustained sounds.")
	_expect(source.contains("StopLoop"), failures, "AudioCues should expose StopLoop for sustained sounds.")
	_expect(source.contains("NathanHoad.SoundManager"), failures, "AudioCues should use the existing C# SoundManager backend.")


func _test_polygon_boss_audio_hooks_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(POLYGON_BOSS_AUDIO_HOOKS_PATH), failures, "PolygonBoss C# audio hook should exist.")
	var hook_source := _read_text(POLYGON_BOSS_AUDIO_HOOKS_PATH)
	_expect(hook_source.contains("AudioCues.Play(AudioCue.BossAppear"), failures, "PolygonBoss audio hook should play BossAppear through AudioCues.")
	_expect(hook_source.contains("AudioCues.Play(AudioCue.BossPreAttack"), failures, "PolygonBoss audio hook should play BossPreAttack through AudioCues.")
	_expect(hook_source.contains("AudioCues.Play(AudioCue.BossDash"), failures, "PolygonBoss audio hook should play BossDash through AudioCues.")
	_expect(hook_source.contains("AudioCues.Play(AudioCue.BossLaser"), failures, "PolygonBoss audio hook should play BossLaser through AudioCues.")
	_expect(hook_source.contains("AudioCues.Play(AudioCue.BossDeath1"), failures, "PolygonBoss audio hook should play BossDeath1 through AudioCues.")
	_expect(hook_source.contains("AudioCues.Play(AudioCue.BossDeath2"), failures, "PolygonBoss audio hook should play BossDeath2 through AudioCues.")

	var boss_scene := _read_text(POLYGON_BOSS_SCENE_PATH)
	_expect(boss_scene.contains("PolygonBossAudioHooks.cs"), failures, "PolygonBoss scene should attach the C# audio hook.")

	var boss_source := _read_text(POLYGON_BOSS_SCRIPT_PATH)
	for signal_name in ["boss_appeared", "boss_pre_attack", "boss_dash_started", "boss_laser_started", "boss_death_started"]:
		_expect(boss_source.contains("signal %s" % signal_name), failures, "PolygonBoss should expose %s for the audio hook." % signal_name)


func _test_audio_resources_load(failures: Array[String]) -> void:
	for path in REQUIRED_AUDIO_PATHS:
		_expect(ResourceLoader.exists(path), failures, "Audio resource should exist: %s" % path)
		var stream := load(path)
		_expect(stream is AudioStream, failures, "Audio resource should load as AudioStream: %s" % path)


func _test_no_string_soundmanager_calls(failures: Array[String]) -> void:
	var fragile_source := _read_text(FRAGILE_OBSTACLE_PATH)
	_expect(not fragile_source.contains("public string destroy_sound"), failures, "FragileObstacle2D should not expose destroy_sound as a string.")
	_expect(fragile_source.contains("public AudioStream? destroy_sound"), failures, "FragileObstacle2D should pass an AudioStream to SoundManager.PlaySound.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
