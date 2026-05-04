using System.Threading.Tasks;
using Godot;

[GlobalClass]
public partial class Stage1 : BaseStage
{
    private static readonly StringName WalkEdgeCheckpointId = new("walk_edge");
    private const int StageLevelId = 1;
    private const string HelpDialogueTitle = "help";
    private const string StartDialogueTitle = "start";
    private const string WalkEdgeDialogueTitle = "walk_edge";
    private const string FirstPauseDialogueTitle = "first_pause";
    private const string AfterSpikeDialogueTitle = "after_spike";
    private const int MainViewportVisibilityPartial = 1;
    private const int MainViewportVisibilityFull = 2;
    private const int IntroAnimationPriority = 80;
    private const int FollowCameraPriority = 10;
    private const int IntroCameraPriority = 30;
    private const double IntroCameraSweepSeconds = 1.45;
    private const double SlowIntroSweepSeconds = 5.2;
    private const double FastIntroSweepSeconds = 0.75;
    private const double IntroElectricSeconds = 1.9;
    private const double IntroObservationFillSeconds = 1.15;
    private const double HelpDialogueMaxWaitSeconds = 8.0;
    private const double IntroStartAnimationMaxWaitSeconds = 6.25;
    private static readonly StringName FirstPauseSeenFlag = new("first_pause_seen");
    private static readonly StringName AfterSpikeSeenFlag = new("after_spike_seen");

    [Export]
    public bool monitor_preview_requested = false;

    [Export(PropertyHint.Range, "0.05,0.95,0.01")]
    public float intro_help_progress_ratio = 0.62f;

    private Node? _phantomCamera2D;
    private Node? _introPathCamera;
    private Path2D? _introPath;
    private PathFollow2D? _introPathFollow;
    private Node2D? _introHelpMarker;
    private Node2D? _introCameraTarget;
    private Area2D? _walkEdgeArea;
    private Area2D? _afterSpikeArea;
    private Marker2D? _aniMarkPoint;
    private ElectricFlicker2D? _electricFlicker;
    private Node? _playerVisibility;
    private bool _walkEdgeDialogueActive;
    private bool _firstEntryDialogueActive;
    private bool _helpDialogueActive;
    private bool _menuIntroStarted;
    private bool _pauseTutorialArmed;
    private bool _waitingFirstPausePartial;
    private bool _firstPauseDialogueActive;
    private bool _afterSpikeAreaReached;
    private bool _afterSpikeDialogueActive;

