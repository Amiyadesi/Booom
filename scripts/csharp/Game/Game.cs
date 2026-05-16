using System.Threading.Tasks;
using Godot;
using GodotArray = Godot.Collections.Array;

[GlobalClass]
public partial class Game : Node2D
{
    [Export]
    public Resource? stage_entered_transition;

    [Export]
    public Resource? stage_exiteded_transition;

    [Export]
    public bool start_with_menu = false;

    private const string StagePath = "res://scenes/Game/Stage/stage{0}.tscn";
    private const string GlobalDialogueResourcePath = "res://addons/dialogue_manager/dialogue_file/global.dialogue";
    private const string BootStrapScenePath = "res://scenes/Game/boot_strap.tscn";
    private const float CameraPauseAudioFadeSeconds = 0.18f;
    private static readonly Vector2I BaseGameWindowSize = new(1280, 720);

    public BaseStage? current_stage;
    public int current_stage_id = 1;
    public bool is_stage_changing;
    public bool is_camera_pause_flag;
    public bool is_player_reviving;

    private PlayerComponent? _player;
    private Node? _pauseScreen;
    private Node? _settingScreen;
    private CanvasLayer? _monitorMenuLayer;
    private Menu? _monitorMenu;
    private Camera2D? _gameCamera;
    private Node? _modularBalloon;
    private WindowBoundsManager? _windowBoundsManager;
    private ColorRect? _ctr;
    private ColorRect? _windowVignette;
    private ShaderMaterial? _windowVignetteMaterial;
    private Tween? _windowVignetteTween;
    private string _activeStageDialogueTitle = "";
    private Resource? _queuedStageDialogueResource;
    private string _queuedStageDialogueTitle = "";
    private bool _queuedStageDialoguePlayable;
    private bool _gameEntryDialogueChecked;
    private bool _shouldPlayGameEntryDialogue;
    private bool _stageDialogueActive;
    private bool _menuStartRequested;
    private Vector2I _lastPhantomCameraScreenSize = Vector2I.Zero;
    private Window? _phantomCameraScreenSizeWindow;
    private Node? _phase3RespawnProvider;
    private double _cameraPauseCooldownSeconds = 0.0;
    private double _cameraPauseCooldownTimer = 0.0;
    private bool _stageTransitionInputLocked;
    private bool _cameraPauseAudioActive;
    private bool _abnormalCloseSequenceRunning;
    private bool _cleanCloseDialogueRunning;

    public override void _Ready()
    {
        AddToGroup("game");
        GetTree().AutoAcceptQuit = false;
        
        _player = GetNode<PlayerComponent>("PlayerComponent");
        _pauseScreen = GetNode<Node>("CanvasLayer/PauseScreen");
        _settingScreen = GetNode<Node>("CanvasLayer/SettingScreen");
        _monitorMenuLayer = GetNodeOrNull<CanvasLayer>("MonitorMenuLayer");
        _monitorMenu = GetNodeOrNull<Menu>("MonitorMenuLayer/Menu");
        _gameCamera = GetNode<Camera2D>("GameCamera");
        _modularBalloon = GetNode<Node>("ModularBalloon");
        _windowBoundsManager = GetNode<WindowBoundsManager>("WindowBoundsManager");
        _ctr = GetNode<ColorRect>("%CTR");
        var tween = CreateTween();
        tween.TweenProperty(_ctr.Material, "shader_parameter/alpha", 0.0, 0.3);
        _windowVignette = GetNodeOrNull<ColorRect>("%WindowVignette");
        _windowVignetteMaterial = _windowVignette?.Material as ShaderMaterial;
        set_window_vignette_strength(0.3);
        _shouldPlayGameEntryDialogue = !start_with_menu;
        SetTransitionCoverAlpha(1.0);
        if (is_running_in_managed_window())
        {
            _windowBoundsManager.capture_base_window();
        }
        else if (!start_with_menu)
        {
            _windowBoundsManager.animate_from_screen_cover_to_base_window(BaseGameWindowSize);
        }

        connect_signals();
        lode_progress();
        if (start_with_menu)
        {
            current_stage_id = 1;
            if (_monitorMenuLayer != null)
            {
                _monitorMenuLayer.Visible = true;
            }
        }
        else
        {
            if (_monitorMenuLayer != null)
            {
                _monitorMenuLayer.Visible = false;
            }
            GdAccess.StatsModule?.Set("is_in_game_flag", true);
            _mark_active_session_unclean();
        }

        _windowBoundsManager.set_level_id(current_stage_id);
        BindPhantomCameraScreenSizeToGameWindow();
        _ = change_stage(current_stage_id, new StringName(""), !start_with_menu);
        AudioCues.CrossfadeBgm(MusicCue.Menu, 1.5f);
    }

