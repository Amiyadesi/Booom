using System;
using Godot;

[GlobalClass]
public partial class Stage4 : BaseStage
{
    private const int StageLevelId = 4;
    private const string T01Arrival = "stage4_t01_arrival";
    private const string T02WindowExpandUnlock = "stage4_t02_window_expand_unlock";
    private const string T03BossAwake = "stage4_t03_boss_awake";
    private const string T04WindowTug = "stage4_t04_window_tug";
    private const string T05CameraDetach = "stage4_t05_camera_detach";
    private const string T06BossDefeated = "stage4_t06_boss_defeated";
    private const string Phase2WindowTug = "phase2_window_tug";
    private const string Phase3CameraDetach = "phase3_camera_detach";
    private const string FinalBossArenaPath = "Mechanism/FinalBossArena";
    private const float Phase2WindowCounterObservationCost = 0.5f;

    private FinalBoss? _finalBoss;
    private Area2D? _bossStartTrigger;
    private Label? _phase3HintLabel;
    private Node? _victoryBeacon;
    private GameDoor? _victoryDoor;
    private ProgressBar? _bossHealthBar;
    private Node? _phantomCamera2D;
    private bool _bossAwake;
    private bool _phase3Detached;
    private bool _playerDeathConnected;
    private bool _bossStartPendingAfterUnlockDialogue;
    private Variant _previousWindowUnresizable;

    public override void _Ready()
    {
        AddToGroup("stage4");
        _finalBoss = GetNodeOrNull<FinalBoss>($"{FinalBossArenaPath}/FinalBoss");
        _bossStartTrigger = GetNodeOrNull<Area2D>($"{FinalBossArenaPath}/BossStartTrigger");
        _phase3HintLabel = GetNodeOrNull<Label>($"{FinalBossArenaPath}/Phase3HintLabel");
        _victoryBeacon = GetNodeOrNull<Node>($"{FinalBossArenaPath}/VictoryBeacon");
        _victoryDoor = GetNodeOrNull<GameDoor>($"{FinalBossArenaPath}/VictoryDoor");
        _bossHealthBar = GetNodeOrNull<ProgressBar>("StageUI/BossHealthBar");
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D") ?? FindChild("PhantomCamera2D", true, false);

        if (_finalBoss != null)
        {
            _finalBoss.ProcessMode = ProcessModeEnum.Disabled;
            _finalBoss.Connect("phase_changed", Callable.From<string>(OnFinalBossPhaseChanged));
            _finalBoss.Connect("health_changed", Callable.From<int, int>(OnFinalBossHealthChanged));
            _finalBoss.Connect("defeated", Callable.From(OnFinalBossDefeated));
        }
        if (_bossStartTrigger != null)
        {
            _bossStartTrigger.BodyEntered += OnBossStartTriggerEntered;
        }
        if (_phase3HintLabel != null)
        {
            _phase3HintLabel.Visible = false;
        }
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = false;
        }
        if (_bossHealthBar != null)
        {
            _bossHealthBar.Visible = false;
        }
        SetVictoryExitDoorAvailable(false);
        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        SetStage4CameraFollowTarget();
        ConnectPlayerDeathSignal();

