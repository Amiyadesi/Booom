using System.Collections.Generic;
using Godot;

public enum AudioCue
{
    LaserUnlock,
    PlayerLaserShot,
    PlayerLaserShutdown,
    PlayerLaserLoop,
    PlayerCameraPauseLoop,
    PlayerDash,
    PlayerAttack,
    PlayerHurt,
    PlayerDeath,
    PlayerJump,
    PlayerLand,
    PlayerFootstepMetal01,
    PlayerFootstepMetal02,
    PlayerFootstepMetal03,
    PlayerFootstepMetal04,
    EyePlatformTeleport,
    WindowResize,
    WindowAlignSuccess,
    Checkpoint,
    Phase3Flash,
    LabAmbientLoop,
    SqueezePressureLoop,
    BossAppear,
    BossPreAttack,
    BossDash,
    BossLaser,
    BossDeath1,
    BossDeath2,
    DialogueTypewriter,
    UiButtonPress,
    UiButtonHover,
}

public enum MusicCue
{
    Menu,
    Stage,
    Boss,
    Chase,
    FinalBoss,
}

public static class AudioCues
{
    public const string PlayerLaserLoopKey = "player_laser";
    public const string PlayerCameraPauseLoopKey = "player_camera_pause";
    public const string LabAmbientLoopKey = "lab_ambient";
    public const string SqueezePressureLoopKey = "squeeze_pressure";
    private const float SilenceVolumeDb = -60.0f;
    private const float EyePlatformTeleportVolumeDb = -12.0f;
    public const float UiButtonPressVolumeDb = -9.0f;
    public const float UiButtonHoverVolumeDb = -13.0f;
    private const string LoopHostName = "AudioCueLoopHost";

    private static readonly Dictionary<AudioCue, string> CuePaths = new()
    {
        [AudioCue.LaserUnlock] = "uid://b03m32npujr3g",
        [AudioCue.PlayerLaserShot] = "uid://le06niywo5ek",
        [AudioCue.PlayerLaserShutdown] = "uid://dn4vbpixjil6c",
        [AudioCue.PlayerLaserLoop] = "uid://bxe356lyycvam",
        [AudioCue.PlayerCameraPauseLoop] = "uid://wfojt3cl2l6y",
        [AudioCue.PlayerDash] = "res://assets/sfx/player/player_dash.wav",
        [AudioCue.PlayerAttack] = "res://assets/sfx/player/player_attack.wav",
        [AudioCue.PlayerHurt] = "res://assets/sfx/player/player_hurt.wav",
        [AudioCue.PlayerDeath] = "res://assets/sfx/player/player_death.wav",
        [AudioCue.PlayerJump] = "res://assets/sfx/player/player_jump.wav",
        [AudioCue.PlayerLand] = "res://assets/sfx/player/player_land.wav",
        [AudioCue.PlayerFootstepMetal01] = "res://assets/sfx/player/footsteps/metal_step_01.wav",
        [AudioCue.PlayerFootstepMetal02] = "res://assets/sfx/player/footsteps/metal_step_02.wav",
        [AudioCue.PlayerFootstepMetal03] = "res://assets/sfx/player/footsteps/metal_step_03.wav",
        [AudioCue.PlayerFootstepMetal04] = "res://assets/sfx/player/footsteps/metal_step_04.wav",
        [AudioCue.EyePlatformTeleport] = "res://assets/sfx/stage/eye_platform_teleport.wav",
        [AudioCue.WindowResize] = "res://assets/sfx/stage/window_resize.wav",
        [AudioCue.WindowAlignSuccess] = "res://assets/sfx/stage/window_align_success.wav",
        [AudioCue.Checkpoint] = "res://assets/sfx/stage/checkpoint.wav",
        [AudioCue.Phase3Flash] = "res://assets/sfx/stage/phase3_flash.wav",
        [AudioCue.LabAmbientLoop] = "res://assets/sfx/ambient/lab_ambient_loop.wav",
        [AudioCue.SqueezePressureLoop] = "res://assets/sfx/ambient/squeeze_pressure.wav",
        [AudioCue.BossAppear] = "uid://vxu7ayns25hn",
        [AudioCue.BossPreAttack] = "uid://cmehoyw4nuaw5",
        [AudioCue.BossDash] = "uid://cnb33yfy06cd8",
        [AudioCue.BossLaser] = "uid://b6ap0ruphb47q",
        [AudioCue.BossDeath1] = "uid://0ti2a3psendy",
        [AudioCue.BossDeath2] = "uid://b0e3h7wovmcc",
        [AudioCue.DialogueTypewriter] = "res://assets/sfx/ui/dialogue_typewriter.wav",
        [AudioCue.UiButtonPress] = "res://assets/sfx/ui/button_press.wav",
        [AudioCue.UiButtonHover] = "res://assets/sfx/ui/button_hover.wav",
    };