    public override void _Process(double delta)
    {
        _cameraPauseCooldownTimer = Mathf.Max(0.0, _cameraPauseCooldownTimer - delta);
    }

    public override void _ExitTree()
    {
        SetCameraPauseAudioActive(false);
        AudioCues.StopLoop(AudioCues.PlayerLaserLoopKey);
        UnbindPhantomCameraScreenSizeWindow();
    }


    public void connect_signals()
    {
        GetWindow().CloseRequested += _on_close_requested;
        if (_player != null)
        {
            ConnectIfNeeded(_player, "pause_pressed", Callable.From(_on_pause_pressed));
            ConnectIfNeeded(_player, "died", Callable.From(_on_player_died));
        }

        if (_pauseScreen != null)
        {
            ConnectIfNeeded(_pauseScreen, "setting_pressed", Callable.From(_on_pause_setting_pressed));
            ConnectIfNeeded(_pauseScreen, "quit_pressed", Callable.From(_on_pause_quit_pressed));
        }
        if (_monitorMenu != null)
        {
            ConnectIfNeeded(_monitorMenu, "start_requested", Callable.From(begin_menu_start_sequence));
        }
    }

    public bool is_running_in_managed_window()
    {
        var manager = GetTree().GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
        return manager?.get_window_by_id(WindowManager.GAME_WINDOW_ID) == GetWindow();
    }

    public void lode_progress()
    {
        current_stage_id = GdAccess.GetCurrentLevelId();
    }

    public Task change_stage(int nextStageId)
    {
        return change_stage(nextStageId, new StringName(""), false);
    }

    public Task change_stage(int nextStageId, StringName spawnDoorId)
    {
        return change_stage(nextStageId, spawnDoorId, false);
    }

    public async Task change_stage(int nextStageId, StringName spawnDoorId, bool restoreSavedPosition)
    {
        if (is_stage_changing)
        {
            return;
        }

        is_stage_changing = true;
        SetStageTransitionInputLocked(true);
        var nextStageScene = GD.Load<PackedScene>(string.Format(StagePath, nextStageId));
        if (nextStageScene == null)
        {
            GD.PushError($"Game: stage {nextStageId} not found");
            is_stage_changing = false;
            SetStageTransitionInputLocked(false);
            return;
        }

        var monitorPreview = start_with_menu && !_menuStartRequested && nextStageId == 1;
        var oldStage = current_stage;
        var initialStageLoad = oldStage == null;
        if (oldStage != null)
        {
            _phase3RespawnProvider = null;
            set_camera_pause_cooldown_seconds(0.0);
            force_camera_pause(false);
            AudioCues.StopLoop(AudioCues.PlayerLaserLoopKey);
            var exitTween = StartTransition(stage_exiteded_transition, false);
            if (exitTween != null)
            {
                await ToSignal(exitTween, Tween.SignalName.Finished);
            }

            oldStage.Call("exit");
        }

        GdAccess.SetCurrentLevelId(nextStageId);
        var nextStageNode = nextStageScene.Instantiate();
        AddChild(nextStageNode);
        current_stage = nextStageNode as BaseStage;
        current_stage_id = nextStageId;
        _windowBoundsManager?.set_level_id(current_stage_id);

        if (current_stage != null)
        {
            current_stage.player = _player;
            current_stage.camera = _gameCamera;
            ConnectIfNeeded(current_stage, "door_travel_requested", Callable.From<int, StringName>(_on_stage_door_travel_requested));
            ConnectIfNeeded(current_stage, "dialogue_requested", Callable.From<Resource, string>(_on_stage_dialogue_requested));
            var canEnterMonitorPreview = monitorPreview && current_stage.HasMethod("enter_monitor_preview");
            if (canEnterMonitorPreview)
            {
                current_stage.Set("monitor_preview_requested", true);
            }
            current_stage.Call("enter", spawnDoorId, restoreSavedPosition);
            if (!monitorPreview)
            {
                await current_stage.SnapCameraToPlayerAsync();
            }
            if (initialStageLoad && monitorPreview)
            {
                await RevealInitialStageAfterCameraReadyAsync();
            }
        }

        if (!monitorPreview)
        {
            save_progress();
            GameEvents.EmitStageChanged(current_stage_id);
            var enterTween = StartTransition(stage_entered_transition, true);
            if (enterTween != null)
            {
                await ToSignal(enterTween, Tween.SignalName.Finished);
            }
            else if (initialStageLoad)
            {
                SetTransitionCoverAlpha(0.0);
            }
        }

        is_stage_changing = false;
        SetStageTransitionInputLocked(false);
        if (!monitorPreview)
        {
            _play_game_entry_dialogue_once();
        }
    }

