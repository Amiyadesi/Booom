using System.Threading.Tasks;
using Godot;

[GlobalClass]
public partial class Game : Node2D
{
    [Export]
    public Resource? stage_entered_transition;

    [Export]
    public Resource? stage_exiteded_transition;

    private const string StagePath = "res://scenes/Game/Stage/stage{0}.tscn";
    private const string GlobalDialogueResourcePath = "res://addons/dialogue_manager/dialogue_file/global.dialogue";
    private static readonly Vector2I BaseGameWindowSize = new(1280, 720);

    public BaseStage? current_stage;
    public int current_stage_id = 1;
    public bool is_stage_changing;
    public bool is_camera_pause_flag;
    public bool is_player_reviving;

    private Node? _player;
    private Node? _pauseScreen;
    private Node? _settingScreen;
    private Camera2D? _gameCamera;
    private Node? _modularBalloon;
    private WindowBoundsManager? _windowBoundsManager;
    private ColorRect? _ctr;
    private string _activeStageDialogueTitle = "";
    private bool _gameEntryDialogueChecked;
    private Vector2I _lastPhantomCameraScreenSize = Vector2I.Zero;
    private Window? _phantomCameraScreenSizeWindow;

    public override void _Ready()
    {
        AddToGroup("game");
        GetTree().AutoAcceptQuit = false;

        _player = GetNode<Node>("PlayerComponent");
        _pauseScreen = GetNode<Node>("CanvasLayer/PauseScreen");
        _settingScreen = GetNode<Node>("CanvasLayer/SettingScreen");
        _gameCamera = GetNode<Camera2D>("GameCamera");
        _modularBalloon = GetNode<Node>("ModularBalloon");
        _windowBoundsManager = GetNode<WindowBoundsManager>("WindowBoundsManager");
        _ctr = GetNode<ColorRect>("%CTR");

        if (is_running_in_managed_window())
        {
            _windowBoundsManager.capture_base_window();
        }
        else
        {
            _windowBoundsManager.animate_from_screen_cover_to_base_window(BaseGameWindowSize);
        }

        GdAccess.StatsModule?.Set("is_in_game_flag", true);
        _mark_active_session_unclean();
        connect_signals();
        lode_progress();
        _windowBoundsManager.set_level_id(current_stage_id);
        BindPhantomCameraScreenSizeToGameWindow();
        _ = change_stage(current_stage_id, new StringName(""), true);
    }

    public override void _ExitTree()
    {
        if (_phantomCameraScreenSizeWindow != null)
        {
            _phantomCameraScreenSizeWindow.SizeChanged -= OnGameWindowSizeChanged;
            _phantomCameraScreenSizeWindow = null;
        }

        if (_player != null)
        {
            TryDisconnect(_player, "pause_pressed", Callable.From(_on_pause_pressed));
            TryDisconnect(_player, "died", Callable.From(_on_player_died));
        }

        if (_pauseScreen != null)
        {
            TryDisconnect(_pauseScreen, "setting_pressed", Callable.From(_on_pause_setting_pressed));
        }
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
        var nextStageScene = GD.Load<PackedScene>(string.Format(StagePath, nextStageId));
        if (nextStageScene == null)
        {
            GD.PushError($"Game: stage {nextStageId} not found");
            is_stage_changing = false;
            return;
        }

        var oldStage = current_stage;
        if (oldStage != null)
        {
            var exitTween = StartTransition(stage_exiteded_transition, false);
            if (exitTween != null)
            {
                await ToSignal(exitTween, Tween.SignalName.Finished);
            }

            oldStage.Call("exit");
        }

        var nextStageNode = nextStageScene.Instantiate();
        AddChild(nextStageNode);
        current_stage = nextStageNode as BaseStage;
        current_stage_id = nextStageId;
        _windowBoundsManager?.set_level_id(current_stage_id);

        if (current_stage != null)
        {
            current_stage.player = _player as Node2D;
            current_stage.camera = _gameCamera;
            ConnectIfNeeded(current_stage, "door_travel_requested", Callable.From<int, StringName>(_on_stage_door_travel_requested));
            ConnectIfNeeded(current_stage, "dialogue_requested", Callable.From<Resource, string>(_on_stage_dialogue_requested));
            current_stage.Call("enter", spawnDoorId, restoreSavedPosition);
            await current_stage.SnapCameraToPlayerAsync();
        }

        save_progress();
        GameEvents.EmitStageChanged(current_stage_id);
        var enterTween = StartTransition(stage_entered_transition, true);
        if (enterTween != null)
        {
            await ToSignal(enterTween, Tween.SignalName.Finished);
        }

        is_stage_changing = false;
        _play_game_entry_dialogue_once();
    }

    public void save_progress()
    {
        GdAccess.SetCurrentLevelId(current_stage_id);
        if (_player is Node2D player2D)
        {
            GdAccess.SetPlayerSavedPosition(player2D.GlobalPosition);
        }
    }

    private void _mark_active_session_unclean()
    {
        GdAccess.StatsModule?.Set("clean_exit", false);
        GdAccess.SaveSystem(GetTree())?.Call("save_global");
    }