    private static readonly Dictionary<MusicCue, string> MusicPaths = new()
    {
        [MusicCue.Menu] = "res://assets/music/bg-ambient.mp3",
        [MusicCue.Stage] = "res://assets/music/bg-ambient.mp3",
        [MusicCue.Boss] = "res://assets/music/poly boss.mp3",
        [MusicCue.Chase] = "res://assets/music/final boss.mp3",
        [MusicCue.FinalBoss] = "res://assets/music/final boss.mp3",
    };

    private static readonly AudioCue[] MetalFootstepCues =
    {
        AudioCue.PlayerFootstepMetal01,
        AudioCue.PlayerFootstepMetal02,
        AudioCue.PlayerFootstepMetal03,
        AudioCue.PlayerFootstepMetal04,
    };

    private static readonly Dictionary<AudioCue, AudioStream> StreamCache = new();
    private static readonly Dictionary<MusicCue, AudioStream> MusicStreamCache = new();
    private static readonly Dictionary<string, LoopPlayback> LoopPlayers = new();

    private sealed class LoopPlayback
    {
        public LoopPlayback(AudioStreamPlayer player)
        {
            Player = player;
        }

        public AudioStreamPlayer Player { get; }
        public Tween? FadeTween { get; set; }
        public int Generation { get; set; }
    }

    public static AudioStreamPlayer? Play(AudioCue cue, string overrideBus = "")
    {
        var stream = Load(cue);
        return stream == null ? null : NathanHoad.SoundManager.PlaySound(stream, overrideBus);
    }

    public static AudioStreamPlayer? PlayUi(AudioCue cue, string overrideBus = "")
    {
        var stream = Load(cue);
        return stream == null ? null : NathanHoad.SoundManager.PlayUISound(stream, overrideBus);
    }

    public static AudioStreamPlayer? PlayWithPitch(AudioCue cue, float pitch, string overrideBus = "")
    {
        var stream = Load(cue);
        return stream == null ? null : NathanHoad.SoundManager.PlaySoundWithPitch(stream, pitch, overrideBus);
    }

    public static AudioStreamPlayer? PlayEyePlatformTeleport(string overrideBus = "")
    {
        var player = Play(AudioCue.EyePlatformTeleport, overrideBus);
        if (player != null)
        {
            player.VolumeDb += EyePlatformTeleportVolumeDb;
        }
        return player;
    }

    public static AudioStreamPlayer? PlayFootstepMetal(string overrideBus = "")
    {
        var index = (int)(GD.Randi() % MetalFootstepCues.Length);
        var pitch = (float)GD.RandRange(0.62, 0.72);
        var player = PlayWithPitch(MetalFootstepCues[index], pitch, overrideBus);
        if (player != null)
        {
            player.VolumeDb -= 5.0f;
        }
        return player;
    }

    public static AudioStreamPlayer? PlayPlayerJump(string overrideBus = "")
    {
        var pitch = (float)GD.RandRange(0.94, 1.02);
        return PlayWithPitch(AudioCue.PlayerJump, pitch, overrideBus);
    }

