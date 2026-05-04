using Godot;

[GlobalClass]
public partial class Stage3 : BaseStage
{
    private const int StageLevelId = 3;
    private const string T01Arrival = "stage3_t01_arrival";
    private const string T02WindowExpandUnlock = "stage3_t02_window_expand_unlock";
    private const string T03SqueezeFirst = "stage3_t03_squeeze_first";
    private const string T04StandAgain = "stage3_t04_stand_again";

    private bool _dialogueTriggersConnected;

    public override void _Ready()
    {
        ConnectDialogueTriggers();
        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        player?.Call("unlock_window_expand");
        CallDeferred(nameof(request_stage3_arrival_dialogue));
    }

    public void request_stage3_arrival_dialogue()
    {
        if (RequestStage3DialogueOnce(T01Arrival))
        {
            return;
        }

        RequestStage3DialogueOnce(T02WindowExpandUnlock);
    }

    private void ConnectDialogueTriggers()
    {
        if (_dialogueTriggersConnected)
        {
            return;
        }

        ConnectDialogueArea("DialogueTriggers/T03_SqueezeFirst", T03SqueezeFirst);
        ConnectDialogueArea("DialogueTriggers/T04_StandAgain", T04StandAgain);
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

        RequestStage3DialogueOnce(title);
    }

    private void OnDialogueFinished(string title)
    {
        if (title == T01Arrival)
        {
            RequestStage3DialogueOnce(T02WindowExpandUnlock);
        }
    }

    private bool RequestStage3DialogueOnce(string title)
    {
        if (HasDialogueSeen(title))
        {
            return false;
        }

        if (dialogue_resource == null)
        {
            GD.PushWarning("Stage3: dialogue_resource is not assigned.");
            return false;
        }

        SetStageFlag(DialogueSeenFlag(title), true);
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

    private bool BodyIsPlayer(Node body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }
}
