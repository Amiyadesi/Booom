using Godot;

[GlobalClass]
public partial class FragileObstacle2D : StaticBody2D
{
    [Signal]
    public delegate void destroyedEventHandler();

    [Export]
    public StringName required_item_id = new("");

    [Export]
    public string fail_dialogue_title = "obstacle_fail";

    [Export]
    public string success_dialogue_title = "obstacle_success";

    [Export]
    public PackedScene? debris_scene;

    [Export]
    public AudioStream? destroy_sound;

    private Area2D? hurtbox;
    private bool _destroyed;
    private ulong _lastHitAttemptFrame = ulong.MaxValue;

    public override void _Ready()
    {
        hurtbox = _resolve_hurtbox();
        if (hurtbox != null)
        {
            hurtbox.AreaEntered += _on_area_entered;
        }
    }

    public Area2D? _resolve_hurtbox()
    {
        return GetNodeOrNull<Area2D>("Hurtbox") ?? GetNodeOrNull<Area2D>("Hurtbox2D");
    }

    public void _on_area_entered(Area2D area)
    {
        if (area.IsInGroup("player_attack") || area.Name == "AttackBox")
        {
            AttemptDestroyFromHit();
        }
    }

    public bool receive_hit(Area2D hitbox)
    {
        if (hitbox.IsInGroup("player_attack") || hitbox.Name == "AttackBox")
        {
            AttemptDestroyFromHit();
            return true;
        }

        return false;
    }

    private void AttemptDestroyFromHit()
    {
        var currentFrame = Engine.GetPhysicsFrames();
        if (_lastHitAttemptFrame == currentFrame)
        {
            return;
        }

        _lastHitAttemptFrame = currentFrame;
        attempt_destroy();
    }

    public void attempt_destroy()
    {
        if (_destroyed)
        {
            return;
        }

        if (!required_item_id.IsEmpty)
        {
            var playerModule = GdAccess.PlayerModule;
            if (playerModule == null || !playerModule.Call("has_item", required_item_id.ToString()).AsBool())
            {
                _trigger_fail_dialogue();
                return;
            }
        }

        _perform_destroy();
    }

    public void _trigger_fail_dialogue()
    {
        RequestStageDialogue(fail_dialogue_title);
    }

    public void _trigger_success_dialogue()
    {
        RequestStageDialogue(success_dialogue_title);
    }

    public void _perform_destroy()
    {
        if (_destroyed)
        {
            return;
        }

        _destroyed = true;
        CollisionLayer = 0;
        CollisionMask = 0;

        if (hurtbox != null)
        {
            hurtbox.SetDeferred("monitoring", false);
            hurtbox.SetDeferred("monitorable", false);
        }

        if (destroy_sound != null)
        {
            NathanHoad.SoundManager.PlaySound(destroy_sound);
        }

        if (debris_scene != null)
        {
            var debris = debris_scene.Instantiate();
            GetParent()?.AddChild(debris);
            if (debris is Node2D debris2D)
            {
                debris2D.GlobalPosition = GlobalPosition;
            }
        }

        _trigger_success_dialogue();
        EmitSignal(SignalName.destroyed);
        QueueFree();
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
