using Godot;

[GlobalClass]
public partial class ItemPickup : Area2D
{
    [Signal] public delegate void collectedEventHandler(string itemId);

    [Export]
    public string item_id = "rusty_knife";

    [Export]
    public string dialogue_title = "find_knife";

    [Export]
    public Sprite2D? show_image;

    [ExportGroup("Persistence")]
    [Export]
    public bool hide_when_item_owned = true;

    [Export]
    public int persistence_stage_id = 0;

    [Export]
    public StringName collected_flag = new("");

    private bool _inRange;
    private bool _collected;

    public override void _Ready()
    {
        if (IsAlreadyCollected())
        {
            HideCollectedPickup();
            return;
        }

        BodyEntered += _on_body_entered;
        BodyExited += _on_body_exited;
    }

    public override void _Input(InputEvent @event)
    {
        if (!_collected && _inRange && @event.IsActionPressed("interact"))
        {
            _collect();
        }
    }

    public void _on_body_entered(Node2D body)
    {
        if (_collected)
        {
            return;
        }

        if (IsPlayer(body))
        {
            _inRange = true;
            show_image?.Show();
        }
    }

    public void _on_body_exited(Node2D body)
    {
        if (IsPlayer(body))
        {
            _inRange = false;
            show_image?.Hide();
        }
    }

    public void _collect()
    {
        if (_collected)
        {
            return;
        }

        _collected = true;
        _inRange = false;
        show_image?.Hide();
        SetDeferred("monitoring", false);
        SetDeferred("monitorable", false);

        if (!string.IsNullOrEmpty(item_id))
        {
            GdAccess.PlayerModule?.Call("add_item", item_id, 1);
        }

        PersistCollectedFlag();
        EmitSignal(SignalName.collected, item_id);
        RequestStageDialogue(dialogue_title);
        QueueFree();
    }

    private static bool IsPlayer(Node2D body)
    {
        return body.IsInGroup("player") || body is CharacterBody2D;
    }

    private void RequestStageDialogue(string title)
    {
        if (string.IsNullOrEmpty(title))
        {
            return;
        }

        var currentStage = FindStageDialogueEmitter();
        if (currentStage == null)
        {
            return;
        }

        currentStage.EmitSignal("dialogue_requested", currentStage.Get("dialogue_resource"), title);
    }

    private Node? FindStageDialogueEmitter()
    {
        for (Node? node = this; node != null; node = node.GetParent())
        {
            if (node.HasSignal("dialogue_requested"))
            {
                return node;
            }
        }

        return null;
    }

    private bool IsAlreadyCollected()
    {
        if (hide_when_item_owned && !string.IsNullOrEmpty(item_id))
        {
            var playerModule = GdAccess.PlayerModule;
            if (playerModule != null && playerModule.Call("has_item", item_id).AsBool())
            {
                return true;
            }
        }

        var levelModule = GdAccess.LevelModule;
        return levelModule != null
            && levelModule.Call("get_stage_flag", ResolvePersistenceStageId(), ResolveCollectedFlag(), false).AsBool();
    }

    private void PersistCollectedFlag()
    {
        GdAccess.LevelModule?.Call("set_stage_flag", ResolvePersistenceStageId(), ResolveCollectedFlag(), true);
    }

    private int ResolvePersistenceStageId()
    {
        return persistence_stage_id > 0 ? persistence_stage_id : GdAccess.GetCurrentLevelId();
    }

    private StringName ResolveCollectedFlag()
    {
        if (!collected_flag.IsEmpty)
        {
            return collected_flag;
        }

        var stableId = string.IsNullOrEmpty(item_id) ? Name.ToString() : item_id;
        return new StringName($"pickup_{stableId}_collected");
    }

    private void HideCollectedPickup()
    {
        _collected = true;
        _inRange = false;
        show_image?.Hide();
        Monitoring = false;
        Monitorable = false;
        QueueFree();
    }
}