        AudioCues.CrossfadeBgm(MusicCue.Stage, 1.0f);
        CallDeferred(nameof(request_stage4_arrival_dialogue));
    }

    public override void exit()
    {
        restore_phase3_camera_detach();
        SetBossWindowExpandSuppressed(false);
        base.exit();
    }

    public override void _Process(double delta)
    {
        base._Process(delta);
        TickPhase2WindowCounter((float)delta);
    }

    public void request_stage4_arrival_dialogue()
    {
        RequestStage4DialogueOnce(T01Arrival);
    }

    public void trigger_phase3_camera_detach()
    {
        if (_phase3Detached)
        {
            return;
        }

        _phase3Detached = true;
        ForceStage4CameraPauseOff();
        SetStage4CameraFollowTarget();
        SetBossWindowExpandSuppressed(true);

        var window = GetWindow();
        _previousWindowUnresizable = window.Get("unresizable");
        window.Set("unresizable", false);
        if (_phase3HintLabel != null)
        {
            _phase3HintLabel.Visible = true;
        }

        AudioCues.CrossfadeBgm(MusicCue.Chase, 0.8f);
        RequestStage4DialogueOnce(T05CameraDetach);
    }

    public void restore_phase3_camera_detach()
    {
        if (!_phase3Detached)
        {
            return;
        }

        _phase3Detached = false;
        ForceStage4CameraPauseOff();
        SetStage4CameraFollowTarget();
        var window = GetWindow();
        if (_previousWindowUnresizable.VariantType != Variant.Type.Nil)
        {
            window.Set("unresizable", _previousWindowUnresizable);
        }
        if (_phase3HintLabel != null)
        {
            _phase3HintLabel.Visible = false;
        }
    }

    private void OnBossStartTriggerEntered(Node2D body)
    {
        if (_bossAwake || !BodyIsPlayer(body))
        {
            return;
        }

        if (player == null && body is PlayerComponent enteredPlayer)
        {
            player = enteredPlayer;
        }
        ConnectPlayerDeathSignal();

        UnlockWindowExpandAndQueueBossStart();
    }

    private void UnlockWindowExpandAndQueueBossStart()
    {
        var wasWindowExpandUnlocked = IsWindowExpandUnlockedForBossStart();
        if (player == null)
        {
            GD.PushWarning("Stage4: boss start reached before PlayerComponent was assigned; waiting for a valid player before starting boss.");
            return;
        }

        if (!player.is_window_expand_unlocked())
        {
            player.unlock_window_expand();
        }

        if (!wasWindowExpandUnlocked)
        {
            AudioCues.Play(AudioCue.Checkpoint);
            PulseStageWindowVignette(0.48, 0.12, 0.28);
            if (RequestStage4DialogueOnce(T02WindowExpandUnlock))
            {
                _bossStartPendingAfterUnlockDialogue = true;
                return;
            }
        }

        StartFinalBoss();
    }

    private void OnDialogueFinished(string title)
    {
        if (!_bossStartPendingAfterUnlockDialogue || title != T02WindowExpandUnlock)
        {
            return;
        }

        _bossStartPendingAfterUnlockDialogue = false;
        StartFinalBoss();
    }

    private void StartFinalBoss()
    {
        if (_bossAwake)
        {
            return;
        }

        _bossAwake = true;
        _bossStartPendingAfterUnlockDialogue = false;
        SetBossWindowExpandSuppressed(false);
        _bossStartTrigger?.SetDeferred(Area2D.PropertyName.Monitoring, false);
        if (_finalBoss != null)
        {
            _finalBoss.ProcessMode = ProcessModeEnum.Inherit;
            OnFinalBossHealthChanged(_finalBoss.current_health, _finalBoss.max_health);
        }
        if (_bossHealthBar != null)
        {
            _bossHealthBar.Visible = true;
        }
        AudioCues.CrossfadeBgm(MusicCue.FinalBoss, 0.8f);
        RequestStage4DialogueOnce(T03BossAwake);
    }

    private void OnFinalBossHealthChanged(int current, int max)
    {
        if (_bossHealthBar == null)
        {
            return;
        }

        _bossHealthBar.MaxValue = Math.Max(max, 1);
        _bossHealthBar.Value = Mathf.Clamp(current, 0, max);
    }

    private void OnFinalBossPhaseChanged(string phase)
    {
        if (phase == Phase2WindowTug)
        {
            SetBossWindowExpandSuppressed(false);
            RequestStage4DialogueOnce(T04WindowTug);
        }
        else if (phase == Phase3CameraDetach)
        {
            SetBossWindowExpandSuppressed(true);
        }
        else
        {
            SetBossWindowExpandSuppressed(false);
        }
    }

    private void OnFinalBossDefeated()
    {
        restore_phase3_camera_detach();
        SetBossWindowExpandSuppressed(false);
        AudioCues.CrossfadeBgm(MusicCue.Stage, 1.0f);
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = true;
        }
        if (_bossHealthBar != null)
        {
            _bossHealthBar.Visible = false;
        }
        SetVictoryExitDoorAvailable(true);
        RequestStage4DialogueOnce(T06BossDefeated);
    }

    private void SetVictoryExitDoorAvailable(bool available)
    {
        if (_victoryDoor == null)
        {
            return;
        }

        _victoryDoor.Visible = available;
        _victoryDoor.SetDeferred(Area2D.PropertyName.Monitoring, available);
        _victoryDoor.SetDeferred(Area2D.PropertyName.Monitorable, available);
        _victoryDoor.SetProcessInput(available);
        _victoryDoor.SetProcessUnhandledInput(available);
        SetCollisionShapesDisabled(_victoryDoor, !available);
        if (available)
        {
            CallDeferred(nameof(SyncVictoryDoorPlayerOverlap));
        }
    }

    private void SyncVictoryDoorPlayerOverlap()
    {
        if (_victoryDoor == null || player == null)
        {
            return;
        }

        foreach (var body in _victoryDoor.GetOverlappingBodies())
        {
            if (BodyIsPlayer(body))
            {
                _victoryDoor.is_player_in_flag = true;
                return;
            }
        }
    }

    private static void SetCollisionShapesDisabled(Node node, bool disabled)
    {
        if (node is CollisionShape2D collisionShape)
        {
            collisionShape.SetDeferred(CollisionShape2D.PropertyName.Disabled, disabled);
        }

        foreach (var child in node.GetChildren())
        {
            if (child is Node childNode)
            {
                SetCollisionShapesDisabled(childNode, disabled);
            }
        }
    }

    private bool RequestStage4DialogueOnce(string title)
    {
        if (HasDialogueSeen(title) || dialogue_resource == null)
        {
            return false;
        }

        SetStageFlag(DialogueSeenFlag(title), true);
        EmitSignal(SignalName.dialogue_requested, dialogue_resource, title);
        return true;
    }

    private bool HasDialogueSeen(string title) => GetStageFlag(DialogueSeenFlag(title), false).AsBool();
    private static StringName DialogueSeenFlag(string title) => new($"dialogue_seen_{title}");

    private Variant GetStageFlag(StringName flag, Variant defaultValue)
    {
        return GdAccess.LevelModule != null
            ? GdAccess.LevelModule.Call("get_stage_flag", StageLevelId, flag, defaultValue)
            : defaultValue;
    }

    private void SetStageFlag(StringName flag, Variant value)
    {
        GdAccess.LevelModule?.Call("set_stage_flag", StageLevelId, flag, value);
    }

    private bool IsWindowExpandUnlockedForBossStart()
    {
        return player?.is_window_expand_unlocked() == true;
    }

    private void PulseStageWindowVignette(double strength, double attackSeconds, double releaseSeconds)
    {
        if (GetTree()?.GetFirstNodeInGroup("game") is Game game)
        {
            game.PulseWindowVignette(strength, attackSeconds, releaseSeconds);
        }
    }

    private bool BodyIsPlayer(Node body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }

    private void ConnectPlayerDeathSignal()
    {
        if (player == null || _playerDeathConnected || !player.HasSignal("died"))
        {
            return;
        }

        var callable = Callable.From(OnPlayerDied);
        if (!player.IsConnected("died", callable))
        {
            player.Connect("died", callable);
        }
        _playerDeathConnected = true;
    }

    private void OnPlayerDied()
    {
        _finalBoss?.notify_phase3_player_death();
    }

    private void TickPhase2WindowCounter(float delta)
    {
        if (!_bossAwake || _phase3Detached || _finalBoss == null || player == null)
        {
            return;
        }
        if (_finalBoss.get_current_phase() != Phase2WindowTug)
        {
            return;
        }
        if (!InputMap.HasAction("window_expand"))
        {
            return;
        }

        if (!Input.IsActionPressed("window_expand") || !_finalBoss.is_phase2_pressure_active())
        {
            return;
        }

        if (!player.spend_observation(Phase2WindowCounterObservationCost * Mathf.Max(delta, 0.0f)))
        {
            AudioCues.Play(AudioCue.PlayerHurt);
            return;
        }
        ForceStage4CameraPauseOff();
        SetStage4CameraFollowTarget();
        if (!_finalBoss.force_phase2_window_counter())
        {
            return;
        }

        SetStage4CameraFollowTarget();
    }

    private void SetStage4CameraFollowTarget()
    {
        if (_phantomCamera2D == null || player == null)
        {
            return;
        }

        _phantomCamera2D.Set("follow_target", player);
        _phantomCamera2D.Set("follow_mode", 2);
    }

    private void SetBossWindowExpandSuppressed(bool suppressed)
    {
        player?.set_window_expand_suppressed_by_boss(suppressed);
    }

    private void ForceStage4CameraPauseOff()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("force_camera_pause"))
        {
            game.Call("force_camera_pause", false);
        }
        if (game != null && game.HasMethod("set_camera_pause_cooldown_seconds"))
        {
            game.Call("set_camera_pause_cooldown_seconds", 0.0);
        }
    }

    public void reset_final_boss_for_retry()
    {
        restore_phase3_camera_detach();
        SetBossWindowExpandSuppressed(false);
        _bossAwake = false;
        _bossStartPendingAfterUnlockDialogue = false;
        _bossStartTrigger?.SetDeferred(Area2D.PropertyName.Monitoring, true);
        _bossStartTrigger?.SetDeferred(Area2D.PropertyName.Monitorable, true);

        if (_finalBoss != null)
        {
            _finalBoss.reset_for_retry();
            _finalBoss.ProcessMode = ProcessModeEnum.Disabled;
            OnFinalBossHealthChanged(_finalBoss.current_health, _finalBoss.max_health);
        }
        if (_bossHealthBar != null)
        {
            _bossHealthBar.Visible = false;
        }
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = false;
        }
        SetVictoryExitDoorAvailable(false);
        AudioCues.CrossfadeBgm(MusicCue.Stage, 0.8f);
        PulseStageWindowVignette(0.62, 0.16, 0.42);
    }
}
