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

    [Export]
    public PackedScene? pixel_slice_burst_scene;

    [Export]
    public NodePath pixel_slice_source_path = new("Sprite2D");

    private Area2D? hurtbox;
    private bool _destroyed;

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
            attempt_destroy();
        }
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

        EmitPixelSliceBurst();
        _trigger_success_dialogue();
        EmitSignal(SignalName.destroyed);
        QueueFree();
    }

    private void EmitPixelSliceBurst()
    {
        if (pixel_slice_burst_scene == null)
        {
            return;
        }

        var source = GetNodeOrNull<Sprite2D>(pixel_slice_source_path);
        if (source == null)
        {
            return;
        }

        var burst = pixel_slice_burst_scene.Instantiate();
        GetParent()?.AddChild(burst);
        if (burst is Node2D node2D)
        {
            node2D.GlobalPosition = source.GlobalPosition;
        }

        if (burst is PixelSliceBurst2D typedBurst)
        {
            typedBurst.emit_from_sprite(source);
        }
        else if (burst.HasMethod("emit_from_sprite"))
        {
            burst.Call("emit_from_sprite", source);
        }
    }

    private void RequestStageDialogue(string title)
    {
        if (string.IsNullOrEmpty(title))
        {
            return;
        }

        var currentScene = GetTree()?.CurrentScene;
        var currentStage = currentScene?.Get("current_stage").AsGodotObject();
        if (currentStage == null || !currentStage.HasSignal("dialogue_requested"))
        {
            return;
        }

        currentStage.EmitSignal("dialogue_requested", currentStage.Get("dialogue_resource"), title);
    }
}