    public static AudioStreamPlayer? PlayPlayerLand(string overrideBus = "")
    {
        var pitch = (float)GD.RandRange(0.82, 0.92);
        return PlayWithPitch(AudioCue.PlayerLand, pitch, overrideBus);
    }

    public static AudioStreamPlayer? PlayPlayerDash(string overrideBus = "")
    {
        var pitch = (float)GD.RandRange(0.65, 0.75);
        var player = PlayWithPitch(AudioCue.PlayerDash, pitch, overrideBus);
        if (player != null)
        {
            player.VolumeDb -= 2.0f;
        }
        return player;
    }

    public static AudioStreamPlayer? PlayUiButtonPress(string overrideBus = "")
    {
        var pitch = (float)GD.RandRange(0.78, 0.88);
        var player = PlayWithPitch(AudioCue.UiButtonPress, pitch, overrideBus);
        if (player != null)
        {
            player.VolumeDb += UiButtonPressVolumeDb;
        }
        return player;
    }

    public static AudioStreamPlayer? PlayUiButtonHover(string overrideBus = "")
    {
        var pitch = (float)GD.RandRange(0.90, 1.05);
        var player = PlayWithPitch(AudioCue.UiButtonHover, pitch, overrideBus);
        if (player != null)
        {
            player.VolumeDb += UiButtonHoverVolumeDb;
        }
        return player;
    }

    public static AudioStreamPlayer? StartLoop(AudioCue cue, string key, string overrideBus = "", float fadeInSeconds = 0.0f)
    {
        if (LoopPlayers.TryGetValue(key, out var existing) && GodotObject.IsInstanceValid(existing.Player))
        {
            CancelLoopFade(existing);
            var existingPlayer = existing.Player;
            if (!existingPlayer.Playing)
            {
                existingPlayer.Play();
            }

            FadeLoopVolume(existing, fadeInSeconds);
            return existingPlayer;
        }
        if (LoopPlayers.ContainsKey(key))
        {
            LoopPlayers.Remove(key);
        }

        var stream = Load(cue);
        if (stream == null)
        {
            return null;
        }

        var host = ResolveLoopHost();
        if (host == null)
        {
            return null;
        }

        var player = new AudioStreamPlayer
        {
            Name = $"Loop_{key}",
            Stream = stream,
        };
        if (!string.IsNullOrEmpty(overrideBus))
        {
            player.Bus = overrideBus;
        }
        host.AddChild(player);
        var playback = new LoopPlayback(player);
        FadeLoopVolume(playback, fadeInSeconds);

        LoopPlayers[key] = playback;
        player.Finished += () =>
        {
            if (LoopPlayers.TryGetValue(key, out var current)
                && GodotObject.IsInstanceValid(current.Player)
                && current.Player == player)
            {
                player.Play();
            }
        };
        player.Play();
        return player;
    }

    public static bool IsLoopPlaying(string key)
    {
        return LoopPlayers.TryGetValue(key, out var playback)
            && GodotObject.IsInstanceValid(playback.Player)
            && playback.Player.Playing;
    }

    public static void StopLoop(string key, float fadeOutSeconds = 0.0f)
    {
        if (!LoopPlayers.TryGetValue(key, out var playback))
        {
            return;
        }

        var player = playback.Player;
        if (!GodotObject.IsInstanceValid(player))
        {
            LoopPlayers.Remove(key);
            return;
        }

        CancelLoopFade(playback);
        if (fadeOutSeconds > 0.0f && player.Playing)
        {
            var stopGeneration = ++playback.Generation;
            var tween = player.CreateTween();
            playback.FadeTween = tween;
            tween.TweenProperty(player, "volume_db", SilenceVolumeDb, fadeOutSeconds);
            tween.Finished += () =>
            {
                if (!LoopPlayers.TryGetValue(key, out var current)
                    || current != playback
                    || current.Generation != stopGeneration)
                {
                    return;
                }

                current.FadeTween = null;
                if (GodotObject.IsInstanceValid(player))
                {
                    player.Stop();
                    player.QueueFree();
                }
                LoopPlayers.Remove(key);
            };
            return;
        }

        player.Stop();
        player.QueueFree();
        LoopPlayers.Remove(key);
    }

