using Godot;
using System.Threading.Tasks;

[GlobalClass]
public partial class Stage5 : BaseStage
{
    private const int StageLevelId = 5;
    private const string EndingDialogueTitle = "stage5_t01_ending";
    private const double EndingSettleSeconds = 0.35;
    private const double EndingCanvasFeedback = 0.42;
    private const double ShutdownFadeSeconds = 1.45;
    private static readonly StringName EndingCompletedFlag = new("ending_completed");

    private Area2D? _endingTrigger;
    private CanvasLayer? _endingCanvas;
    private Panel? _endingPanel;
    private Control? _endingCenter;
    private Button? _returnMenuButton;
    private Marker2D? _chengxiRestPoint;
    private CanvasItem? _endingGlow;
    private bool _endingTriggered;
    private bool _waitingForEndingDialogue;

    public override void _Ready()
    {
        AddToGroup("stage5");
        _endingTrigger = GetNodeOrNull<Area2D>("Mechanism/EndingTrigger");
        _endingCanvas = GetNodeOrNull<CanvasLayer>("EndingCanvas");
        _endingPanel = GetNodeOrNull<Panel>("EndingCanvas/Panel");
        _endingCenter = GetNodeOrNull<Control>("EndingCanvas/Panel/Center");
        _returnMenuButton = GetNodeOrNull<Button>("EndingCanvas/Panel/Center/ReturnMenuButton");
        _chengxiRestPoint = GetNodeOrNull<Marker2D>("Mechanism/ChengxiRestPoint");
        _endingGlow = GetNodeOrNull<CanvasItem>("Mechanism/EndingGlow");

        if (_endingTrigger != null)
        {
            _endingTrigger.BodyEntered += OnEndingTriggerBodyEntered;
        }
        if (_endingCanvas != null)
        {
            _endingCanvas.Visible = false;
        }
        if (_endingCenter != null)
        {
            _endingCenter.Visible = false;
        }
        if (_returnMenuButton != null)
        {
            _returnMenuButton.Pressed += OnReturnMenuButtonPressed;
        }

        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        AudioCues.CrossfadeBgm(MusicCue.Stage, 1.0f);
    }

    private void OnEndingTriggerBodyEntered(Node2D body)
    {
        if (_endingTriggered || !BodyIsPlayer(body))
        {
            return;
        }

        _endingTriggered = true;
        if (_endingTrigger != null)
        {
            _endingTrigger.SetDeferred(Area2D.PropertyName.Monitoring, false);
        }

        _ = RunEndingSequenceAsync();
    }

    private async Task RunEndingSequenceAsync()
    {
        AudioCues.Play(AudioCue.Checkpoint);
        await MovePlayerToRestPointAsync();
        MarkEndingCompleted();

        if (RequestStage5DialogueOnce(EndingDialogueTitle))
        {
            _waitingForEndingDialogue = true;
            return;
        }

        _ = RunBlackoutEndingAsync();
    }

    private void OnDialogueFinished(string title)
    {
        if (!_waitingForEndingDialogue || title != EndingDialogueTitle)
        {
            return;
        }

        _waitingForEndingDialogue = false;
        _ = RunBlackoutEndingAsync();
    }

    private bool RequestStage5DialogueOnce(string title)
    {
        if (HasDialogueSeen(title) || dialogue_resource == null)
        {
            return false;
        }

        SetStageFlag(DialogueSeenFlag(title), true);
        EmitSignal(SignalName.dialogue_requested, dialogue_resource, title);
        return true;
    }

    private async Task RunBlackoutEndingAsync()
    {
        SetPlayerControlEnabled(false);
        if (_endingCanvas != null)
        {
            _endingCanvas.Visible = true;
        }
        if (_endingCenter != null)
        {
            _endingCenter.Visible = false;
        }
        AudioCues.StopAllLoops(0.4f);
        AudioCues.StopBgm(1.0f);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseEndingFeedback();
        await FadeEndingGlowAsync();
        await ShowShutdownOverlayAsync();
    }

