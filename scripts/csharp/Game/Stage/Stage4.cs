using System;
using Godot;

[GlobalClass]
public partial class Stage4 : BaseStage
{
    private const int StageLevelId = 4;
    private const string T01Arrival = "stage4_t01_arrival";
    private const string T02WindowExpandUnlock = "stage4_t02_window_expand_unlock";
    private const string T06BossDefeated = "stage4_t06_boss_defeated";
    private const string Phase2WindowTug = "phase2_window_tug";
    private const string Phase3CameraDetach = "phase3_camera_detach";
    private const string FinalBossArenaPath = "Mechanism/FinalBossArena";
    private const string WindowExpandPickupPath = "Mechanism/WindowExpandUnlockPickup";
    private const string WindowExpandBossCheckpointPath = "Mechanism/WindowExpandBossCheckpoint";
    private const string BreakWindowPath = "StageUI/BreakWindow";
    private const string WindowExpandBossCheckpointId = "stage4_window_expand_boss_checkpoint";
    private const string FinalBossDefeatedFlag = "final_boss_defeated";
    private const float Phase2WindowCounterObservationCost = 0.5f;

    [ExportGroup("Phase 3 Broken Window")]
    [Export] public Vector2I phase3_forced_window_size = new(320, 180);
    [Export] public double phase3_forced_window_seconds = 0.28;
    [Export] public double phase3_crack_seconds = 0.22;
    [Export] public double phase3_break_seconds = 0.52;
    [Export] public float phase3_crack_width = 0.002f;
    [Export] public float phase3_glass_transparency = 0.15f;
    [Export] public float phase3_point_jitter = 0.36f;

    private FinalBoss? _finalBoss;
    private WindowExpandUnlockPickup? _windowExpandPickup;
    private Node2D? _windowExpandBossCheckpoint;
    private Label? _phase3HintLabel;
    private Node? _victoryBeacon;
    private GameDoor? _victoryDoor;
    private ProgressBar? _bossHealthBar;
    private ColorRect? _bossHealthPhase70;
    private ColorRect? _bossHealthPhase35;
    private ColorRect? _breakWindow;
    private ShaderMaterial? _breakWindowMaterial;
    private Tween? _breakWindowTween;
    private Node? _phantomCamera2D;
    private bool _bossAwake;
    private bool _phase3Detached;
    private bool _playerDeathConnected;
    private bool _bossStartPendingAfterUnlockDialogue;
    private Variant _previousWindowUnresizable;
    private Rect2I _phase3OriginalWindowRect;
    private bool _phase3OriginalWindowRectCaptured;

    public override void _Ready()
    {
        AddToGroup("stage4");
        _finalBoss = GetNodeOrNull<FinalBoss>($"{FinalBossArenaPath}/FinalBoss");
        _windowExpandPickup = GetNodeOrNull<WindowExpandUnlockPickup>(WindowExpandPickupPath);
        _windowExpandBossCheckpoint = GetNodeOrNull<Node2D>(WindowExpandBossCheckpointPath);
        _phase3HintLabel = GetNodeOrNull<Label>($"{FinalBossArenaPath}/Phase3HintLabel");
        _victoryBeacon = GetNodeOrNull<Node>($"{FinalBossArenaPath}/VictoryBeacon");
        _victoryDoor = GetNodeOrNull<GameDoor>($"{FinalBossArenaPath}/VictoryDoor");
        _bossHealthBar = GetNodeOrNull<ProgressBar>("StageUI/BossHealthBar");
        _bossHealthPhase70 = GetNodeOrNull<ColorRect>("StageUI/BossHealthPhase70");
        _bossHealthPhase35 = GetNodeOrNull<ColorRect>("StageUI/BossHealthPhase35");
        _breakWindow = GetNodeOrNull<ColorRect>(BreakWindowPath);
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D") ?? FindChild("PhantomCamera2D", true, false);
        PrepareBreakWindowMaterial();

        if (_finalBoss != null)
        {
            _finalBoss.ProcessMode = ProcessModeEnum.Disabled;
            SetFinalBossPresentationVisible(false);
            _finalBoss.Connect("phase_changed", Callable.From<string>(OnFinalBossPhaseChanged));
            _finalBoss.Connect("health_changed", Callable.From<int, int>(OnFinalBossHealthChanged));
            _finalBoss.Connect("defeated", Callable.From(OnFinalBossDefeated));
        }
        if (_windowExpandPickup != null)
        {
            _windowExpandPickup.WindowExpandUnlocked += OnWindowExpandUnlocked;
        }
        if (_phase3HintLabel != null)
        {
            _phase3HintLabel.Visible = false;
        }
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = false;
        }
        SetBossHealthHudVisible(false);
        SetVictoryExitDoorAvailable(false);
        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        SetStage4CameraFollowTarget();
        ConnectPlayerDeathSignal();
        ResetBreakWindowMaterial();