    public async void begin_menu_start_sequence()
    {
        if (_menuStartRequested)
        {
            return;
        }

        _menuStartRequested = true;
        start_with_menu = false;
        if (_monitorMenu != null)
        {
            await _monitorMenu.play_start_fade();
        }
        if (_monitorMenuLayer != null)
        {
            _monitorMenuLayer.Visible = false;
        }

        _windowBoundsManager?.recenter_base_window(BaseGameWindowSize);
        _windowBoundsManager?.recenter_base_window_immediate(BaseGameWindowSize);
        StartNewGameFromMenu();
        if (current_stage != null && current_stage.HasMethod("begin_menu_intro_sequence"))
        {
            current_stage.Call("begin_menu_intro_sequence");
        }
    }

    private void StartNewGameFromMenu()
    {
        GdAccess.SaveSystem(GetTree())?.Call("new_game");
        GdAccess.SetCurrentLevelId(1);
        ResetCurrentPlayerAbilitiesForNewGame();
        GdAccess.StatsModule?.Set("is_in_game_flag", true);
        _mark_active_session_unclean();
        _windowBoundsManager?.set_level_id(1);
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
    }

    private void ResetCurrentPlayerAbilitiesForNewGame()
    {
        _player?.set_laser_unlocked(false);
        _player?.set_window_expand_unlocked(false);
    }

    public void save_progress()
    {
        GdAccess.SetCurrentLevelId(current_stage_id);
        if (_player is Node2D player2D)
        {
            var savePosition = player2D.GlobalPosition;
            if (current_stage != null && current_stage.HasMethod("get_save_progress_position"))
            {
                var overridePosition = current_stage.Call("get_save_progress_position", player2D).AsVector2();
                if (!overridePosition.IsZeroApprox())
                {
                    savePosition = overridePosition;
                }
            }

            GdAccess.SetPlayerSavedPosition(savePosition);
        }
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
    }

    private void _mark_active_session_unclean()
    {
        GdAccess.StatsModule?.Set("clean_exit", false);
        GdAccess.SaveSystem(GetTree())?.Call("save_global");
    }

    private void _play_game_entry_dialogue_once()
    {
        var levelModule = GdAccess.LevelModule;
        if (!_shouldPlayGameEntryDialogue
            || _gameEntryDialogueChecked
            || levelModule?.Call("has_seen_stage_intro", 1).AsBool() != true)
        {
            return;
        }

        _gameEntryDialogueChecked = true;
        _shouldPlayGameEntryDialogue = false;
        var hadUncleanExit = GdAccess.StatsModule?.Call("had_unclean_exit").AsBool() == true;
        var title = hadUncleanExit ? "error_quit" : "open_game";
        var resource = GD.Load<Resource>(GlobalDialogueResourcePath);
        _modularBalloon?.Call("start", resource, title, BuildDialogueExtraStates());
    }