    private void _play_game_entry_dialogue_once()
    {
        var levelModule = GdAccess.LevelModule;
        if (_gameEntryDialogueChecked || levelModule?.Call("has_seen_stage_intro", 1).AsBool() != true)
        {
            return;
        }

        _gameEntryDialogueChecked = true;
        var hadUncleanExit = GdAccess.StatsModule?.Call("had_unclean_exit").AsBool() == true;
        var title = hadUncleanExit ? "error_quit" : "open_game";
        var resource = GD.Load<Resource>(GlobalDialogueResourcePath);
        _modularBalloon?.Call("start", resource, title);
    }

    private void BindPhantomCameraScreenSizeToGameWindow()
    {
        var window = GetWindow();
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

    private void OnGameWindowSizeChanged()
    {
        SyncPhantomCameraScreenSizeToGameWindow();
    }

    private void SyncPhantomCameraScreenSizeToGameWindow()
    {
        if (!Engine.HasSingleton("PhantomCameraManager"))
        {
            return;
        }

        var visibleSize = GetWindow().GetVisibleRect().Size;
        var screenSize = new Vector2I(Mathf.RoundToInt(visibleSize.X), Mathf.RoundToInt(visibleSize.Y));
        if (screenSize == Vector2I.Zero || screenSize == _lastPhantomCameraScreenSize)
        {
            var currentScreenSize = Engine.GetSingleton("PhantomCameraManager").Get("screen_size");
            if (currentScreenSize.VariantType == Variant.Type.Vector2I && currentScreenSize.AsVector2I() == screenSize)
            {
                return;
            }
        }

        Engine.GetSingleton("PhantomCameraManager").Set("screen_size", screenSize);
        _lastPhantomCameraScreenSize = screenSize;
    }

    private void _on_stage_door_travel_requested(int nextStageId, StringName targetDoorId)
    {
        _ = change_stage(nextStageId, targetDoorId);
    }

    private void _on_stage_dialogue_requested(Resource dialogueResource, string title)
    {
        _activeStageDialogueTitle = title;
        if (_modularBalloon != null)
        {
            _modularBalloon.Connect("dialogue_ended", Callable.From(_on_stage_dialogue_ended), (uint)ConnectFlags.OneShot);
            _modularBalloon.Call("start", dialogueResource, title);
        }
    }

    private void _on_stage_dialogue_ended()
    {
        current_stage?.EmitSignal(BaseStage.SignalName.dialogue_finished, _activeStageDialogueTitle);
        _activeStageDialogueTitle = "";
    }

    private async void _on_player_died()
    {
        if (is_player_reviving || _player == null)
        {
            return;
        }

        is_player_reviving = true;
        _player.Set("can_pause", false);
        var playerModule = GdAccess.PlayerModule;
        var deathCount = (playerModule?.Get("death_count").AsInt32() ?? 0) + 1;
        playerModule?.Set("death_count", deathCount);
        var shouldPlayFirstReviveDialogue = deathCount == 1;
        var deathAndReviveState = _player.Call("play_death_and_revive", GdAccess.GetPlayerSavedPosition()).AsGodotObject();
        if (deathAndReviveState != null && deathAndReviveState.HasSignal("completed"))
        {
            await ToSignal(deathAndReviveState, "completed");
        }

        _player.Set("can_pause", true);
        if (shouldPlayFirstReviveDialogue)
        {
            _modularBalloon?.Call("start", GD.Load<Resource>(GlobalDialogueResourcePath), "revive");
        }

        is_player_reviving = false;
    }

    private void _on_pause_pressed()
    {
        if (_player != null && _player.HasMethod("can_use_camera_pause") && !_player.Call("can_use_camera_pause").AsBool())
        {
            force_camera_pause(false);
            return;
        }

        force_camera_pause(_gameCamera?.ProcessMode == ProcessModeEnum.Inherit);
    }

    public void force_camera_pause(bool paused)
    {
        if (_gameCamera == null || _ctr?.Material == null)
        {
            return;
        }

        var tween = CreateTween();
        if (paused)
        {
            _gameCamera.ProcessMode = ProcessModeEnum.Disabled;
            tween.TweenProperty(_ctr.Material, "shader_parameter/alpha", 1.0, 0.3);
        }
        else
        {
            _gameCamera.ProcessMode = ProcessModeEnum.Inherit;
            tween.TweenProperty(_ctr.Material, "shader_parameter/alpha", 0.0, 0.3);
        }
    }

    public void seal_camera_pause(double seconds)
    {
        force_camera_pause(false);
        if (_player != null && _player.HasMethod("seal_camera_pause"))
        {
            _player.Call("seal_camera_pause", seconds);
        }
    }

    public void _on_close_requested()
    {
        save_progress();
        if (current_stage?.dialogue_resource == null)
        {
            return;
        }

        _modularBalloon?.Call("start", current_stage.dialogue_resource, "global/close_win");
    }

    private void _on_pause_setting_pressed()
    {
        _pauseScreen?.Call("close_modal");
        _settingScreen?.Call("open_modal");
    }

    private Tween? StartTransition(Resource? transition, bool reverse)
    {
        var sceneManager = GdAccess.SceneManager(GetTree());
        if (sceneManager == null || transition == null || !sceneManager.HasMethod("transition_start"))
        {
            return null;
        }

        return sceneManager.Call("transition_start", transition, reverse).AsGodotObject() as Tween;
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
