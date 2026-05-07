using Godot;
using System.Threading.Tasks;

[GlobalClass]
public partial class Stage5 : BaseStage
{
    private const int StageLevelId = 5;
    private const string EndingDialogueTitle = "stage5_t01_ending";
    private const double EndingSettleSeconds = 0.35;
    private const double EndingCanvasFeedback = 0.42;
    private static readonly StringName EndingCompletedFlag = new("ending_completed");

    private Area2D? _endingTrigger;
    private CanvasLayer? _endingCanvas;
    private Button? _returnMenuButton;
    private Marker2D? _chengxiRestPoint;
    private bool _endingTriggered;
    private bool _waitingForEndingDialogue;

    public override void _Ready()
    {
        AddToGroup("stage5");
        _endingTrigger = GetNodeOrNull<Area2D>("Mechanism/EndingTrigger");
        _endingCanvas = GetNodeOrNull<CanvasLayer>("EndingCanvas");
        _returnMenuButton = GetNodeOrNull<Button>("EndingCanvas/Panel/Center/ReturnMenuButton");
        _chengxiRestPoint = GetNodeOrNull<Marker2D>("Mechanism/ChengxiRestPoint");

        if (_endingTrigger != null)
        {
            _endingTrigger.BodyEntered += OnEndingTriggerBodyEntered;
        }
        if (_endingCanvas != null)
        {
            _endingCanvas.Visible = false;
        }
        if (_returnMenuButton != null)
        {
            _returnMenuButton.Pressed += ReturnToMainMenu;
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

        ShowEndingCanvas();
    }

    private void OnDialogueFinished(string title)
    {
        if (!_waitingForEndingDialogue || title != EndingDialogueTitle)
        {
            return;
        }

        _waitingForEndingDialogue = false;
        ShowEndingCanvas();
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

    private void ShowEndingCanvas()
    {
        SetPlayerControlEnabled(false);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseEndingFeedback();
        if (_endingCanvas != null)
        {
            _endingCanvas.Visible = true;
        }
        _returnMenuButton?.GrabFocus();
    }

    private void ReturnToMainMenu()
    {
        var game = GetTree().GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("return_to_main_menu_from_ending"))
        {
            game.Call("return_to_main_menu_from_ending");
            return;
        }

        GetTree().ChangeSceneToFile("res://scenes/Game/boot_strap.tscn");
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
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("PulseWindowVignette"))
        {
            game.Call("PulseWindowVignette", EndingCanvasFeedback, 0.12, 0.36);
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

    private bool BodyIsPlayer(Node body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }
}