    private void BindPhantomCameraScreenSizeToGameWindow()
    {
        if (!IsInsideTree())
        {
            return;
        }

        var window = GetWindow();
        if (window == null)
        {
            return;
        }

        if (_phantomCameraScreenSizeWindow != window)
        {
            if (_phantomCameraScreenSizeWindow != null)
            {
                _phantomCameraScreenSizeWindow.SizeChanged -= OnGameWindowSizeChanged;
            }

            _phantomCameraScreenSizeWindow = window;
            _phantomCameraScreenSizeWindow.SizeChanged += OnGameWindowSizeChanged;
        }

        SyncPhantomCameraScreenSizeToGameWindow();
    }

    private void UnbindPhantomCameraScreenSizeWindow()
    {
        if (_phantomCameraScreenSizeWindow == null)
        {
            return;
        }

        _phantomCameraScreenSizeWindow.SizeChanged -= OnGameWindowSizeChanged;
        _phantomCameraScreenSizeWindow = null;
    }

    private void OnGameWindowSizeChanged()
    {
        if (!IsInsideTree())
        {
            return;
        }

        SyncPhantomCameraScreenSizeToGameWindow();
    }

    private void SyncPhantomCameraScreenSizeToGameWindow()
    {
        if (!IsInsideTree() || !Engine.HasSingleton("PhantomCameraManager"))
        {
            return;
        }

        var window = GetWindow();
        if (window == null)
        {
            return;
        }

        var phantomCameraManager = Engine.GetSingleton("PhantomCameraManager");
        if (phantomCameraManager == null)
        {
            return;
        }

        var visibleSize = window.GetVisibleRect().Size;
        var screenSize = new Vector2I(Mathf.RoundToInt(visibleSize.X), Mathf.RoundToInt(visibleSize.Y));
        if (screenSize == Vector2I.Zero || screenSize == _lastPhantomCameraScreenSize)
        {
            var currentScreenSize = phantomCameraManager.Get("screen_size");
            if (currentScreenSize.VariantType == Variant.Type.Vector2I && currentScreenSize.AsVector2I() == screenSize)
            {
                return;
            }
        }

        phantomCameraManager.Set("screen_size", screenSize);
        _lastPhantomCameraScreenSize = screenSize;
    }

    private void _on_stage_door_travel_requested(int nextStageId, StringName targetDoorId)
    {
        force_camera_pause(false);
        AudioCues.StopLoop(AudioCues.PlayerLaserLoopKey);
        _ = change_stage(nextStageId, targetDoorId);
    }

    private void _on_stage_dialogue_requested(Resource dialogueResource, string title)
    {
        if (_stageDialogueActive)
        {
            _queuedStageDialogueResource = dialogueResource;
            _queuedStageDialogueTitle = title;
            _queuedStageDialoguePlayable = false;
            return;
        }

        StartStageDialogue(dialogueResource, title);
    }

    public void request_playable_stage_dialogue(Resource dialogueResource, string title)
    {
        if (_stageDialogueActive)
        {
            _queuedStageDialogueResource = dialogueResource;
            _queuedStageDialogueTitle = title;
            _queuedStageDialoguePlayable = true;
            return;
        }

        StartStageDialogue(dialogueResource, title, playable: true);
    }

    private void StartStageDialogue(Resource dialogueResource, string title, bool playable = false)
    {
        _activeStageDialogueTitle = title;
        _stageDialogueActive = true;
        if (_modularBalloon != null)
        {
            ConfigureStageDialogueBalloon(playable);
            _modularBalloon.Connect("dialogue_ended", Callable.From(_on_stage_dialogue_ended), (uint)ConnectFlags.OneShot);
            _modularBalloon.Call("start", dialogueResource, title, BuildDialogueExtraStates());
        }
    }

    private void ConfigureStageDialogueBalloon(bool playable)
    {
        if (_modularBalloon == null)
        {
            return;
        }

        _modularBalloon.Set("will_block_other_input", !playable);
        _modularBalloon.Set("auto_advance", playable);
        _modularBalloon.Set("auto_advance_delay", playable ? 1.15f : 1.5f);
        _modularBalloon.Set("auto_advance_mode", "text_length");
        _modularBalloon.Set("auto_advance_text_multiplier", playable ? 0.045f : 0.03f);
    }

    private GodotArray BuildDialogueExtraStates()
    {
        var states = new GodotArray();
        if (current_stage != null)
        {
            states.Add(current_stage);
        }

        states.Add(this);
        return states;
    }