    public override void _Ready()
    {
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D");
        _introPathCamera = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D2");
        _introPath = GetNodeOrNull<Path2D>("CameraZone/Path2D");
        _introPathFollow = GetNodeOrNull<PathFollow2D>("CameraZone/Path2D/IntroCameraPathFollow");
        _introHelpMarker = GetNodeOrNull<Node2D>("CameraZone/Path2D/IntroHelpMarker");
        _introCameraTarget = GetNodeOrNull<Node2D>("CameraZone/Path2D/IntroCameraPathFollow/IntroCameraTarget");
        _walkEdgeArea = GetNodeOrNull<Area2D>("Mechanism/WalkEdgeArea");
        _afterSpikeArea = GetNodeOrNull<Area2D>("Mechanism/AfterSpikeArea");
        _aniMarkPoint = GetNodeOrNull<Marker2D>("AniMarkPoint");
        _electricFlicker = GetNodeOrNull<ElectricFlicker2D>("LightLayer/ElectricFlicker2D");

        if (_walkEdgeArea != null)
        {
            _walkEdgeArea.BodyEntered += OnWalkEdgeEntered;
        }
        if (_afterSpikeArea != null)
        {
            _afterSpikeArea.BodyEntered += OnAfterSpikeEntered;
        }

        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition || monitor_preview_requested);
        if (player != null)
        {
            _phantomCamera2D?.Set("follow_target", player);
            if (_phantomCamera2D?.HasMethod("set_follow_target") == true)
            {
                _phantomCamera2D.Call("set_follow_target", player);
            }
            ConnectPlayerTutorialSignals();
        }
        if (monitor_preview_requested)
        {
            enter_monitor_preview();
            return;
        }
        SetPhantomCameraPriority(_introPathCamera, 0);
        SetPhantomCameraPriority(_phantomCamera2D, FollowCameraPriority);
        if (GdAccess.LevelModule?.Call("has_seen_stage_intro", StageLevelId).AsBool() != true)
        {
            _ = RunFirstEntrySequenceAsync();
        }
    }

    public void start_ani()
    {
        PlayPlayerAnimation(new StringName("start"), IntroAnimationPriority, true);
    }

    public void enter_monitor_preview()
    {
        monitor_preview_requested = false;
        _menuIntroStarted = false;
        _firstEntryDialogueActive = false;
        _helpDialogueActive = false;
        SetPlayerStageIntroLogicLocked(true, false);
        SetPlayerCanvasLayersVisible(false);
        SetPlayerCanPause(false);
        SetPlayerInputEnabled(false);
        SetPlayerGravityEnabled(false);
        GetKeyPromptHud()?.Call("hide_all_prompts");
        PlacePlayerAtIntroMark();
        PrepareIntroPathCamera(0.0f);
    }

    public async void begin_menu_intro_sequence()
    {
        if (_menuIntroStarted)
        {
            return;
        }

        _menuIntroStarted = true;
        _firstEntryDialogueActive = true;
        _helpDialogueActive = false;
        SetPlayerStageIntroLogicLocked(true, false);
        SetPlayerCanvasLayersVisible(false);
        SetPlayerCanPause(false);
        SetPlayerInputEnabled(false);
        SetPlayerGravityEnabled(false);
        PlacePlayerAtIntroMark();

        ShowIntroKeyHints();
        await PlayMenuIntroSweepAsync();
        HideIntroKeyHints();
        start_observation_burst();
        var observationFill = PlayPlayerIntroObservationFill();
        await PlayPlayerAnimationAndWaitAsync(new StringName("start"), IntroAnimationPriority, true, IntroStartAnimationMaxWaitSeconds);
        await WaitForOperationAsync(observationFill);

        finish_intro_lock();
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, StartDialogueTitle);
        }
    }

    private async Task RunFirstEntrySequenceAsync()
    {
        _firstEntryDialogueActive = true;
        SetPlayerStageIntroLogicLocked(true, false);
        SetPlayerCanvasLayersVisible(false);
        SetPlayerCanPause(false);
        SetPlayerInputEnabled(false);
        SetPlayerGravityEnabled(false);
        PlacePlayerAtIntroMark();

        ShowIntroKeyHints();
        start_observation_burst();
        await PlayIntroCameraSweepAsync();
        HideIntroKeyHints();
        var observationFill = PlayPlayerIntroObservationFill();
        await PlayPlayerAnimationAndWaitAsync(new StringName("start"), IntroAnimationPriority, true, IntroStartAnimationMaxWaitSeconds);
        await WaitForOperationAsync(observationFill);

        finish_intro_lock();
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, StartDialogueTitle);
        }
    }

    public async void play_intro_camera_sweep()
    {
        await PlayIntroCameraSweepAsync();
    }

    public void start_observation_burst()
    {
        _electricFlicker?.start_flicker(IntroElectricSeconds);
    }

    public void finish_intro_lock()
    {
        SetPlayerStageIntroLogicLocked(false, true);
        RestorePlayerCanvasLayers();
        ReleasePlayerAnimationPriority(IntroAnimationPriority);
        SetPlayerGravityEnabled(true);
        SetPlayerInputEnabled(false);
        SetPlayerCanPause(false);
        if (player != null)
        {
            _phantomCamera2D?.Set("follow_target", player);
            if (_phantomCamera2D?.HasMethod("set_follow_target") == true)
            {
                _phantomCamera2D.Call("set_follow_target", player);
            }
        }

        SetPhantomCameraPriority(_introPathCamera, 0);
        SetPhantomCameraPriority(_phantomCamera2D, FollowCameraPriority);
        ForcePhantomCameraSnap();
    }

    private async Task PlayIntroCameraSweepAsync()
    {
        if (!PrepareIntroPathCamera(0.0f))
        {
            return;
        }

        var tween = CreateTween();
        tween.TweenProperty(_introPathFollow, "progress_ratio", 1.0f, IntroCameraSweepSeconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.InOut);
        await ToSignal(tween, Tween.SignalName.Finished);
    }

    private async Task PlayMenuIntroSweepAsync()
    {
        if (!PrepareIntroPathCamera(0.0f))
        {
            return;
        }

        var helpRatio = Mathf.Clamp(intro_help_progress_ratio, 0.05f, 0.95f);
        var slowTween = CreateTween();
        slowTween.TweenProperty(_introPathFollow, "progress_ratio", helpRatio, SlowIntroSweepSeconds)
            .SetTrans(Tween.TransitionType.Sine)
            .SetEase(Tween.EaseType.InOut);
        await ToSignal(slowTween, Tween.SignalName.Finished);

        await RequestHelpDialogueAndWaitAsync();

        var fastTween = CreateTween();
        fastTween.TweenProperty(_introPathFollow, "progress_ratio", 1.0f, FastIntroSweepSeconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.In);
        await ToSignal(fastTween, Tween.SignalName.Finished);
    }

    private bool PrepareIntroPathCamera(float progressRatio)
    {
        if (_introPathCamera == null || _introPath == null || _introPathFollow == null || _introCameraTarget == null)
        {
            return false;
        }

        _introPathFollow.ProgressRatio = progressRatio;
        if (_introPathCamera.HasMethod("set_follow_path"))
        {
            _introPathCamera.Call("set_follow_path", _introPath);
        }
        if (_introPathCamera.HasMethod("set_follow_target"))
        {
            _introPathCamera.Call("set_follow_target", _introCameraTarget);
        }
        SetPhantomCameraPriority(_phantomCamera2D, 0);
        SetPhantomCameraPriority(_introPathCamera, IntroCameraPriority);
        if (_introPathCamera.HasMethod("teleport_position"))
        {
            _introPathCamera.Call("teleport_position");
        }
        ForcePhantomCameraSnap();
        return true;
    }

    private void PlacePlayerAtIntroMark()
    {
        if (player != null && _aniMarkPoint != null)
        {
            player.GlobalPosition = _aniMarkPoint.GlobalPosition;
            player.Set("velocity", Vector2.Zero);
        }
    }

    private void OnWalkEdgeEntered(Node2D body)
    {
        if (body != player)
        {
            return;
        }

        CallDeferred(MethodName.try_request_walk_edge_dialogue);
    }

    public void try_request_walk_edge_dialogue()
    {
        if (_walkEdgeDialogueActive)
        {
            return;
        }

        if (GdAccess.LevelModule?.Call("get_checkpoint_trigger_count", StageLevelId, WalkEdgeCheckpointId).AsInt32() != 1)
        {
            return;
        }

        _walkEdgeDialogueActive = true;
        player?.Call("freeze");
        SetPlayerCanPause(false);
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, WalkEdgeDialogueTitle);
        }
    }

    private void OnAfterSpikeEntered(Node2D body)
    {
        if (!BodyIsPlayer(body))
        {
            return;
        }

        _afterSpikeAreaReached = true;
        TryRequestAfterSpikeDialogue(GetPlayerVisibilityState());
    }

    private void OnDialogueFinished(string title)
    {
        switch (title)
        {
            case HelpDialogueTitle:
                _helpDialogueActive = false;
                break;
            case StartDialogueTitle:
                FinishFirstEntryDialogue();
                break;
            case WalkEdgeDialogueTitle:
                FinishWalkEdgeDialogue();
                break;
            case FirstPauseDialogueTitle:
                FinishFirstPauseDialogue();
                break;
            case AfterSpikeDialogueTitle:
                FinishAfterSpikeDialogue();
                break;
        }
    }

    private void FinishFirstEntryDialogue()
    {
        if (!_firstEntryDialogueActive)
        {
            return;
        }

        _firstEntryDialogueActive = false;
        GdAccess.LevelModule?.Call("mark_stage_intro_seen", StageLevelId);
        SetPlayerCanPause(true);
        SetPlayerInputEnabled(true);
    }

    private void FinishWalkEdgeDialogue()
    {
        _walkEdgeDialogueActive = false;
        SetPlayerCanPause(true);
        player?.Call("set_paused", false);
        if (!GetStageFlag(FirstPauseSeenFlag))
        {
            _pauseTutorialArmed = true;
            ShowPauseHintNearPlayer();
        }
    }

    private void OnPlayerPausePressed()
    {
        if (!_pauseTutorialArmed || GetStageFlag(FirstPauseSeenFlag))
        {
            return;
        }

        _waitingFirstPausePartial = true;
        TryRequestFirstPauseDialogue(GetPlayerVisibilityState());
    }

    private void OnPlayerVisibilityChanged(int state, int previousState)
    {
        TryRequestFirstPauseDialogue(state);
        if (_afterSpikeAreaReached)
        {
            TryRequestAfterSpikeDialogue(state);
        }
    }

    private void TryRequestFirstPauseDialogue(int visibilityState)
    {
        if (!_waitingFirstPausePartial || _firstPauseDialogueActive || GetStageFlag(FirstPauseSeenFlag))
        {
            return;
        }

        if (visibilityState != MainViewportVisibilityPartial)
        {
            return;
        }

        _firstPauseDialogueActive = true;
        _waitingFirstPausePartial = false;
        GetKeyPromptHud()?.Call("hide_pause_hint");
        player?.Call("freeze");
        SetPlayerCanPause(false);
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, FirstPauseDialogueTitle);
        }
    }

    private void FinishFirstPauseDialogue()
    {
        if (!_firstPauseDialogueActive)
        {
            return;
        }

        _firstPauseDialogueActive = false;
        _pauseTutorialArmed = false;
        _waitingFirstPausePartial = false;
        SetStageFlag(FirstPauseSeenFlag);
        SetPlayerCanPause(true);
        player?.Call("set_paused", false);
    }

    private void TryRequestAfterSpikeDialogue(int visibilityState)
    {
        if (!_afterSpikeAreaReached || _afterSpikeDialogueActive || GetStageFlag(AfterSpikeSeenFlag))
        {
            return;
        }

        if (visibilityState != MainViewportVisibilityFull)
        {
            return;
        }

        _afterSpikeDialogueActive = true;
        player?.Call("freeze");
        SetPlayerCanPause(false);
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, AfterSpikeDialogueTitle);
        }
    }

    private void FinishAfterSpikeDialogue()
    {
        if (!_afterSpikeDialogueActive)
        {
            return;
        }

        _afterSpikeDialogueActive = false;
        SetStageFlag(AfterSpikeSeenFlag);
        SetPlayerCanPause(true);
        player?.Call("set_paused", false);
    }

    private bool PlayPlayerAnimation(StringName animationName, int priority, bool force)
    {
        return GetPlayerAnimationComponent()?.Call("play", animationName, priority, force).AsBool() == true;
    }

    private async Task RequestHelpDialogueAndWaitAsync()
    {
        if (dialogue_resource == null)
        {
            return;
        }

        _helpDialogueActive = true;
        EmitSignal(SignalName.dialogue_requested, dialogue_resource, HelpDialogueTitle);
        var elapsed = 0.0;
        while (_helpDialogueActive && elapsed < HelpDialogueMaxWaitSeconds)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            elapsed += GetProcessDeltaTime();
        }

        _helpDialogueActive = false;
    }

    private async Task PlayPlayerAnimationAndWaitAsync(StringName animationName, int priority, bool force, double maxWaitSeconds)
    {
        var animationComponent = GetPlayerAnimationComponent();
        if (animationComponent == null)
        {
            return;
        }

        var finished = false;
        var finishedCallable = Callable.From<StringName>(finishedName =>
        {
            if (finishedName == animationName)
            {
                finished = true;
            }
        });
        animationComponent.Connect("animation_finished", finishedCallable);

        var played = animationComponent.Call("play", animationName, priority, force).AsBool();
        if (played)
        {
            var elapsed = 0.0;
            while (!finished && elapsed < maxWaitSeconds)
            {
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                elapsed += GetProcessDeltaTime();
            }
        }

        if (GodotObject.IsInstanceValid(animationComponent)
            && animationComponent.IsConnected("animation_finished", finishedCallable))
        {
            animationComponent.Disconnect("animation_finished", finishedCallable);
        }
    }

    private void ReleasePlayerAnimationPriority(int priority)
    {
        var animationComponent = GetPlayerAnimationComponent();
        if (animationComponent?.HasMethod("release_priority") == true)
        {
            animationComponent.Call("release_priority", priority);
        }
    }

    private GodotObject? GetPlayerAnimationComponent()
    {
        return player?.Get("animation_component").AsGodotObject();
    }

    private void SetPlayerCanPause(bool enabled)
    {
        player?.Set("can_pause", enabled);
    }

    private void SetPlayerInputEnabled(bool enabled)
    {
        SetPlayerComponentEnabled("InputComponent", enabled);
    }

    private void SetPlayerGravityEnabled(bool enabled)
    {
        SetPlayerComponentEnabled("GravityComponent", enabled);
    }

    private void ShowIntroKeyHints()
    {
        GetKeyPromptHud()?.Call("show_intro_basics");
    }

    private void HideIntroKeyHints()
    {
        GetKeyPromptHud()?.Call("hide_intro_basics");
    }

    private void ShowPauseHintNearPlayer()
    {
        if (player == null)
        {
            return;
        }

        GetKeyPromptHud()?.Call("show_pause_hint", player.GlobalPosition);
    }

    private Node? GetKeyPromptHud()
    {
        return GetTree()?.GetFirstNodeInGroup("key_prompt_hud");
    }

    private void SetPlayerStageIntroLogicLocked(bool locked, bool allowAnimation)
    {
        if (player?.HasMethod("set_stage_intro_logic_locked") == true)
        {
            player.Call("set_stage_intro_logic_locked", locked, allowAnimation);
        }
    }

    private void SetPlayerCanvasLayersVisible(bool visible)
    {
        if (player?.HasMethod("set_player_canvas_layers_visible") == true)
        {
            player.Call("set_player_canvas_layers_visible", visible);
        }
    }

    private GodotObject? PlayPlayerIntroObservationFill()
    {
        if (player == null)
        {
            return null;
        }

        SetPlayerStageIntroLogicLocked(true, true);
        if (player.HasMethod("show_intro_observation_meter"))
        {
            player.Call("show_intro_observation_meter");
        }

        return player.HasMethod("play_intro_observation_fill")
            ? player.Call("play_intro_observation_fill", IntroObservationFillSeconds).AsGodotObject()
            : null;
    }

    private void RestorePlayerCanvasLayers()
    {
        if (player?.HasMethod("restore_player_canvas_layers") == true)
        {
            player.Call("restore_player_canvas_layers");
        }
        else
        {
            SetPlayerCanvasLayersVisible(true);
        }
    }

    private async Task WaitForOperationAsync(GodotObject? operation)
    {
        if (operation != null && operation.HasSignal("completed"))
        {
            await ToSignal(operation, "completed");
        }
    }

    private void SetPlayerComponentEnabled(string componentName, bool enabled)
    {
        if (player == null)
        {
            return;
        }

        var component = player.GetNodeOrNull<Node>($"Components/{componentName}");
        component?.Set("enabled", enabled);
    }

    private void ConnectPlayerTutorialSignals()
    {
        if (player == null)
        {
            return;
        }

        var pauseCallable = Callable.From(OnPlayerPausePressed);
        if (!player.IsConnected("pause_pressed", pauseCallable))
        {
            player.Connect("pause_pressed", pauseCallable);
        }

        _playerVisibility = player.GetNodeOrNull<Node>("MainViewportVisibility2D");
        if (_playerVisibility != null)
        {
            var visibilityCallable = Callable.From<int, int>(OnPlayerVisibilityChanged);
            if (!_playerVisibility.IsConnected("visibility_state_changed", visibilityCallable))
            {
                _playerVisibility.Connect("visibility_state_changed", visibilityCallable);
            }
        }
    }

    private int GetPlayerVisibilityState()
    {
        if (_playerVisibility != null && _playerVisibility.HasMethod("get_visibility_state"))
        {
            return _playerVisibility.Call("get_visibility_state").AsInt32();
        }

        return MainViewportVisibilityFull;
    }

    private bool GetStageFlag(StringName flag)
    {
        return GdAccess.LevelModule?.Call("get_stage_flag", StageLevelId, flag, false).AsBool() == true;
    }

    private void SetStageFlag(StringName flag)
    {
        GdAccess.LevelModule?.Call("set_stage_flag", StageLevelId, flag, true);
    }

    private bool BodyIsPlayer(Node2D body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }

    private static void SetPhantomCameraPriority(Node? phantomCamera, int priority)
    {
        if (phantomCamera == null)
        {
            return;
        }

        if (phantomCamera.HasMethod("set_priority"))
        {
            phantomCamera.Call("set_priority", priority);
        }
        else
        {
            phantomCamera.Set("priority", priority);
        }
    }

    private void ForcePhantomCameraSnap()
    {
        var host = camera?.GetNodeOrNull<Node>("PhantomCameraHost");
        if (host != null && host.HasMethod("force_snap_to_active_pcam"))
        {
            host.Call("force_snap_to_active_pcam");
        }
    }
}
