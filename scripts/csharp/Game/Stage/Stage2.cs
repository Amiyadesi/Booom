using System.Threading.Tasks;
using Godot;

[GlobalClass]
public partial class Stage2 : BaseStage
{
    private const int StageLevelId = 2;
    private const string T01Opening = "stage2_t01_opening";
    private const string T03TunnelEntrance = "stage2_t03_tunnel_entrance";
    private const string T04CrystalFirst = "stage2_t04_crystal_first";
    private const string T05CrystalMemory = "stage2_t05_crystal_memory";
    private const string T06CrystalDestroyed = "stage2_t06_crystal_destroyed";
    private const string T07BossEntrance = "stage2_t07_boss_entrance";
    private const string T08BossPre = "stage2_t08_boss_pre";
    private const string T09BossFall = "stage2_t09_boss_fall";
    private const string D01Death4Encourage = "stage2_d01_death4_encourage";
    private const string D01Death5Encourage = "stage2_d01_death5_encourage";
    private const string StageDeathCountFlag = "stage2_death_count";
    private const string DeathSnarkCountFlag = "stage2_d02_death_snark_count";
    private const string BossDefeatedFlag = "boss_defeated";
    private const string CrystalBDestroyedFlag = "stage2_polygon_crystal_b_destroyed";
    private const string LaserTunnelCheckpointId = "stage2_after_laser_tunnel";
    private const string LaserTunnelSafeSpawnPath = "Mechanism/CheckpointAfterLaserTunnel/SafeSpawn";
    private const string PolygonCrystalBPath = "Mechanism/PolygonCrystalB";
    private const float DeathSnarkChance = 0.4f;
    private const float LaserUnlockHintSeconds = 3.0f;
    private const float LaserMemoryDemoSeconds = 1.2f;
    private static readonly StringName ShowLaserHintForSecondsMethod = new("show_laser_hint_for_seconds");

    private static readonly string[] DeathSnarkTitles =
    {
        "stage2_d02_death_snark_01",
        "stage2_d02_death_snark_02",
        "stage2_d02_death_snark_03",
    };

    private readonly RandomNumberGenerator _rng = new();
    private Node? _phantomCamera2D;
    private Node? _bossArena;
    private LaserUnlockPickup? _laserUnlockPickup;
    private bool _triggerConnected;
    private bool _dialogueTriggersConnected;
    private bool _laserUnlockConnected;
    private bool _crystalSignalsConnected;
    private bool _bossArenaSignalsConnected;
    private bool _playerDeathConnected;
    private bool _phase3DeathZoneConnected;
    private bool _phase3EndAreaConnected;
    private bool _checkpointCameraSafetyConnected;
    private bool _playerVisibilityConnected;
    private bool _bossSequenceStarted;
    private bool _bossPreDialogueActive;
    private bool _deathDialogueCheckRunning;
    private string PendingObservedDialogueTitle = "";

    public override void _Ready()
    {
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D");
        _bossArena = GetNodeOrNull<Node>("Stage2BossArena");
        _laserUnlockPickup = GetNodeOrNull<LaserUnlockPickup>("Mechanism/LaserUnlockPickup");
        _rng.Randomize();
        ConfigurePhase3ChaseRoute();
        ConnectDialogueTriggers();
        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        if (player != null)
        {
            _phantomCamera2D?.Set("follow_target", player);
        }

        if (player != null && _phantomCamera2D != null)
        {
            _bossArena?.Call("setup", player, _phantomCamera2D);
        }

        ConfigurePhase3ChaseRoute();
        RegisterPhase3RespawnProvider();
        ConnectPlayerDeathSignal();
        ConnectLaserUnlockPickup();
        ConnectCrystalSignals();
        ConnectBossArenaSignals();
        ConnectCheckpointCameraSafety();
        ConnectPhase3DeathZone();
        ConnectPhase3EndArea();
        ConnectPlayerVisibilitySignal();
        ApplyCrystalBStateIfNeeded();

        if (IsBossDefeated())
        {
            MarkCrystalBDestroyed(quickSave: false);
            ApplyBossDefeatedState();
            CallDeferred(nameof(request_stage2_opening_dialogue));
            return;
        }

        var trigger = GetNodeOrNull<Area2D>("BossArenaTrigger");
        if (trigger != null && !_triggerConnected)
        {
            trigger.BodyEntered += OnBossTriggerEntered;
            _triggerConnected = true;
        }

        CallDeferred(nameof(request_stage2_opening_dialogue));
    }