    public void ani_laser()
    {
        if (current_stage != null && current_stage.HasMethod("ani_laser"))
        {
            current_stage.Call("ani_laser");
        }
    }

    private void _on_stage_dialogue_ended()
    {
        var finishedTitle = _activeStageDialogueTitle;
        current_stage?.EmitSignal(BaseStage.SignalName.dialogue_finished, finishedTitle);
        _activeStageDialogueTitle = "";
        _stageDialogueActive = false;

        if (_queuedStageDialogueResource != null)
        {
            var resource = _queuedStageDialogueResource;
            var title = _queuedStageDialogueTitle;
            var playable = _queuedStageDialoguePlayable;
            _queuedStageDialogueResource = null;
            _queuedStageDialogueTitle = "";
            _queuedStageDialoguePlayable = false;
            StartStageDialogue(resource, title, playable);
        }
    }

    private async void _on_player_died()
    {
        if (is_player_reviving || _player == null)
        {
            return;
        }

        var suppressGlobalReviveDialogue = ShouldSuppressGlobalReviveDialogue();
        is_player_reviving = true;
        StopDeathTransientLoops();
        _player.Set("can_pause", false);
        var playerModule = GdAccess.PlayerModule;
        var deathCount = (playerModule?.Get("death_count").AsInt32() ?? 0) + 1;
        playerModule?.Set("death_count", deathCount);
        var shouldPlayFirstReviveDialogue = deathCount == 1 && !suppressGlobalReviveDialogue;
        var deathAndReviveState = _player.play_death_and_revive(ResolvePlayerRespawnPosition());
        if (deathAndReviveState != null && deathAndReviveState.HasSignal("completed"))
        {
            await ToSignal(deathAndReviveState, "completed");
        }

        _player.Set("can_pause", true);
        if (shouldPlayFirstReviveDialogue)
        {
            _modularBalloon?.Call("start", GD.Load<Resource>(GlobalDialogueResourcePath), "revive", BuildDialogueExtraStates());
        }

        is_player_reviving = false;
    }

    private void StopDeathTransientLoops()
    {
        AudioCues.StopLoop(AudioCues.PlayerLaserLoopKey);
    }

    private bool ShouldSuppressGlobalReviveDialogue()
    {
        return current_stage != null
            && current_stage.HasMethod("should_suppress_death_dialogue")
            && current_stage.Call("should_suppress_death_dialogue").AsBool();
    }

    private void _on_pause_pressed()
    {
        if (_gameCamera?.ProcessMode == ProcessModeEnum.Disabled)
        {
            force_camera_pause(false);
            _cameraPauseCooldownTimer = Mathf.Max(_cameraPauseCooldownTimer, _cameraPauseCooldownSeconds);
            return;
        }

        if (_cameraPauseCooldownTimer > 0.0)
        {
            return;
        }

        if (_player != null && !_player.can_use_camera_pause())
        {
            force_camera_pause(false);
            return;
        }

        force_camera_pause(_gameCamera?.ProcessMode == ProcessModeEnum.Inherit);
        _cameraPauseCooldownTimer = Mathf.Max(_cameraPauseCooldownTimer, _cameraPauseCooldownSeconds);
    }

    public void force_camera_pause(bool paused)
    {
        is_camera_pause_flag = paused;

        if (_gameCamera == null)
        {
            is_camera_pause_flag = false;
            SetCameraPauseAudioActive(false);
            return;
        }

        if (paused)
        {
            _gameCamera.ProcessMode = ProcessModeEnum.Disabled;
        }
        else
        {
            _gameCamera.ProcessMode = ProcessModeEnum.Inherit;
        }
        SetCameraPauseAudioActive(paused);

        if (_ctr?.Material == null)
        {
            return;
        }

        var tween = CreateTween();
        tween.TweenProperty(_ctr.Material, "shader_parameter/alpha", paused ? 1.0 : 0.0, 0.3);
    }

