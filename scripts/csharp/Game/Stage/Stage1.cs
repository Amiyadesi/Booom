using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class Stage1 : BaseStage
{
    private static readonly StringName WalkEdgeCheckpointId = new("walk_edge");
    private const int StageLevelId = 1;
    private const string HelpDialogueTitle = "help";
    private const string StartDialogueTitle = "start";
    private const string WalkEdgeDialogueTitle = "walk_edge";
    private const string PlatformTeleDialogueTitle = "platfrom_tele";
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
    private const double IntroStartAnimationMaxWaitSeconds = 6.25;
    private const string ObservationBurstSceneUid = "uid://bi3y88skgxsgu";
    private static readonly StringName FirstPauseSeenFlag = new("first_pause_seen");
    private static readonly StringName AfterSpikeSeenFlag = new("after_spike_seen");
    private static readonly StringName PlatformTeleSeenFlag = new("platfrom_tele_seen");
    private static readonly StringName WeaponPlatformStoryCompleteFlag = new("weapon_platform_story_complete");
    private static readonly StringName HideAllPromptsMethod = new("hide_all_prompts");
    private static readonly StringName ShowIntroBasicsMethod = new("show_intro_basics");
    private static readonly StringName HideIntroBasicsMethod = new("hide_intro_basics");
    private static readonly StringName ShowPauseHintMethod = new("show_pause_hint");
    private static readonly StringName HidePauseHintMethod = new("hide_pause_hint");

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
    private CanvasModulate? _canvasModulate;
    private PackedScene? _observationBurstScene;
    private EyeObservedState? _stage1EyeState;
    private EyeTeleportPoint? _weaponPointNearDoor;
    private EyeTeleportPoint? _weaponPointInside;
    private EyeTeleportPoint? _weaponPointOutside;
    private FragileObstacle2D? _fragileObstacle;
    private ItemPickup? _itemPickup;
    private Node? _playerVisibility;
    private Color _baseCanvasModulate = new(0.62326896f, 0.623269f, 0.623269f, 1.0f);
    private Tween? _stageMoodTween;
    private bool _walkEdgeDialogueActive;
    private bool _firstEntryDialogueActive;
    private bool _helpDialogueActive;
    private bool _menuIntroStarted;
    private bool _pauseTutorialArmed;
    private bool _waitingFirstPausePartial;
    private bool _firstPauseDialogueActive;
    private bool _afterSpikeAreaReached;
    private bool _afterSpikeDialogueActive;
    private bool _stage1EyeStoryActive;
    private bool _stage1EyeStoryArmed;
    private bool _firstPausePlayerFrozen;
    private bool _firstPausePreviousPaused;
    private bool _firstPausePreviousCanPause;
    private int _stage1EyeTeleportCount;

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
        _canvasModulate = GetNodeOrNull<CanvasModulate>("CanvasModulate");
        _stage1EyeState = GetNodeOrNull<EyeObservedState>("Mechanism/EyeTeleportPlatform/EyeObservedState");
        _weaponPointNearDoor = GetNodeOrNull<EyeTeleportPoint>("Mechanism/EyeTeleportPoints/WeaponPointNearDoor");
        _weaponPointInside = GetNodeOrNull<EyeTeleportPoint>("Mechanism/EyeTeleportPoints/WeaponPointInside");
        _weaponPointOutside = GetNodeOrNull<EyeTeleportPoint>("Mechanism/EyeTeleportPoints/WeaponPointOutside");
        _fragileObstacle = GetNodeOrNull<FragileObstacle2D>("Mechanism/FragileObstacle2D");
        _itemPickup = GetNodeOrNull<ItemPickup>("Mechanism/ItemPickup");
        if (_canvasModulate != null)
        {
            _baseCanvasModulate = _canvasModulate.Color;
        }

        if (_walkEdgeArea != null)
        {
            _walkEdgeArea.BodyEntered += OnWalkEdgeEntered;
        }
        if (_afterSpikeArea != null)
        {
            _afterSpikeArea.BodyEntered += OnAfterSpikeEntered;
        }
        if (_stage1EyeState != null)
        {
            var teleportedCallable = Callable.From<EyeTeleportPoint>(OnStage1EyeTeleported);
            if (!_stage1EyeState.IsConnected("teleported", teleportedCallable))
            {
                _stage1EyeState.Connect("teleported", teleportedCallable);
            }
        }
        if (_fragileObstacle != null)
        {
            var destroyedCallable = Callable.From(OnStage1FragileObstacleDestroyed);
            if (!_fragileObstacle.IsConnected("destroyed", destroyedCallable))
            {
                _fragileObstacle.Connect("destroyed", destroyedCallable);
            }
        }
        if (_itemPickup != null)
        {
            var collectedCallable = Callable.From<string>(OnWeaponPickupCollected);
            if (!_itemPickup.IsConnected("collected", collectedCallable))
            {
                _itemPickup.Connect("collected", collectedCallable);
            }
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
        ConfigureStage1EyePlatformStory();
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
        else
        {
            ArmStage1EyePlatformStory();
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
        CallKeyPromptHud(HideAllPromptsMethod);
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
        PreparePlayerIntroObservationAnimation();
        await PlayPlayerAnimationAndWaitAsync(new StringName("start"), IntroAnimationPriority, true, IntroStartAnimationMaxWaitSeconds);
        CompletePlayerIntroObservationAnimation();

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
        await PlayMenuIntroSweepAsync();
        HideIntroKeyHints();
        start_observation_burst();
        PreparePlayerIntroObservationAnimation();
        await PlayPlayerAnimationAndWaitAsync(new StringName("start"), IntroAnimationPriority, true, IntroStartAnimationMaxWaitSeconds);
        CompletePlayerIntroObservationAnimation();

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
        var origin = player?.GlobalPosition ?? _aniMarkPoint?.GlobalPosition ?? GlobalPosition;
        SpawnObservationBurst(origin);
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
        ForcePhantomCameraSnap(_phantomCamera2D);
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
        ForcePhantomCameraSnap(_introPathCamera);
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
        BeginSpikeCorridorFearBeat();
        SetPlayerDialogueControlLocked(true);
        SetPlayerCanPause(false);
        SetPlayerInputEnabled(false);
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
            case PlatformTeleDialogueTitle:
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
        ArmStage1EyePlatformStory();
    }

    private void FinishWalkEdgeDialogue()
    {
        _walkEdgeDialogueActive = false;
        SetPlayerInputEnabled(true);
        SetPlayerCanPause(true);
        SetPlayerDialogueControlLocked(false);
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
        CallKeyPromptHud(HidePauseHintMethod);
        DarkenSpikeCorridorBeat();
        FreezePlayerForFirstPauseDialogue();
        SetPlayerDialogueControlLocked(true);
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
        SetPlayerDialogueControlLocked(false);
        ReleaseFirstPauseDialogueFreeze();
    }

    private void FreezePlayerForFirstPauseDialogue()
    {
        if (player == null || _firstPausePlayerFrozen)
        {
            return;
        }

        _firstPausePlayerFrozen = true;
        _firstPausePreviousPaused = player.is_paused;
        _firstPausePreviousCanPause = player.can_pause;
        player.freeze();
    }

    private void ReleaseFirstPauseDialogueFreeze()
    {
        if (player == null || !_firstPausePlayerFrozen)
        {
            return;
        }

        _firstPausePlayerFrozen = false;
        player.set_paused(_firstPausePreviousPaused);
        SetPlayerCanPause(_firstPausePreviousCanPause);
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
        SetPlayerDialogueControlLocked(true);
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
        RestoreSpikeCorridorBeat();
        SetPlayerCanPause(true);
        SetPlayerDialogueControlLocked(false);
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
        while (_helpDialogueActive)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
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

    private void SetPlayerDialogueControlLocked(bool locked)
    {
        player?.set_dialogue_control_locked(locked);
    }

    private void ShowIntroKeyHints()
    {
        CallKeyPromptHud(ShowIntroBasicsMethod);
    }

    private void HideIntroKeyHints()
    {
        CallKeyPromptHud(HideIntroBasicsMethod);
    }

    private void ShowPauseHintNearPlayer()
    {
        if (player == null)
        {
            return;
        }

        CallKeyPromptHud(ShowPauseHintMethod, player.GlobalPosition);
    }

    private void CallKeyPromptHud(StringName method, params Variant[] args)
    {
        var hud = GetKeyPromptHud(method);
        if (hud != null)
        {
            hud.Call(method, args);
        }
    }

    private Node? GetKeyPromptHud(StringName requiredMethod)
    {
        var tree = GetTree();
        if (tree == null)
        {
            return null;
        }

        foreach (var node in tree.GetNodesInGroup("key_prompt_hud"))
        {
            if (node is Node hud && hud.HasMethod(requiredMethod))
            {
                return hud;
            }
        }

        return null;
    }

    private void ConfigureStage1EyePlatformStory()
    {
        _stage1EyeTeleportCount = 0;
        if (_stage1EyeState == null)
        {
            return;
        }

        if (GetStageFlag(WeaponPlatformStoryCompleteFlag) || PlayerHasItem("rusty_knife"))
        {
            _stage1EyeStoryActive = false;
            _stage1EyeStoryArmed = false;
            _stage1EyeState.clear_scripted_teleport_sequence();
            _stage1EyeState.teleport_when_unobserved = true;
            return;
        }

        _stage1EyeStoryActive = true;
        _stage1EyeStoryArmed = false;
        _stage1EyeState.teleport_when_unobserved = false;
        var points = new Array<EyeTeleportPoint>();
        if (_weaponPointNearDoor != null)
        {
            points.Add(_weaponPointNearDoor);
        }
        if (_weaponPointInside != null)
        {
            points.Add(_weaponPointInside);
        }

        _stage1EyeState.set_scripted_teleport_points(points);
        if (_weaponPointOutside != null)
        {
            PlaceStage1EyePlatformAtPoint(_weaponPointOutside);
        }
    }

    private void ArmStage1EyePlatformStory()
    {
        if (!_stage1EyeStoryActive || _stage1EyeStoryArmed || _stage1EyeState == null)
        {
            return;
        }

        _stage1EyeStoryArmed = true;
        _stage1EyeState.teleport_when_unobserved = true;
    }

    private void PlaceStage1EyePlatformAtPoint(EyeTeleportPoint point)
    {
        if (_stage1EyeState == null)
        {
            return;
        }

        var target = _stage1EyeState.GetParent<Node2D>();
        if (target == null)
        {
            return;
        }

        _stage1EyeState._perform_teleport(target.GlobalPosition, point.GlobalPosition);
    }

    private void OnStage1EyeTeleported(EyeTeleportPoint targetPoint)
    {
        if (!_stage1EyeStoryActive)
        {
            return;
        }

        if (!_stage1EyeStoryArmed)
        {
            return;
        }

        _stage1EyeTeleportCount++;
        if (_stage1EyeTeleportCount == 1 && !GetStageFlag(PlatformTeleSeenFlag))
        {
            SetStageFlag(PlatformTeleSeenFlag);
            if (dialogue_resource != null)
            {
                EmitSignal(SignalName.dialogue_requested, dialogue_resource, PlatformTeleDialogueTitle);
            }
        }

        if (targetPoint == _weaponPointInside && _stage1EyeState != null)
        {
            _stage1EyeState.teleport_when_unobserved = false;
        }
    }

    private void OnStage1FragileObstacleDestroyed()
    {
        _stage1EyeStoryActive = false;
        _stage1EyeStoryArmed = false;
        SetStageFlag(WeaponPlatformStoryCompleteFlag);
        if (_stage1EyeState != null)
        {
            _stage1EyeState.clear_scripted_teleport_sequence();
            _stage1EyeState.teleport_when_unobserved = true;
        }
    }

    private void OnWeaponPickupCollected(string itemId)
    {
        if (itemId != "rusty_knife")
        {
            return;
        }

        _ = PlayWeaponPickupBeatAsync();
    }

    private async Task PlayWeaponPickupBeatAsync()
    {
        SetPlayerInputEnabled(false);
        SpawnObservationBurst(player?.GlobalPosition ?? GlobalPosition);
        player?.flash_white();
        await ToSignal(GetTree().CreateTimer(0.32), SceneTreeTimer.SignalName.Timeout);
        SetPlayerInputEnabled(true);
    }

    private void SetPlayerStageIntroLogicLocked(bool locked, bool allowAnimation)
    {
        player?.set_stage_intro_logic_locked(locked, allowAnimation);
    }

    private void SetPlayerCanvasLayersVisible(bool visible)
    {
        player?.set_player_canvas_layers_visible(visible);
    }

    private void PreparePlayerIntroObservationAnimation()
    {
        if (player == null)
        {
            return;
        }

        SetPlayerStageIntroLogicLocked(true, true);
        player.prepare_intro_observation_animation();
    }

    private void CompletePlayerIntroObservationAnimation()
    {
        player?.complete_intro_observation_animation();
    }

    private void SpawnObservationBurst(Vector2 globalPosition)
    {
        _observationBurstScene ??= ResourceLoader.Load<PackedScene>(ObservationBurstSceneUid);
        if (_observationBurstScene == null)
        {
            return;
        }

        var instance = _observationBurstScene.Instantiate<Node2D>();
        AddChild(instance);
        instance.GlobalPosition = globalPosition;
        if (instance is GpuParticles2D gpuParticles)
        {
            gpuParticles.Restart();
            gpuParticles.Emitting = true;
            QueueFreeVfxAfter(gpuParticles, gpuParticles.Lifetime + 0.25);
        }
        else
        {
            QueueFreeVfxAfter(instance, 1.2);
        }
    }

    private async void QueueFreeVfxAfter(Node node, double seconds)
    {
        await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
        if (GodotObject.IsInstanceValid(node))
        {
            node.QueueFree();
        }
    }

    private void BeginSpikeCorridorFearBeat()
    {
        TweenRouteCameraZoom(new Vector2(2.2f, 2.2f), 0.5);
    }

    private void DarkenSpikeCorridorBeat()
    {
        var darker = new Color(
            _baseCanvasModulate.R * 0.9f,
            _baseCanvasModulate.G * 0.9f,
            _baseCanvasModulate.B * 0.9f,
            _baseCanvasModulate.A
        );
        TweenCanvasModulate(darker, 0.35);
    }

    private void RestoreSpikeCorridorBeat()
    {
        TweenRouteCameraZoom(new Vector2(2.0f, 2.0f), 0.45);
        TweenCanvasModulate(_baseCanvasModulate, 0.45);
    }

    private void TweenRouteCameraZoom(Vector2 zoom, double seconds)
    {
        if (_phantomCamera2D == null)
        {
            return;
        }

        var tween = CreateTween();
        tween.TweenProperty(_phantomCamera2D, "zoom", zoom, seconds);
    }

    private void TweenCanvasModulate(Color color, double seconds)
    {
        if (_canvasModulate == null)
        {
            return;
        }

        _stageMoodTween?.Kill();
        _stageMoodTween = CreateTween();
        _stageMoodTween.TweenProperty(_canvasModulate, "color", color, seconds);
    }

    private void RestorePlayerCanvasLayers()
    {
        player?.restore_player_canvas_layers();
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

    private static bool PlayerHasItem(string itemId)
    {
        return GdAccess.PlayerModule?.Call("has_item", itemId).AsBool() == true;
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

    private void ForcePhantomCameraSnap(Node? desiredPhantomCamera = null)
    {
        var host = camera?.GetNodeOrNull<Node>("PhantomCameraHost");
        if (host != null && host.HasMethod("force_snap_to_active_pcam"))
        {
            if (desiredPhantomCamera != null && host.HasMethod("_check_pcam_priority"))
            {
                host.Call("_check_pcam_priority", desiredPhantomCamera);
            }
            host.Call("force_snap_to_active_pcam");
        }
    }
}
