extends SceneTree

const AUDIO_CUES_PATH := "res://scripts/csharp/CoreOrgan/Audio/AudioCues.cs"
const GAME_PATH := "res://scripts/csharp/Game/Game.cs"
const PLAYER_COMPONENT_PATH := "res://scripts/csharp/EntityOrgan/Player/PlayerComponent.cs"
const LASER_BEAM_PATH := "res://scripts/csharp/ComponentOrgan/Combat/LaserBeam2D.cs"
const POLYGON_BOSS_AUDIO_HOOKS_PATH := "res://scripts/csharp/EntityOrgan/Boss/PolygonBossAudioHooks.cs"
const POLYGON_BOSS_SCENE_PATH := "res://scenes/EntityOrgan/Boss/polygon_boss.tscn"
const POLYGON_BOSS_SCRIPT_PATH := "res://scenes/EntityOrgan/Boss/polygon_boss.gd"
const FRAGILE_OBSTACLE_PATH := "res://scripts/csharp/StageOrgan/Obstacles/FragileObstacle2D.cs"
const MODULAR_BALLOON_SCENE := "res://addons/dialogue_manager/modify_test/modular_balloon.tscn"
const SHADER_BUTTON_SCRIPT := "res://scenes/UIorgan/ShaderButton/shader_button.gd"

const REQUIRED_CUES := [
	"LaserUnlock",
	"PlayerLaserShot",
	"PlayerLaserShutdown",
	"PlayerLaserLoop",
	"PlayerCameraPauseLoop",
	"PlayerJump",
	"PlayerLand",
	"PlayerFootstepMetal01",
	"PlayerFootstepMetal02",
	"PlayerFootstepMetal03",
	"PlayerFootstepMetal04",
	"LabAmbientLoop",
	"SqueezePressureLoop",
	"BossAppear",
	"BossPreAttack",
	"BossDash",
	"BossLaser",
	"BossDeath1",
	"BossDeath2",
	"DialogueTypewriter",
	"UiButtonPress",
	"UiButtonHover",
]