    private void SetCameraPauseAudioActive(bool active)
    {
        if (_cameraPauseAudioActive == active)
        {
            return;
        }

        _cameraPauseAudioActive = active;
        if (active)
        {
            AudioCues.StartLoop(AudioCue.PlayerCameraPauseLoop, AudioCues.PlayerCameraPauseLoopKey, "", CameraPauseAudioFadeSeconds);
        }
        else
        {
            AudioCues.StopLoop(AudioCues.PlayerCameraPauseLoopKey, CameraPauseAudioFadeSeconds);
        }
    }

    public bool is_camera_pause_active()
    {
        return is_camera_pause_flag || _gameCamera?.ProcessMode == ProcessModeEnum.Disabled;
    }

    public Node? get_game_camera_node() => _gameCamera;

    public void set_window_vignette_strength(double strength)
    {
        _windowVignetteMaterial?.SetShaderParameter("strength", Mathf.Clamp((float)strength, 0.0f, 1.0f));
    }

    public void PulseWindowVignette(double targetStrength = 0.7, double duration = 0.3, double releaseDuration = 0.5)
    {
        if (_windowVignetteMaterial == null)
        {
            return;
        }

        _windowVignetteTween?.Kill();
        _windowVignetteTween = CreateTween();
        _windowVignetteTween.TweenProperty(_windowVignetteMaterial, "shader_parameter/strength", Mathf.Clamp((float)targetStrength, 0.0f, 1.0f), duration);
        _windowVignetteTween.TweenProperty(_windowVignetteMaterial, "shader_parameter/strength", 0.3f, releaseDuration);
    }

    public void pulse_window_vignette(double targetStrength = 0.7, double duration = 0.3, double releaseDuration = 0.5)
    {
        PulseWindowVignette(targetStrength, duration, releaseDuration);
    }

    public void seal_camera_pause(double seconds)
    {
        force_camera_pause(false);
        _player?.seal_camera_pause((float)seconds);
    }

    private void SetStageTransitionInputLocked(bool locked)
    {
        if (_stageTransitionInputLocked == locked)
        {
            return;
        }

        _stageTransitionInputLocked = locked;
        if (_player == null)
        {
            return;
        }

        _player.set_dialogue_control_locked(locked);
        _player.Set("can_pause", !locked);
    }

    public void set_camera_pause_cooldown_seconds(double seconds)
    {
        _cameraPauseCooldownSeconds = Mathf.Max(seconds, 0.0);
        if (_cameraPauseCooldownSeconds <= 0.0)
        {
            _cameraPauseCooldownTimer = 0.0;
        }
    }

    public void register_phase3_respawn_provider(Node provider)
    {
        _phase3RespawnProvider = provider;
    }

    public void clear_phase3_respawn_provider(Node provider)
    {
        if (_phase3RespawnProvider == provider)
        {
            _phase3RespawnProvider = null;
        }
    }

    private Vector2 ResolvePlayerRespawnPosition()
    {
        if (_phase3RespawnProvider != null
            && GodotObject.IsInstanceValid(_phase3RespawnProvider)
            && _phase3RespawnProvider.HasMethod("get_phase3_respawn_position"))
        {
            var respawn = _player != null
                ? _phase3RespawnProvider.Call("get_phase3_respawn_position", _player).AsVector2()
                : _phase3RespawnProvider.Call("get_phase3_respawn_position").AsVector2();
            if (!respawn.IsZeroApprox())
            {
                return respawn;
            }
        }

        return GdAccess.GetPlayerSavedPosition();
    }

    private async Task RevealInitialStageAfterCameraReadyAsync()
    {
        var tree = GetTree();
        if (tree != null)
        {
            await ToSignal(tree, SceneTree.SignalName.ProcessFrame);
        }

        if (_ctr?.Material == null)
        {
            return;
        }

        var tween = CreateTween();
        tween.TweenMethod(Callable.From<double>(SetTransitionCoverAlpha), 1.0, 0.0, 0.3);
        await ToSignal(tween, Tween.SignalName.Finished);
        SetTransitionCoverAlpha(0.0);
    }

    private void SetTransitionCoverAlpha(double alpha)
    {
        _ctr?.Material?.Set("shader_parameter/alpha", alpha);
    }

