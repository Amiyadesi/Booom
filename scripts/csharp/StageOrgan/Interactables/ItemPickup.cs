using Godot;

[GlobalClass]
public partial class ItemPickup : Area2D
{
    [Export]
    public string item_id = "rusty_knife";

    [Export]
    public string dialogue_title = "find_knife";

    [Export]
    public Sprite2D? show_image;

    private bool _inRange;
    private bool _collected;

    public override void _Ready()
    {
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
        if (currentStage == null || !HasProperty(currentStage, "dialogue_resource"))
        {
            return;
        }

        currentStage.EmitSignal("dialogue_requested", currentStage.Get("dialogue_resource"), title);
    }

    private Node? FindStageDialogueEmitter()
    {
        var currentScene = GetTree()?.CurrentScene;
        if (currentScene != null && HasProperty(currentScene, "current_stage"))
        {
            var currentStage = currentScene.Get("current_stage").AsGodotObject() as Node;
            if (currentStage != null && currentStage.HasSignal("dialogue_requested"))
            {
                return currentStage;
            }
        }

        for (Node? node = this; node != null; node = node.GetParent())
        {
            if (node.HasSignal("dialogue_requested"))
            {
                return node;
            }
        }

        return null;
    }

    private static bool HasProperty(GodotObject obj, string propertyName)
    {
        foreach (var property in obj.GetPropertyList())
        {
            if (property.ContainsKey("name") && property["name"].AsString() == propertyName)
            {
                return true;
            }
        }

        return false;
    }
}
