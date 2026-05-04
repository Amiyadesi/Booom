using System.Collections.Generic;
using Godot;

public enum AudioCue
{
    LaserUnlock,
    PlayerLaserShot,
    PlayerLaserShutdown,
    PlayerLaserLoop,
    PlayerCameraStop,
    BossAppear,
    BossPreAttack,
    BossDash,
    BossLaser,
    BossDeath1,
    BossDeath2,
}

public static class AudioCues
{
    public const string PlayerLaserLoopKey = "player_laser";
    public const string PlayerCameraPauseLoopKey = "player_camera_pause";
    private const float SilenceVolumeDb = -60.0f;

    private static readonly Dictionary<AudioCue, string> CuePaths = new()
    {
        [AudioCue.LaserUnlock] = "uid://b03m32npujr3g",
        [AudioCue.PlayerLaserShot] = "uid://le06niywo5ek",
        [AudioCue.PlayerLaserShutdown] = "uid://dn4vbpixjil6c",
        [AudioCue.PlayerLaserLoop] = "uid://bxe356lyycvam",
        [AudioCue.PlayerCameraStop] = "uid://wfojt3cl2l6y",
        [AudioCue.BossAppear] = "uid://vxu7ayns25hn",
        [AudioCue.BossPreAttack] = "uid://cmehoyw4nuaw5",
        [AudioCue.BossDash] = "uid://cnb33yfy06cd8",
        [AudioCue.BossLaser] = "uid://b6ap0ruphb47q",
        [AudioCue.BossDeath1] = "uid://0ti2a3psendy",
        [AudioCue.BossDeath2] = "uid://b0e3h7wovmcc",
    };

    private static readonly Dictionary<AudioCue, AudioStream> StreamCache = new();
    private static readonly Dictionary<string, AudioStreamPlayer> LoopPlayers = new();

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

    public static AudioStreamPlayer? StartLoop(AudioCue cue, string key, string overrideBus = "", float fadeInSeconds = 0.0f)
    {
        if (LoopPlayers.TryGetValue(key, out var existing) && GodotObject.IsInstanceValid(existing) && existing.Playing)
        {
            return existing;
        }
        if (LoopPlayers.TryGetValue(key, out existing))
        {
            LoopPlayers.Remove(key);
            if (GodotObject.IsInstanceValid(existing))
            {
                existing.Stop();
            }
        }

        var stream = Load(cue);
        if (stream == null)
        {
            return null;
        }

        var loopStream = PrepareLoopStream(stream);
        var player = NathanHoad.SoundManager.PlaySound(loopStream, overrideBus);
        if (fadeInSeconds > 0.0f)
        {
            player.VolumeDb = SilenceVolumeDb;
            var tween = player.CreateTween();
            tween.TweenProperty(player, "volume_db", 0.0f, fadeInSeconds);
        }

        LoopPlayers[key] = player;
        player.Finished += () =>
        {
            if (LoopPlayers.TryGetValue(key, out var current)
                && GodotObject.IsInstanceValid(current)
                && current == player)
            {
                player.Play();
            }
        };
        return player;
    }

    public static void StopLoop(string key, float fadeOutSeconds = 0.0f)
    {
        if (!LoopPlayers.TryGetValue(key, out var player))
        {
            return;
        }

        LoopPlayers.Remove(key);
        if (GodotObject.IsInstanceValid(player))
        {
            if (fadeOutSeconds > 0.0f && player.Playing)
            {
                var tween = player.CreateTween();
                tween.TweenProperty(player, "volume_db", SilenceVolumeDb, fadeOutSeconds);
                tween.Finished += () =>
                {
                    if (GodotObject.IsInstanceValid(player))
                    {
                        player.Stop();
                    }
                };
                return;
            }

            player.Stop();
        }
    }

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

    private static AudioStream PrepareLoopStream(AudioStream stream)
    {
        var loopStream = stream.Duplicate(true) as AudioStream ?? stream;
        if (loopStream is AudioStreamWav wav)
        {
            wav.LoopMode = AudioStreamWav.LoopModeEnum.Forward;
        }

        return loopStream;
    }
}