    public void return_to_main_menu_from_ending()
    {
        GdAccess.StatsModule?.Set("is_in_game_flag", false);
        GdAccess.StatsModule?.Set("clean_exit", true);
        GdAccess.SetCurrentLevelId(1);
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
        GdAccess.SaveSystem(GetTree())?.Call("save_global");

        var bootStrapScene = GD.Load<PackedScene>(BootStrapScenePath);
        var sceneManager = GdAccess.SceneManager(GetTree());
        if (bootStrapScene != null && sceneManager != null && sceneManager.HasMethod("change_scene_to_packed"))
        {
            sceneManager.Call("change_scene_to_packed", bootStrapScene, new Godot.Collections.Dictionary());
            return;
        }

        GetTree().ChangeSceneToFile(BootStrapScenePath);
    }

    public async void _on_close_requested()
    {
        if (start_with_menu && !_menuStartRequested)
        {
            GetTree().Quit();
            return;
        }

        if (_abnormalCloseSequenceRunning)
        {
            return;
        }
        if (_cleanCloseDialogueRunning)
        {
            return;
        }

        if (ShouldCloseImmediatelyForBossFight())
        {
            await QuitImmediatelyForActiveGameplayCloseAsync();
            return;
        }

        StartCleanCloseDialogue();
    }

    private void StartCleanCloseDialogue()
    {
        _cleanCloseDialogueRunning = true;
        GetTree().Paused = false;
        force_camera_pause(false);
        save_progress();
        GdAccess.StatsModule?.Set("is_in_game_flag", true);
        GdAccess.SaveSystem(GetTree())?.Call("save_global");
        PulseWindowVignette(0.72, 0.12, 0.28);

        var resource = GD.Load<Resource>(GlobalDialogueResourcePath);
        if (_modularBalloon != null && resource != null)
        {
            _modularBalloon.Call("start", resource, "close_win", BuildDialogueExtraStates());
            return;
        }

        GdAccess.SaveSystem(GetTree())?.Call("quit_cleanly");
    }

    private async Task QuitImmediatelyForActiveGameplayCloseAsync()
    {
        _abnormalCloseSequenceRunning = true;
        force_camera_pause(false);
        save_progress();
        MarkActiveGameplayCloseForResume();

        PulseWindowVignette(0.9, 0.08, 0.18);
        SetTransitionCoverAlpha(0.0);
        var tween = CreateTween();
        tween.TweenMethod(Callable.From<double>(SetTransitionCoverAlpha), 0.0, 1.0, 0.22);
        await ToSignal(tween, Tween.SignalName.Finished);
        if (IsInsideTree())
        {
            await ToSignal(GetTree().CreateTimer(0.08), SceneTreeTimer.SignalName.Timeout);
        }

        GetTree().Quit();
    }

    private bool ShouldCloseImmediatelyForBossFight()
    {
        return current_stage != null
            && current_stage.HasMethod("is_boss_fight_active")
            && current_stage.Call("is_boss_fight_active").AsBool();
    }

    private void MarkActiveGameplayCloseForResume()
    {
        GdAccess.StatsModule?.Set("clean_exit", false);
        GdAccess.StatsModule?.Set("is_in_game_flag", true);
        GdAccess.SaveSystem(GetTree())?.Call("save_global");
    }

    private void _on_pause_setting_pressed()
    {
        _pauseScreen?.Call("close_modal");
        _settingScreen?.Call("open_modal");
    }

    private void _on_pause_quit_pressed()
    {
        _pauseScreen?.Call("close_modal");
        GetTree().Paused = false;
        _on_close_requested();
    }

    private Tween? StartTransition(Resource? transition, bool reverse)
    {
        var sceneManager = GdAccess.SceneManager(GetTree());
        if (sceneManager == null || transition == null || !sceneManager.HasMethod("transition_start"))
        {
            return null;
        }

        return sceneManager.Call("transition_start", transition, reverse, GetWindow()).AsGodotObject() as Tween;
    }

    private static void ConnectIfNeeded(Node node, StringName signal, Callable callable)
    {
        if (!node.IsConnected(signal, callable))
        {
            node.Connect(signal, callable);
        }
    }

    private static void TryDisconnect(Node node, StringName signal, Callable callable)
    {
        if (node.IsConnected(signal, callable))
        {
            node.Disconnect(signal, callable);
        }
    }
}