    private async Task FadeEndingGlowAsync()
    {
        if (_endingGlow == null || !GodotObject.IsInstanceValid(_endingGlow))
        {
            await ToSignal(GetTree().CreateTimer(0.25), SceneTreeTimer.SignalName.Timeout);
            return;
        }

        var tween = CreateTween();
        tween.TweenProperty(_endingGlow, CanvasItem.PropertyName.Modulate.ToString(), new Color(0.04f, 0.06f, 0.07f, 0.0f), 0.45)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.In);
        await ToSignal(tween, Tween.SignalName.Finished);
    }

    private async Task ShowShutdownOverlayAsync()
    {
        if (_endingCanvas != null)
        {
            _endingCanvas.Visible = true;
        }
        if (_endingCenter != null)
        {
            _endingCenter.Visible = false;
        }

        if (_endingPanel == null)
        {
            await ToSignal(GetTree().CreateTimer(ShutdownFadeSeconds), SceneTreeTimer.SignalName.Timeout);
            return;
        }

        _endingPanel.SelfModulate = new Color(0.0f, 0.0f, 0.0f, 0.0f);
        await ShakeGameWindowAsync(0.22, 5);

        var tween = CreateTween();
        tween.TweenProperty(_endingPanel, CanvasItem.PropertyName.SelfModulate.ToString(), new Color(0.0f, 0.0f, 0.0f, 0.92f), ShutdownFadeSeconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.In);
        await ToSignal(tween, Tween.SignalName.Finished);

        _endingPanel.SelfModulate = new Color(0.06f, 0.72f, 1.0f, 0.20f);
        await ToSignal(GetTree().CreateTimer(0.06), SceneTreeTimer.SignalName.Timeout);
        _endingPanel.SelfModulate = Colors.Black;
        await ShakeGameWindowAsync(0.18, 7);
        if (_endingCenter != null)
        {
            _endingCenter.Visible = true;
        }
    }

    private void OnReturnMenuButtonPressed()
    {
        if (GetTree()?.GetFirstNodeInGroup("game") is Game game)
        {
            game.return_to_main_menu_from_ending();
        }
    }

    private void MarkEndingCompleted()
    {
        SetStageFlag(EndingCompletedFlag, true);
        GdAccess.LevelModule?.Call("complete_level", StageLevelId.ToString(), 0, 0);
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

    private async Task MovePlayerToRestPointAsync()
    {
        if (player == null || _chengxiRestPoint == null)
        {
            SetPlayerControlEnabled(false);
            return;
        }

        SetPlayerControlEnabled(false);
        player.Velocity = Vector2.Zero;

        var tween = CreateTween();
        tween.TweenProperty(player, "global_position", _chengxiRestPoint.GlobalPosition, EndingSettleSeconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        await ToSignal(tween, Tween.SignalName.Finished);
        player.Velocity = Vector2.Zero;
    }

    private void SetPlayerControlEnabled(bool enabled)
    {
        SetPlayerComponentEnabled("InputComponent", enabled);
        SetPlayerComponentEnabled("MoveComponent", enabled);
        player?.set_dialogue_control_locked(!enabled);
    }

    private void PulseEndingFeedback()
    {
        if (GetTree()?.GetFirstNodeInGroup("game") is Game game)
        {
            game.PulseWindowVignette(EndingCanvasFeedback, 0.12, 0.36);
        }
    }

    private async Task ShakeGameWindowAsync(double seconds, int amplitude)
    {
        var window = GetWindow();
        if (window == null)
        {
            await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
            return;
        }

        var original = window.Position;
        var rng = new RandomNumberGenerator();
        rng.Randomize();
        var elapsed = 0.0;
        while (elapsed < seconds)
        {
            window.Position = original + new Vector2I(rng.RandiRange(-amplitude, amplitude), rng.RandiRange(-amplitude, amplitude));
            await ToSignal(GetTree().CreateTimer(0.035), SceneTreeTimer.SignalName.Timeout);
            elapsed += 0.035;
        }

        window.Position = original;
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

    private bool BodyIsPlayer(Node body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }
}