const REQUIRED_AUDIO_PATHS := [
	"res://assets/sfx/laser_unlock.wav",
	"res://assets/sfx/player_laser_shot.wav",
	"res://assets/sfx/player_laser_shotdown.wav",
	"res://assets/sfx/laser_loop.wav",
	"res://assets/sfx/player_camera_stop.wav",
	"res://assets/sfx/player/player_jump.wav",
	"res://assets/sfx/player/player_land.wav",
	"res://assets/sfx/player/footsteps/metal_step_01.wav",
	"res://assets/sfx/player/footsteps/metal_step_02.wav",
	"res://assets/sfx/player/footsteps/metal_step_03.wav",
	"res://assets/sfx/player/footsteps/metal_step_04.wav",
	"res://assets/sfx/ambient/lab_ambient_loop.wav",
	"res://assets/sfx/ambient/squeeze_pressure.wav",
	"res://assets/sfx/polygon_boss/boss_appear.wav",
	"res://assets/sfx/polygon_boss/pre_attack.wav",
	"res://assets/sfx/polygon_boss/boss_dash.wav",
	"res://assets/sfx/polygon_boss/boss_laser.wav",
	"res://assets/sfx/polygon_boss/boss_death1.wav",
	"res://assets/sfx/polygon_boss/boss_death2.wav",
	"res://assets/sfx/ui/dialogue_typewriter.wav",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_audio_cues_source_contract(failures)
	_test_polygon_boss_audio_hooks_contract(failures)
	_test_audio_resources_load(failures)
	_test_no_string_soundmanager_calls(failures)
	_test_ui_button_volume_contract(failures)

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
	_expect(source.contains("IsLoopPlaying"), failures, "AudioCues should expose IsLoopPlaying for keyed sustained sounds.")
	_expect(source.contains("PlayFootstepMetal"), failures, "AudioCues should expose a randomized metal footstep helper.")
	_expect(source.contains("PlayPlayerJump") and source.contains("PlayPlayerLand"), failures, "AudioCues should expose dedicated jump and land helpers.")
	_expect(source.contains("0.78") and source.contains("0.88"), failures, "Metal footsteps should play pitched down for a duller plate step.")
	_expect(source.contains("MusicCue") and source.contains("CrossfadeBgm"), failures, "AudioCues should expose BGM cues and crossfade helpers.")
	_expect(source.contains("PlayerCameraPauseLoopKey"), failures, "AudioCues should name the sustained camera pause loop.")
	_expect(not source.contains("LoopMode"), failures, "AudioCues should not rely on import/resource loop flags; code controls sustained cue restart.")
	_expect(source.contains("player.Finished") and source.contains("LoopPlayers.TryGetValue(key"), failures, "AudioCues should restart sustained loop players if the imported stream still finishes once.")
	_expect(source.contains("fadeInSeconds") and source.contains("fadeOutSeconds"), failures, "AudioCues loop helpers should support fade in/out.")
	_expect(source.contains("LoopPlayback") and source.contains("CancelLoopFade") and source.contains("Generation"), failures, "AudioCues should keep one loop owner per key and guard fade-out callbacks so rapid stop/start cannot stack audio.")
	_expect(source.contains("NathanHoad.SoundManager"), failures, "AudioCues should use the existing C# SoundManager backend.")
	_expect(source.contains("UiButtonPressVolumeDb = -9.0f") and source.contains("UiButtonHoverVolumeDb = -13.0f"), failures, "AudioCues UI button helpers should lower press/hover volume.")
	_expect(source.contains("player.VolumeDb += UiButtonPressVolumeDb") and source.contains("player.VolumeDb += UiButtonHoverVolumeDb"), failures, "AudioCues should apply UI button attenuation to the returned player.")
	var game_source := _read_text(GAME_PATH)
	var player_source := _read_text(PLAYER_COMPONENT_PATH)
	var laser_source := _read_text(LASER_BEAM_PATH)
	var balloon_scene := _read_text(MODULAR_BALLOON_SCENE)
	_expect(game_source.contains("PlayerCameraPauseLoop") and game_source.contains("PlayerCameraPauseLoopKey") and game_source.contains("force_camera_pause"), failures, "Game should start/stop the camera pause loop from the actual camera pause state.")
	_expect(game_source.contains("_cameraPauseAudioActive") and game_source.contains("SetCameraPauseAudioActive"), failures, "Game should only start/stop camera pause audio when the pause state actually changes.")
	_expect(game_source.contains("StopDeathTransientLoops"), failures, "Game death handling should stop transient player loops without cancelling an active camera pause.")
	_expect(not game_source.contains("StopAllGameplayLoopsForDeath"), failures, "Game death handling should no longer force camera pause off during revive.")
	_expect(player_source.contains("AudioCues.StartLoop(AudioCue.PlayerLaserLoop, AudioCues.PlayerLaserLoopKey);"), failures, "PlayerComponent should keep the laser loop alive while the laser input is held.")
	_expect(player_source.contains("SetPlayerLaserActive(true, false)") and player_source.contains("SetPlayerLaserActive(false, false)"), failures, "Player laser demo should suppress normal laser edge one-shots so dialogue animation cannot replay shot/shutdown cues.")
	_expect(player_source.contains("if (!_laserDemoActive)") and player_source.contains("SetPlayerLaserActive(false);"), failures, "Dialogue input lock should not fight an authored laser demo by closing and reopening the laser each frame.")
	_expect(player_source.contains("TickFootstepAudio") and player_source.contains("AudioCues.PlayFootstepMetal"), failures, "PlayerComponent should trigger metal footsteps from grounded movement.")
	_expect(player_source.contains("JumpComponent.SignalName.jumped") and player_source.contains("JumpComponent.SignalName.landed"), failures, "PlayerComponent should hook jump and land audio from JumpComponent signals.")
	_expect(player_source.contains("AudioCues.PlayPlayerJump") and player_source.contains("AudioCues.PlayPlayerLand"), failures, "PlayerComponent should play dedicated jump and land cues.")
	_expect(player_source.contains("StopFootstepAudio") and player_source.contains("StopMovementAudio"), failures, "PlayerComponent should stop active footsteps when movement audio is no longer valid.")
	_expect(player_source.contains("InputComponent") and player_source.contains("get_direction().X"), failures, "Footsteps should require active horizontal movement input, not just residual velocity.")
	_expect(player_source.contains("CanPlayMovementAudio") and player_source.contains("!is_dead") and player_source.contains("IsOnFloor()"), failures, "Footsteps should only play while alive and grounded.")
	_expect(not player_source.contains("AudioCues.Play(AudioCue.PlayerCamera"), failures, "PlayerComponent should not one-shot the camera pause sound before Game knows whether Q paused or unpaused the camera.")
	_expect(player_source.contains("ConnectIfNeeded") and not player_source.contains("dialogueManager.Connect(\"dialogue_started\""), failures, "PlayerComponent should guard dialogue and movement audio signal connections against duplicate subscription.")
	_expect(laser_source.contains("CanApplyOverlappingHits") and laser_source.contains("Monitoring") and laser_source.contains("_isClosing"), failures, "LaserBeam2D should not call GetOverlappingAreas while monitoring is off or the close tween is only visual.")
	_expect(laser_source.find("CanApplyOverlappingHits") < laser_source.find("GetOverlappingAreas"), failures, "LaserBeam2D should guard overlap queries before calling GetOverlappingAreas.")
	_expect(balloon_scene.contains("dialogue_typewriter.wav"), failures, "Mainline ModularBalloon should use a real typewriter wav resource instead of the default generator-only sound.")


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


func _test_ui_button_volume_contract(failures: Array[String]) -> void:
	var source := _read_text(SHADER_BUTTON_SCRIPT)
	_expect(source.contains("BUTTON_PRESS_VOLUME_DB := -9.0") and source.contains("BUTTON_HOVER_VOLUME_DB := -13.0"), failures, "ShaderButton should keep quieter press/hover volume constants.")
	_expect(source.contains("SoundManager.play_ui_sound(stream)") and source.contains("player.volume_db += BUTTON_PRESS_VOLUME_DB"), failures, "ShaderButton press sound should attenuate the returned UI player.")
	_expect(source.contains("player.volume_db += BUTTON_HOVER_VOLUME_DB"), failures, "ShaderButton hover sound should attenuate the returned UI player.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