    public static void StopAllLoops(float fadeOutSeconds = 0.0f)
    {
        foreach (var key in new List<string>(LoopPlayers.Keys))
        {
            StopLoop(key, fadeOutSeconds);
        }
    }

    private static void FadeLoopVolume(LoopPlayback playback, float fadeInSeconds)
    {
        CancelLoopFade(playback);
        if (!GodotObject.IsInstanceValid(playback.Player))
        {
            return;
        }

        if (fadeInSeconds <= 0.0f)
        {
            playback.Player.VolumeDb = 0.0f;
            return;
        }

        playback.Player.VolumeDb = SilenceVolumeDb;
        var tween = playback.Player.CreateTween();
        playback.FadeTween = tween;
        var fadeGeneration = ++playback.Generation;
        tween.TweenProperty(playback.Player, "volume_db", 0.0f, fadeInSeconds);
        tween.Finished += () =>
        {
            if (playback.Generation == fadeGeneration)
            {
                playback.FadeTween = null;
            }
        };
    }

    private static void CancelLoopFade(LoopPlayback playback)
    {
        playback.Generation++;
        if (playback.FadeTween != null && GodotObject.IsInstanceValid(playback.FadeTween))
        {
            playback.FadeTween.Kill();
        }
        playback.FadeTween = null;
    }

    private static Node? ResolveLoopHost()
    {
        if (Engine.GetMainLoop() is not SceneTree tree || tree.Root == null)
        {
            return null;
        }

        var existing = tree.Root.GetNodeOrNull<Node>(LoopHostName);
        if (existing != null && GodotObject.IsInstanceValid(existing))
        {
            return existing;
        }

        var host = new Node
        {
            Name = LoopHostName,
            ProcessMode = Node.ProcessModeEnum.Always,
        };
        tree.Root.AddChild(host);
        return host;
    }

    public static AudioStreamPlayer? PlayBgm(MusicCue cue, string overrideBus = "") => CrossfadeBgm(cue, 0.0f, overrideBus);

    public static AudioStreamPlayer? CrossfadeBgm(MusicCue cue, float duration, string overrideBus = "")
    {
        var stream = LoadMusic(cue);
        return stream == null ? null : NathanHoad.SoundManager.PlayMusic(stream, duration, overrideBus);
    }

    public static void StopBgm(float fadeOutSeconds = 0.0f) => NathanHoad.SoundManager.StopMusic(fadeOutSeconds);

    public static AudioStream? Load(AudioCue cue)
    {
        if (StreamCache.TryGetValue(cue, out var cached) && GodotObject.IsInstanceValid(cached))
        {
            return cached;
        }

        if (!CuePaths.TryGetValue(cue, out var path))
        {
            GD.PushWarning($"Audio cue has no registered path: {cue}");
            return null;
        }

        var stream = ResourceLoader.Load<AudioStream>(path);
        if (stream == null)
        {
            GD.PushWarning($"Audio cue failed to load: {cue} ({path})");
            return null;
        }

        StreamCache[cue] = stream;
        return stream;
    }

    public static AudioStream? LoadMusic(MusicCue cue)
    {
        if (MusicStreamCache.TryGetValue(cue, out var cached) && GodotObject.IsInstanceValid(cached))
        {
            return cached;
        }

        if (!MusicPaths.TryGetValue(cue, out var path))
        {
            GD.PushWarning($"Music cue has no registered path: {cue}");
            return null;
        }

        var stream = ResourceLoader.Load<AudioStream>(path);
        if (stream == null)
        {
            GD.PushWarning($"Music cue failed to load: {cue} ({path})");
            return null;
        }

        MusicStreamCache[cue] = stream;
        return stream;
    }
}
