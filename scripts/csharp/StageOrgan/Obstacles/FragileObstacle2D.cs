using Godot;
using Godot.Collections;

[GlobalClass]
public partial class FragileObstacle2D : StaticBody2D
{
    private const uint PlayerCollisionLayer = 2;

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
    public Array<Node> destroyed_cleanup_nodes = new();

    [ExportGroup("Persistence")]
    [Export]
    public bool persist_destroyed = true;

    [Export]
    public int persistence_stage_id = 0;

    [Export]
    public StringName destroyed_flag = new("");

    private Area2D? hurtbox;
    private bool _destroyed;
    private bool _failDialogueTriggered;
    private ulong _lastHitAttemptFrame = ulong.MaxValue;

    public override void _Ready()
    {
        if (IsPersistedDestroyed())
        {
            _destroyed = true;
            CollisionLayer = 0;
            CollisionMask = 0;
            CleanupDestroyedNodes();
            QueueFree();
            return;
        }

        hurtbox = _resolve_hurtbox();
        if (hurtbox != null)
        {
            hurtbox.CollisionMask |= PlayerCollisionLayer;
            hurtbox.BodyEntered += OnPlayerBodyTouched;
        }
    }

    public Area2D? _resolve_hurtbox()
    {
        return GetNodeOrNull<Area2D>("Hurtbox") ?? GetNodeOrNull<Area2D>("Hurtbox2D");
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

    private void OnPlayerBodyTouched(Node2D body)
    {
        if (_destroyed || required_item_id.IsEmpty || !BodyIsPlayer(body))
        {
            return;
        }

        var playerModule = GdAccess.PlayerModule;
        if (playerModule != null && playerModule.Call("has_item", required_item_id.ToString()).AsBool())
        {
            return;
        }

        _trigger_fail_dialogue();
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
        if (_failDialogueTriggered)
        {
            return;
        }

        _failDialogueTriggered = true;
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
        PersistDestroyedFlag();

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
            var sourceSprite = FindSourceSprite();
            var debris = debris_scene.Instantiate();
            GetParent()?.AddChild(debris);
            if (sourceSprite != null && debris.HasMethod("emit_from_sprite"))
            {
                debris.Call("emit_from_sprite", sourceSprite);
            }
            else if (debris is Node2D debris2D)
            {
                debris2D.GlobalPosition = GlobalPosition;
            }
        }

        CleanupDestroyedNodes();
        _trigger_success_dialogue();
        EmitSignal(SignalName.destroyed);
        QueueFree();
    }

    private Sprite2D? FindSourceSprite()
    {
        return GetNodeOrNull<Sprite2D>("Sprite2D") ?? FindChild("Sprite2D", true, false) as Sprite2D;
    }

    private void CleanupDestroyedNodes()
    {
        foreach (var node in destroyed_cleanup_nodes)
        {
            if (node != null && GodotObject.IsInstanceValid(node) && node != this)
            {
                node.QueueFree();
            }
        }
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

    private static bool BodyIsPlayer(Node body)
    {
        return body.Name == "PlayerComponent" || body.IsInGroup("player");
    }

    private bool IsPersistedDestroyed()
    {
        if (!persist_destroyed)
        {
            return false;
        }

        var levelModule = GdAccess.LevelModule;
        return levelModule != null
            && levelModule.Call("get_stage_flag", ResolvePersistenceStageId(), ResolveDestroyedFlag(), false).AsBool();
    }

    private void PersistDestroyedFlag()
    {
        if (!persist_destroyed)
        {
            return;
        }

        GdAccess.LevelModule?.Call("set_stage_flag", ResolvePersistenceStageId(), ResolveDestroyedFlag(), true);
    }

    private int ResolvePersistenceStageId()
    {
        return persistence_stage_id > 0 ? persistence_stage_id : GdAccess.GetCurrentLevelId();
    }

    private StringName ResolveDestroyedFlag()
    {
        return destroyed_flag.IsEmpty
            ? new StringName($"{Name}_destroyed")
            : destroyed_flag;
    }
}