        AudioCues.CrossfadeBgm(MusicCue.Stage, 1.0f);
        if (IsFinalBossDefeated())
        {
            ApplyFinalBossDefeatedState();
            return;
        }

        CallDeferred(nameof(request_stage4_arrival_dialogue));
        CallDeferred(nameof(start_final_boss_if_window_expand_already_unlocked));
    }

    public override void exit()
    {
        ClearStage4RespawnProvider();
        restore_phase3_camera_detach();
        ResetBreakWindowMaterial();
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
        ForceStage4CameraPauseOn();
        ApplyPhase3BrokenWindowStart();
        PlayPhase3BreakWindowSequence();

        var window = GetWindow();
        _previousWindowUnresizable = window.Get("unresizable");
        window.Set("unresizable", false);
        if (_phase3HintLabel != null)
        {
            _phase3HintLabel.Visible = true;
        }

        AudioCues.CrossfadeBgm(MusicCue.Chase, 0.8f);
    }

    public void restore_phase3_camera_detach()
    {
        if (!_phase3Detached)
        {
            return;
        }

        _phase3Detached = false;
        _breakWindowTween?.Kill();
        ResetBreakWindowMaterial();
        RestorePhase3BrokenWindow();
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
        ResetBreakWindowMaterial();
    }

    private void OnWindowExpandUnlocked(PlayerComponent? playerNode)
    {
        if (player == null && playerNode != null)
        {
            player = playerNode;
        }
        ConnectPlayerDeathSignal();
        StartFinalBossAfterWindowExpandUnlock(playUnlockFeedback: true);
    }

    public void start_final_boss_if_window_expand_already_unlocked()
    {
        if (IsFinalBossDefeated())
        {
            ApplyFinalBossDefeatedState();
            return;
        }

        if (_bossAwake || player?.is_window_expand_unlocked() != true)
        {
            return;
        }

        ConnectPlayerDeathSignal();
        StartFinalBossAfterWindowExpandUnlock(playUnlockFeedback: false);
    }

    private void StartFinalBossAfterWindowExpandUnlock(bool playUnlockFeedback)
    {
        if (IsFinalBossDefeated())
        {
            ApplyFinalBossDefeatedState();
            return;
        }

        if (player == null)
        {
            GD.PushWarning("Stage4: window expand pickup collected before PlayerComponent was assigned; boss start is waiting for player assignment.");
            return;
        }

        if (playUnlockFeedback)
        {
            AudioCues.Play(AudioCue.Checkpoint);
            PulseStageWindowVignette(0.48, 0.12, 0.28);
        }
        if (RequestStage4DialogueOnce(T02WindowExpandUnlock))
        {
            _bossStartPendingAfterUnlockDialogue = true;
            return;
        }

        RecordWindowExpandBossCheckpoint();
        StartFinalBoss();
    }

    private void OnDialogueFinished(string title)
    {
        if (!_bossStartPendingAfterUnlockDialogue || title != T02WindowExpandUnlock)
        {
            return;
        }

        _bossStartPendingAfterUnlockDialogue = false;
        RecordWindowExpandBossCheckpoint();
        StartFinalBoss();
    }

    private void StartFinalBoss()
    {
        if (_bossAwake || IsFinalBossDefeated())
        {
            if (IsFinalBossDefeated())
            {
                ApplyFinalBossDefeatedState();
            }
            return;
        }

        _bossAwake = true;
        _bossStartPendingAfterUnlockDialogue = false;
        SetBossWindowExpandSuppressed(false);
        RegisterStage4RespawnProvider();
        if (_finalBoss != null)
        {
            SetFinalBossPresentationVisible(true);
            _finalBoss.ProcessMode = ProcessModeEnum.Inherit;
            OnFinalBossHealthChanged(_finalBoss.current_health, _finalBoss.max_health);
        }
        SetBossHealthHudVisible(true);
        AudioCues.CrossfadeBgm(MusicCue.FinalBoss, 0.8f);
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

    private void SetBossHealthHudVisible(bool visible)
    {
        if (_bossHealthBar != null)
        {
            _bossHealthBar.Visible = visible;
        }
        if (_bossHealthPhase70 != null)
        {
            _bossHealthPhase70.Visible = visible;
        }
        if (_bossHealthPhase35 != null)
        {
            _bossHealthPhase35.Visible = visible;
        }
    }

    private void OnFinalBossPhaseChanged(string phase)
    {
        if (phase == Phase2WindowTug)
        {
            SetBossWindowExpandSuppressed(false);
        }
        else
        {
            SetBossWindowExpandSuppressed(false);
        }
    }

    private void OnFinalBossDefeated()
    {
        SetStageFlag(new StringName(FinalBossDefeatedFlag), true);
        GdAccess.LevelModule?.Call("complete_level", StageLevelId.ToString());
        _bossAwake = false;
        _bossStartPendingAfterUnlockDialogue = false;
        restore_phase3_camera_detach();
        SetBossWindowExpandSuppressed(false);
        ClearStage4RespawnProvider();
        AudioCues.CrossfadeBgm(MusicCue.Stage, 1.0f);
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = true;
        }
        SetBossHealthHudVisible(false);
        SetVictoryExitDoorAvailable(true);
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
        RequestStage4PlayableDialogueOnce(T06BossDefeated);
    }

    private bool IsFinalBossDefeated() => GetStageFlag(new StringName(FinalBossDefeatedFlag), false).AsBool();

    private void ApplyFinalBossDefeatedState()
    {
        _bossAwake = false;
        _bossStartPendingAfterUnlockDialogue = false;
        restore_phase3_camera_detach();
        SetBossWindowExpandSuppressed(false);
        ClearStage4RespawnProvider();
        if (_finalBoss != null)
        {
            _finalBoss.ProcessMode = ProcessModeEnum.Disabled;
            SetFinalBossPresentationVisible(false);
        }
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = true;
        }
        SetBossHealthHudVisible(false);
        SetVictoryExitDoorAvailable(true);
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

    private bool RequestStage4PlayableDialogueOnce(string title)
    {
        if (HasDialogueSeen(title) || dialogue_resource == null)
        {
            return false;
        }

        SetStageFlag(DialogueSeenFlag(title), true);
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("request_playable_stage_dialogue"))
        {
            game.Call("request_playable_stage_dialogue", dialogue_resource, title);
        }
        else
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, title);
        }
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

    public Vector2 get_save_progress_position(Node2D body)
    {
        return _bossAwake ? ResolveWindowExpandBossCheckpointPosition(body) : Vector2.Zero;
    }

    public Vector2 get_phase3_respawn_position(Node2D body)
    {
        return _bossAwake ? ResolveWindowExpandBossCheckpointPosition(body) : Vector2.Zero;
    }

    private Vector2 ResolveWindowExpandBossCheckpointPosition(Node2D? body = null)
    {
        if (_windowExpandBossCheckpoint != null)
        {
            return _windowExpandBossCheckpoint.GlobalPosition;
        }

        return body?.GlobalPosition ?? player?.GlobalPosition ?? Vector2.Zero;
    }

    private void RecordWindowExpandBossCheckpoint()
    {
        var checkpointPosition = ResolveWindowExpandBossCheckpointPosition(player);
        if (checkpointPosition.IsZeroApprox())
        {
            return;
        }

        GdAccess.SetPlayerSavedPosition(checkpointPosition);
        GdAccess.LevelModule?.Call(
            "record_checkpoint",
            StageLevelId,
            new StringName(WindowExpandBossCheckpointId),
            checkpointPosition);
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
    }

    private void RestorePlayerToWindowExpandBossCheckpoint()
    {
        if (player == null)
        {
            return;
        }

        player.GlobalPosition = ResolveWindowExpandBossCheckpointPosition(player);
        player.ResetPhysicsInterpolation();
    }

    private void RegisterStage4RespawnProvider()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("register_phase3_respawn_provider"))
        {
            game.Call("register_phase3_respawn_provider", this);
        }
    }

    private void ClearStage4RespawnProvider()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("clear_phase3_respawn_provider"))
        {
            game.Call("clear_phase3_respawn_provider", this);
        }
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

    private void SetFinalBossPresentationVisible(bool visible)
    {
        if (_finalBoss is CanvasItem bossCanvas)
        {
            bossCanvas.Visible = visible;
        }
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
        if (!_finalBoss.counter_phase2_pressure())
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

    private void ForceStage4CameraPauseOn()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("force_camera_pause"))
        {
            game.Call("force_camera_pause", true);
        }
    }

    private void PrepareBreakWindowMaterial()
    {
        if (_breakWindow?.Material is ShaderMaterial sourceMaterial)
        {
            _breakWindowMaterial = sourceMaterial.Duplicate(true) as ShaderMaterial;
            if (_breakWindowMaterial != null)
            {
                _breakWindowMaterial.ResourceLocalToScene = true;
                _breakWindow.Material = _breakWindowMaterial;
            }
        }

        ResetBreakWindowMaterial();
    }

    private void ResetBreakWindowMaterial()
    {
        _breakWindowTween?.Kill();
        SetBreakWindowShaderParameter("impact_point", new Vector2(0.5f, 0.5f));
        SetBreakWindowShaderParameter("break_progress", 0.0f);
        SetBreakWindowShaderParameter("crack_width", 0.0f);
        SetBreakWindowShaderParameter("transparency", 0.0f);
        SetBreakWindowShaderParameter("point_jitter", 0.0f);
        if (_breakWindow != null)
        {
            _breakWindow.Visible = false;
        }
    }

    private void SetBreakWindowShaderParameter(string parameter, Variant value)
    {
        _breakWindowMaterial?.SetShaderParameter(parameter, value);
    }

    private void PlayPhase3BreakWindowSequence()
    {
        if (_breakWindow == null || _breakWindowMaterial == null)
        {
            return;
        }

        ResetBreakWindowMaterial();
        _breakWindow.Visible = true;
        _breakWindowMaterial.Set("shader_parameter/impact_point", ResolveBreakWindowImpactPoint());

        _breakWindowTween = CreateTween();
        _breakWindowTween.TweenProperty(_breakWindowMaterial, "shader_parameter/crack_width", phase3_crack_width, Math.Max(phase3_crack_seconds, 0.01))
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        _breakWindowTween.TweenProperty(_breakWindowMaterial, "shader_parameter/transparency", phase3_glass_transparency, 0.12);
        var breakDuration = Math.Max(phase3_break_seconds, 0.01);
        _breakWindowTween.TweenProperty(_breakWindowMaterial, "shader_parameter/break_progress", 1.0f, breakDuration)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        _breakWindowTween.Parallel().TweenProperty(_breakWindowMaterial, "shader_parameter/point_jitter", phase3_point_jitter, breakDuration * 0.6);
    }

    private Vector2 ResolveBreakWindowImpactPoint()
    {
        var viewport = GetViewport();
        if (_finalBoss == null || viewport == null)
        {
            return new Vector2(0.5f, 0.5f);
        }

        var viewportSize = viewport.GetVisibleRect().Size;
        if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
        {
            viewportSize = GetWindow()?.Size ?? new Vector2I(1280, 720);
        }
        if (viewportSize.X <= 0.0f || viewportSize.Y <= 0.0f)
        {
            return new Vector2(0.5f, 0.5f);
        }

        var canvasPosition = viewport.CanvasTransform * _finalBoss.GlobalPosition;
        return new Vector2(canvasPosition.X / viewportSize.X, canvasPosition.Y / viewportSize.Y);
    }

    private void ApplyPhase3BrokenWindowStart()
    {
        var manager = ResolveWindowBoundsManager();
        if (manager == null)
        {
            return;
        }

        var currentRect = ClampPhase3WindowRect(manager, ResolveCurrentGameWindowRect(manager));
        if (currentRect.Size == Vector2I.Zero)
        {
            return;
        }

        if (!_phase3OriginalWindowRectCaptured)
        {
            _phase3OriginalWindowRect = currentRect;
            _phase3OriginalWindowRectCaptured = true;
        }

        var size = new Vector2I(Math.Max(phase3_forced_window_size.X, 1), Math.Max(phase3_forced_window_size.Y, 1));
        var center = currentRect.Position + currentRect.Size / 2;
        var target = ClampPhase3WindowRect(manager, new Rect2I(center - size / 2, size));
        manager.set_base_window_rect(target, Math.Max(phase3_forced_window_seconds, 0.0));
    }

    private void RestorePhase3BrokenWindow()
    {
        if (!_phase3OriginalWindowRectCaptured)
        {
            return;
        }

        var manager = ResolveWindowBoundsManager();
        if (manager != null)
        {
            manager.set_base_window_rect(ClampPhase3WindowRect(manager, _phase3OriginalWindowRect), 0.28);
        }
        _phase3OriginalWindowRect = new Rect2I();
        _phase3OriginalWindowRectCaptured = false;
    }

    private Rect2I ClampPhase3WindowRect(WindowBoundsManager manager, Rect2I rect)
    {
        return rect.Size == Vector2I.Zero ? rect : manager.clamp_rect_to_screen(rect);
    }

    private Rect2I ResolveCurrentGameWindowRect(WindowBoundsManager manager)
    {
        var rect = manager.get_target_rect();
        if (rect.Size != Vector2I.Zero)
        {
            return rect;
        }

        var window = ResolveWindowManager()?.get_window_by_id(WindowManager.GAME_WINDOW_ID) ?? GetWindow();
        return window == null ? new Rect2I() : new Rect2I(window.Position, window.Size);
    }

    private WindowBoundsManager? ResolveWindowBoundsManager()
    {
        foreach (var node in GetTree().GetNodesInGroup(WindowBoundsManager.GROUP_NAME))
        {
            if (node is WindowBoundsManager manager && manager.window_id == WindowManager.GAME_WINDOW_ID)
            {
                return manager;
            }
        }

        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
    }

    private WindowManager? ResolveWindowManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
    }

    public void reset_final_boss_for_retry()
    {
        if (IsFinalBossDefeated())
        {
            ApplyFinalBossDefeatedState();
            return;
        }

        SetBossWindowExpandSuppressed(false);
        _bossAwake = false;
        _bossStartPendingAfterUnlockDialogue = false;

        if (_finalBoss != null)
        {
            _finalBoss.reset_for_retry();
            _finalBoss.ProcessMode = ProcessModeEnum.Disabled;
            SetFinalBossPresentationVisible(false);
            OnFinalBossHealthChanged(_finalBoss.current_health, _finalBoss.max_health);
        }
        restore_phase3_camera_detach();
        SetBossHealthHudVisible(false);
        if (_victoryBeacon is CanvasItem victoryCanvas)
        {
            victoryCanvas.Visible = false;
        }
        SetVictoryExitDoorAvailable(false);
        AudioCues.CrossfadeBgm(MusicCue.Stage, 0.8f);
        PulseStageWindowVignette(0.62, 0.16, 0.42);
        RestorePlayerToWindowExpandBossCheckpoint();
        RecordWindowExpandBossCheckpoint();
        CallDeferred(nameof(start_final_boss_if_window_expand_already_unlocked));
    }

    public bool is_boss_fight_active() => _bossAwake && !IsFinalBossDefeated();
}