    public void request_stage2_opening_dialogue()
    {
        RequestStage2DialogueOnce(T01Opening);
    }

    private void OnBossTriggerEntered(Node body)
    {
        if (!body.IsInGroup("player"))
        {
            return;
        }

        if (_bossSequenceStarted)
        {
            return;
        }

        _bossSequenceStarted = true;
        MarkCrystalBDestroyed(quickSave: true);
        DisableBossArenaTrigger();
        _ = RunBossPreDialogueAndActivateAsync();
    }

    public override void exit()
    {
        var game = GetTree().GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("clear_phase3_respawn_provider") && _bossArena != null)
        {
            game.Call("clear_phase3_respawn_provider", _bossArena);
        }
        AudioCues.CrossfadeBgm(MusicCue.Stage, 0.8f);
        base.exit();
    }

    private async Task RunBossPreDialogueAndActivateAsync()
    {
        SetPlayerGameplayLocked(true);
        _bossPreDialogueActive = RequestStage2DialogueOnce(T08BossPre);
        while (_bossPreDialogueActive)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        SetPlayerGameplayLocked(false);
        AudioCues.CrossfadeBgm(MusicCue.Boss, 0.8f);
        _bossArena?.Call("activate");
    }

    private void RegisterPhase3RespawnProvider()
    {
        var game = GetTree().GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("register_phase3_respawn_provider") && _bossArena != null)
        {
            game.Call("register_phase3_respawn_provider", _bossArena);
        }
    }

    private void ConnectDialogueTriggers()
    {
        if (_dialogueTriggersConnected)
        {
            return;
        }

        ConnectDialogueArea("DialogueTriggers/T01_Opening", T01Opening);
        ConnectDialogueArea("DialogueTriggers/T03_TunnelEntrance", T03TunnelEntrance);
        ConnectDialogueArea("DialogueTriggers/T04_CrystalFirst", T04CrystalFirst);
        ConnectDialogueArea("DialogueTriggers/T07_BossEntrance", T07BossEntrance);
        _dialogueTriggersConnected = true;
    }

    private void ConnectDialogueArea(string nodePath, string title)
    {
        var area = GetNodeOrNull<Area2D>(nodePath);
        if (area == null)
        {
            return;
        }

        area.BodyEntered += body => OnDialogueAreaEntered(body, title);
    }

    private void OnDialogueAreaEntered(Node2D body, string title)
    {
        if (!BodyIsPlayer(body))
        {
            return;
        }

        if (T03RequiresObservedPlayer(title))
        {
            RequestObservedStage2DialogueOnce(title);
            return;
        }

        RequestStage2DialogueOnce(title);
    }

    private static bool T03RequiresObservedPlayer(string title)
    {
        return title == T03TunnelEntrance;
    }

    private bool RequestObservedStage2DialogueOnce(string title)
    {
        if (HasDialogueSeen(title))
        {
            PendingObservedDialogueTitle = "";
            return false;
        }

        if (!IsPlayerObservedForDialogue())
        {
            PendingObservedDialogueTitle = title;
            return false;
        }

        PendingObservedDialogueTitle = "";
        ForceCameraPauseOffForObservedDialogue();
        var requested = RequestStage2DialogueOnce(title);
        if (requested)
        {
            RecordObservedDialogueCheckpoint(title);
        }
        return requested;
    }

    private void TryFlushPendingObservedDialogue()
    {
        if (string.IsNullOrEmpty(PendingObservedDialogueTitle) || !IsPlayerObservedForDialogue())
        {
            return;
        }

        var title = PendingObservedDialogueTitle;
        PendingObservedDialogueTitle = "";
        ForceCameraPauseOffForObservedDialogue();
        if (RequestStage2DialogueOnce(title))
        {
            RecordObservedDialogueCheckpoint(title);
        }
    }

    private void ForceCameraPauseOffForObservedDialogue()
    {
        ForceCameraPauseOffForStage2Flow();
    }

    private bool IsPlayerObservedForDialogue()
    {
        return player == null || player.is_main_viewport_observed();
    }

    private void RecordObservedDialogueCheckpoint(string title)
    {
        if (title != T03TunnelEntrance || player == null)
        {
            return;
        }

        var checkpointPosition = ResolveLaserTunnelSafeSpawnPosition(player.GlobalPosition);
        GdAccess.SetPlayerSavedPosition(checkpointPosition);
        EnableLaserTunnelCheckpoint();
        GdAccess.LevelModule?.Call(
            "record_checkpoint",
            StageLevelId,
            new StringName(LaserTunnelCheckpointId),
            checkpointPosition);
    }

    private Vector2 ResolveLaserTunnelSafeSpawnPosition(Vector2 fallback)
    {
        var safeSpawn = GetNodeOrNull<Node2D>(LaserTunnelSafeSpawnPath);
        return safeSpawn?.GlobalPosition ?? fallback;
    }

    private void EnableLaserTunnelCheckpoint()
    {
        var checkpoint = GetNodeOrNull<Area2D>("Mechanism/CheckpointAfterLaserTunnel");
        if (checkpoint == null)
        {
            return;
        }

        checkpoint.SetDeferred(Area2D.PropertyName.Monitoring, true);
        checkpoint.SetDeferred(Area2D.PropertyName.Monitorable, true);
    }

    private void ConnectLaserUnlockPickup()
    {
        if (_laserUnlockPickup == null || _laserUnlockConnected)
        {
            return;
        }

        _laserUnlockPickup.LaserUnlocked += OnLaserUnlocked;
        _laserUnlockConnected = true;
    }

    private void OnLaserUnlocked(PlayerComponent? playerNode)
    {
        if (playerNode == null)
        {
            return;
        }

        playerNode.unlock_laser();
        ShowLaserHintNearPlayer(playerNode);
    }

    public void ani_laser()
    {
        _ = PlayLaserMemoryDemoAsync();
    }

    public async void reveal_boss_room_focus()
    {
        if (_bossArena == null || player == null || _phantomCamera2D == null)
        {
            return;
        }

        ForceCameraPauseOffForStage2Flow();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        _bossArena.Call("reveal_boss_room_focus", player, _phantomCamera2D);
    }

    private async Task PlayLaserMemoryDemoAsync()
    {
        if (player == null)
        {
            return;
        }

        await player.play_laser_demo(GetLaserMemoryDemoDirection(), LaserMemoryDemoSeconds);
    }

    private static Vector2 GetLaserMemoryDemoDirection()
    {
        var angle = Mathf.DegToRad(30.0f);
        return Vector2.Right.Rotated(-angle).Normalized();
    }

    private void ShowLaserHintNearPlayer(PlayerComponent playerNode)
    {
        var promptHud = GetTree()?.GetFirstNodeInGroup("key_prompt_hud");
        if (promptHud != null && promptHud.HasMethod(ShowLaserHintForSecondsMethod))
        {
            promptHud.Call(ShowLaserHintForSecondsMethod, playerNode.GlobalPosition, LaserUnlockHintSeconds);
        }
    }

    private void ConnectCrystalSignals()
    {
        if (_crystalSignalsConnected)
        {
            return;
        }

        foreach (var child in GetNodeOrNull<Node>("Mechanism")?.GetChildren() ?? new Godot.Collections.Array<Node>())
        {
            if (child is Node node && node.HasSignal("crystal_destroyed"))
            {
                var callable = Callable.From<Node2D>(OnCrystalDestroyed);
                if (!node.IsConnected("crystal_destroyed", callable))
                {
                    node.Connect("crystal_destroyed", callable);
                }
            }
        }

        _crystalSignalsConnected = true;
    }

    private void OnCrystalDestroyed(Node2D crystal)
    {
        RecordCrystalBDestroyed(quickSave: true);
        RequestStage2DialogueOnce(T06CrystalDestroyed);
    }

    private void ConnectBossArenaSignals()
    {
        if (_bossArena == null || _bossArenaSignalsConnected)
        {
            return;
        }

        ConnectSignalIfNeeded(_bossArena, "boss_defeated", Callable.From(OnBossDefeated));
        _bossArenaSignalsConnected = true;
    }

    private void ConnectCheckpointCameraSafety()
    {
        if (_checkpointCameraSafetyConnected)
        {
            return;
        }

        var connectedAny = false;
        foreach (var path in new[]
        {
            "Mechanism/CheckpointAfterEyeSpikes",
            "Mechanism/CheckpointAfterCrystalPuzzle",
            "Mechanism/CheckpointAfterLaserTunnel",
        })
        {
            var checkpoint = GetNodeOrNull<Area2D>(path);
            if (checkpoint == null)
            {
                continue;
            }

            checkpoint.BodyEntered += body => OnCheckpointCameraSafetyEntered(checkpoint, body);
            connectedAny = true;
        }

        _checkpointCameraSafetyConnected = connectedAny;
    }

    private void OnCheckpointCameraSafetyEntered(Area2D checkpoint, Node2D body)
    {
        if (!BodyIsPlayer(body))
        {
            return;
        }

        var triggerCount = checkpoint.Get("trigger_count").AsInt32();
        if (triggerCount != 1)
        {
            return;
        }

        ForceCameraPauseOffForStage2Flow();
    }

    private void ForceCameraPauseOffForStage2Flow()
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

    private void OnBossDefeated()
    {
        SetStageFlag(new StringName(BossDefeatedFlag), true);
        MarkCrystalBDestroyed(quickSave: false);
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
        AudioCues.CrossfadeBgm(MusicCue.Stage, 1.0f);
        RequestStage2DialogueOnce(T09BossFall);
    }

    private bool IsBossDefeated()
    {
        return GetStageFlag(new StringName(BossDefeatedFlag), false).AsBool();
    }

    private bool IsCrystalBDestroyed()
    {
        return GetStageFlag(new StringName(CrystalBDestroyedFlag), false).AsBool();
    }

    private void MarkCrystalBDestroyed(bool quickSave)
    {
        RecordCrystalBDestroyed(quickSave);
        ApplyCrystalBDestroyedState();
    }

    private void RecordCrystalBDestroyed(bool quickSave)
    {
        if (!IsCrystalBDestroyed())
        {
            SetStageFlag(new StringName(CrystalBDestroyedFlag), true);
        }

        if (quickSave)
        {
            GdAccess.SaveSystem(GetTree())?.Call("quick_save");
        }
    }

    private void ApplyCrystalBStateIfNeeded()
    {
        if (IsCrystalBDestroyed() || IsBossDefeated())
        {
            ApplyCrystalBDestroyedState();
        }
    }

    private void ApplyCrystalBDestroyedState()
    {
        var crystal = GetNodeOrNull<Node>(PolygonCrystalBPath);
        if (crystal == null)
        {
            return;
        }

        if (crystal is CanvasItem canvasItem)
        {
            canvasItem.Visible = false;
        }
        if (crystal is Area2D area)
        {
            area.SetDeferred(Area2D.PropertyName.Monitoring, false);
            area.SetDeferred(Area2D.PropertyName.Monitorable, false);
        }
        SetCollisionEnabledRecursive(crystal, false);
        crystal.QueueFree();
    }

    private void ApplyBossDefeatedState()
    {
        _bossSequenceStarted = true;
        DisableBossArenaTrigger();
        _bossArena?.Call("apply_defeated_state");
        AudioCues.CrossfadeBgm(MusicCue.Stage, 0.8f);
    }

    private void DisableBossArenaTrigger()
    {
        var trigger = GetNodeOrNull<Area2D>("BossArenaTrigger");
        if (trigger == null)
        {
            return;
        }

        trigger.SetDeferred(Area2D.PropertyName.Monitoring, false);
        trigger.SetDeferred(Area2D.PropertyName.Monitorable, false);
        trigger.QueueFree();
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

    private void ConnectPlayerVisibilitySignal()
    {
        if (player == null || _playerVisibilityConnected)
        {
            return;
        }

        var visibility = player.GetNodeOrNull<Node>("MainViewportVisibility2D");
        if (visibility == null)
        {
            return;
        }

        ConnectSignalIfNeeded(visibility, "visibility_state_changed", Callable.From<int, int>(OnPlayerMainViewportVisibilityChanged));
        _playerVisibilityConnected = true;
    }

    private void OnPlayerMainViewportVisibilityChanged(int state, int previousState)
    {
        TryFlushPendingObservedDialogue();
    }

    private void ConnectPhase3DeathZone()
    {
        if (_phase3DeathZoneConnected)
        {
            return;
        }

        var deathZone = GetNodeOrNull<Area2D>("Phase3HorizontalChaseRoute/DeathZone");
        if (deathZone == null)
        {
            return;
        }

        deathZone.BodyEntered += OnPhase3DeathZoneBodyEntered;
        _phase3DeathZoneConnected = true;
    }

    private void ConnectPhase3EndArea()
    {
        if (_phase3EndAreaConnected)
        {
            return;
        }

        var endArea = GetNodeOrNull<Area2D>("Phase3HorizontalChaseRoute/EndArea");
        if (endArea == null)
        {
            return;
        }

        endArea.BodyEntered += OnPhase3EndAreaBodyEntered;
        _phase3EndAreaConnected = true;
    }

    private void ConfigurePhase3ChaseRoute()
    {
        if (_bossArena == null)
        {
            return;
        }

        var coordinator = _bossArena.GetNodeOrNull<Stage2Phase3ChaseCoordinator>("Phase3ChaseCoordinator");
        var chaseStart = GetNodeOrNull<Node2D>("Phase3HorizontalChaseRoute/HorizontalChaseStart");
        var playerStart = GetNodeOrNull<Node2D>("Phase3HorizontalChaseRoute/PlayerChaseStart");
        var bossStart = GetNodeOrNull<Node2D>("Phase3HorizontalChaseRoute/BossChaseStart");
        var returnPoint = GetNodeOrNull<Node2D>("Phase3HorizontalChaseRoute/ReturnPoint");
        var arrivalPortal = GetNodeOrNull<Node2D>("Phase3HorizontalChaseRoute/ReturnArrivalPortal");
        var spawner = _bossArena.GetNodeOrNull<Node>("Phase3ChasePlatformSpawner");
        var returnPortal = _bossArena.GetNodeOrNull<Node>("Phase3ReturnPortal");
        var flashRect = _bossArena.GetNodeOrNull<Node>("FlashLayer/FlashRect");
        if (coordinator == null || chaseStart == null || playerStart == null || bossStart == null)
        {
            return;
        }

        coordinator.horizontal_chase_start_path = coordinator.GetPathTo(chaseStart);
        coordinator.player_chase_start_path = coordinator.GetPathTo(playerStart);
        coordinator.boss_chase_start_path = coordinator.GetPathTo(bossStart);
        if (returnPoint != null)
        {
            coordinator.return_point_path = coordinator.GetPathTo(returnPoint);
            if (_bossArena.HasMethod("set_phase3_external_return_point"))
            {
                _bossArena.Call("set_phase3_external_return_point", returnPoint);
            }
        }
        if (arrivalPortal != null && _bossArena.HasMethod("set_phase3_external_arrival_portal"))
        {
            _bossArena.Call("set_phase3_external_arrival_portal", arrivalPortal);
        }
        if (spawner != null)
        {
            coordinator.spawner_path = coordinator.GetPathTo(spawner);
        }
        if (returnPortal != null)
        {
            coordinator.return_portal_path = coordinator.GetPathTo(returnPortal);
        }
        if (flashRect != null)
        {
            coordinator.flash_rect_path = coordinator.GetPathTo(flashRect);
        }
    }

    private void OnPhase3DeathZoneBodyEntered(Node2D body)
    {
        if (!BodyIsPlayer(body))
        {
            return;
        }

        player?.spend_observation(1.0f);
    }

    private void OnPhase3EndAreaBodyEntered(Node2D body)
    {
        if (!BodyIsPlayer(body) || _bossArena == null)
        {
            return;
        }

        var coordinator = _bossArena.GetNodeOrNull<Stage2Phase3ChaseCoordinator>("Phase3ChaseCoordinator");
        coordinator?.loop_chase_back_to_start();
    }

    private async void OnPlayerDied()
    {
        if (_deathDialogueCheckRunning)
        {
            return;
        }

        _deathDialogueCheckRunning = true;
        var stageDeathCount = IncrementStageFlagCounter(StageDeathCountFlag);
        while (player != null && player.Get("is_dead").AsBool())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }

        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        TryRequestDeathDialogue(stageDeathCount);
        _deathDialogueCheckRunning = false;
    }

    private void TryRequestDeathDialogue(int stageDeathCount)
    {
        if (ShouldSuppressDeathDialogue())
        {
            return;
        }

        if (HasDialogueSeen(T04CrystalFirst)
            && !HasDialogueSeen(T05CrystalMemory)
            && !IsCrystalBDestroyed()
            && IsLastDeathFromPolygonCrystalB())
        {
            RequestStage2DialogueOnce(T05CrystalMemory);
        }
    }

    private bool IsLastDeathFromPolygonCrystalB()
    {
        if (player == null)
        {
            return false;
        }

        var sourcePath = player.get_last_death_source_path();
        var sourceName = player.get_last_death_source_name();
        return sourceName == "PolygonCrystalB" || sourcePath.Contains(PolygonCrystalBPath);
    }

    public bool should_suppress_death_dialogue()
    {
        return ShouldSuppressDeathDialogue();
    }

    public bool is_boss_fight_active()
    {
        return _bossSequenceStarted && !IsBossDefeated();
    }

    private bool ShouldSuppressDeathDialogue()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        var isReviving = game?.Get("is_player_reviving").AsBool() == true;
        return isReviving || (_bossSequenceStarted && !IsBossDefeated());
    }

    private void OnDialogueFinished(string title)
    {
        if (title == T08BossPre)
        {
            _bossPreDialogueActive = false;
        }
    }

    private bool RequestStage2DialogueOnce(string title)
    {
        return RequestStage2Dialogue(title, rememberOnce: true);
    }

    private bool RequestStage2Dialogue(string title, bool rememberOnce)
    {
        if (rememberOnce && HasDialogueSeen(title))
        {
            return false;
        }

        if (dialogue_resource == null)
        {
            GD.PushWarning("Stage2: dialogue_resource is not assigned.");
            return false;
        }

        if (rememberOnce)
        {
            SetStageFlag(DialogueSeenFlag(title), true);
        }
        EmitSignal(SignalName.dialogue_requested, dialogue_resource, title);
        return true;
    }

    private bool HasDialogueSeen(string title)
    {
        return GetStageFlag(DialogueSeenFlag(title), false).AsBool();
    }

    private static StringName DialogueSeenFlag(string title)
    {
        return new StringName($"dialogue_seen_{title}");
    }

    private int IncrementStageFlagCounter(string flag)
    {
        var nextValue = GetStageFlag(new StringName(flag), 0).AsInt32() + 1;
        SetStageFlag(new StringName(flag), nextValue);
        return nextValue;
    }

    private Variant GetStageFlag(StringName flag, Variant defaultValue)
    {
        var levelModule = GdAccess.LevelModule;
        return levelModule != null
            ? levelModule.Call("get_stage_flag", StageLevelId, flag, defaultValue)
            : defaultValue;
    }

    private void SetStageFlag(StringName flag, Variant value)
    {
        GdAccess.LevelModule?.Call("set_stage_flag", StageLevelId, flag, value);
    }

    private void SetPlayerGameplayLocked(bool locked)
    {
        SetPlayerCanPause(!locked);
        player?.set_dialogue_control_locked(locked);
    }

    private void SetPlayerCanPause(bool enabled)
    {
        player?.Set("can_pause", enabled);
    }

    private static void SetCollisionEnabledRecursive(Node node, bool enabled)
    {
        foreach (var child in node.GetChildren())
        {
            if (child is CollisionShape2D shape)
            {
                shape.SetDeferred(CollisionShape2D.PropertyName.Disabled, !enabled);
            }
            else if (child is CollisionPolygon2D polygon)
            {
                polygon.SetDeferred(CollisionPolygon2D.PropertyName.Disabled, !enabled);
            }

            SetCollisionEnabledRecursive(child, enabled);
        }
    }

    private bool BodyIsPlayer(Node body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }

    private static void ConnectSignalIfNeeded(Node node, string signalName, Callable callable)
    {
        if (!node.HasSignal(signalName) || node.IsConnected(signalName, callable))
        {
            return;
        }

        node.Connect(signalName, callable);
    }
}
