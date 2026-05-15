using Godot;

[GlobalClass]
public partial class PortalNode : Area2D
{
    [Signal] public delegate void portal_activatedEventHandler(int targetStageId, StringName targetDoorId);

    [Export(PropertyHint.Range, "1,10")] public int target_stage_id = 1;
    [Export] public StringName target_door_id = new("");
    [Export] public bool enabled_on_ready = false;
    [Export] public bool auto_travel_on_body_entered = true;
    [Export] public bool emit_door_travel = true;

    private bool _enabled;
    private Tween? _feedbackTween;

    public override void _Ready()
    {
        BodyEntered += OnBodyEntered;
        set_enabled(enabled_on_ready);
    }

    public void set_enabled(bool enabled)
    {
        _enabled = enabled;
        Visible = enabled;
        SetPortalPhysicsEnabled(enabled);
        ProcessMode = enabled ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        if (enabled)
        {
            play_spawn_feedback();
        }
    }

    public bool is_enabled() => _enabled;

    public void play_spawn_feedback()
    {
        var visualRoot = GetNodeOrNull<Node2D>("VisualRoot");
        if (visualRoot == null)
        {
            return;
        }

        _feedbackTween?.Kill();
        visualRoot.Visible = true;
        visualRoot.Scale = new Vector2(0.72f, 1.18f);
        visualRoot.Modulate = new Color(1, 1, 1, 0.0f);
        PlayOpenThenIdle();
        _feedbackTween = CreateTween();
        _feedbackTween.SetParallel(true);
        _feedbackTween.TweenProperty(visualRoot, Node2D.PropertyName.Scale.ToString(), Vector2.One, 0.28)
            .SetTrans(Tween.TransitionType.Back)
            .SetEase(Tween.EaseType.Out);
        _feedbackTween.TweenProperty(visualRoot, CanvasItem.PropertyName.Modulate.ToString(), Colors.White, 0.18);
    }

    public async void play_collapse_feedback()
    {
        _enabled = false;
        SetPortalPhysicsEnabled(false);
        ProcessMode = ProcessModeEnum.Inherit;
        Visible = true;

        var visualRoot = GetNodeOrNull<Node2D>("VisualRoot");
        if (visualRoot == null)
        {
            set_enabled(false);
            return;
        }

        _feedbackTween?.Kill();
        visualRoot.Visible = true;
        visualRoot.Modulate = Colors.White;
        PlayAnimatedSprite("collapse");

        var originalPosition = Position;
        var tween = CreateTween();
        tween.TweenProperty(this, Node2D.PropertyName.Position.ToString(), originalPosition + new Vector2(-8, 0), 0.04);
        tween.TweenProperty(this, Node2D.PropertyName.Position.ToString(), originalPosition + new Vector2(8, 0), 0.04);
        tween.TweenProperty(this, Node2D.PropertyName.Position.ToString(), originalPosition + new Vector2(-5, 0), 0.04);
        tween.TweenProperty(this, Node2D.PropertyName.Position.ToString(), originalPosition, 0.05);
        tween.Parallel().TweenProperty(visualRoot, Node2D.PropertyName.Scale.ToString(), new Vector2(0.18f, 1.45f), 0.35)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.In);
        tween.Parallel().TweenProperty(visualRoot, CanvasItem.PropertyName.Modulate.ToString(), new Color(1, 1, 1, 0.0f), 0.35);
        await ToSignal(tween, Tween.SignalName.Finished);
        if (GodotObject.IsInstanceValid(this))
        {
            Position = originalPosition;
            set_enabled(false);
        }
    }

    public void activate_for_body(Node body)
    {
        if (!_enabled || !IsPlayer(body))
        {
            return;
        }

        EmitSignal(SignalName.portal_activated, target_stage_id, target_door_id);
        if (!emit_door_travel)
        {
            return;
        }

        var stage = FindOwningStage();
        stage?.EmitSignal(BaseStage.SignalName.door_travel_requested, target_stage_id, target_door_id);
    }

    private void OnBodyEntered(Node2D body)
    {
        if (auto_travel_on_body_entered)
        {
            activate_for_body(body);
        }
    }

    private void SetPortalPhysicsEnabled(bool enabled)
    {
        SetDeferred(Area2D.PropertyName.Monitoring, enabled);
        SetDeferred(Area2D.PropertyName.Monitorable, enabled);
        SetCollisionEnabledRecursive(this, enabled);
    }

    private void PlayAnimatedSprite(string animationName)
    {
        var sprite = GetNodeOrNull<AnimatedSprite2D>("VisualRoot/AnimatedSprite2D");
        if (sprite == null)
        {
            return;
        }

        if (sprite.SpriteFrames != null && sprite.SpriteFrames.HasAnimation(animationName))
        {
            sprite.Play(animationName);
            return;
        }

        if (sprite.SpriteFrames != null && sprite.SpriteFrames.HasAnimation("idle"))
        {
            sprite.Play("idle");
        }
    }

    private async void PlayOpenThenIdle()
    {
        var sprite = GetNodeOrNull<AnimatedSprite2D>("VisualRoot/AnimatedSprite2D");
        if (sprite == null)
        {
            return;
        }

        if (sprite.SpriteFrames == null || !sprite.SpriteFrames.HasAnimation("open"))
        {
            PlayAnimatedSprite("idle");
            return;
        }

        sprite.Play("open");
        await ToSignal(sprite, AnimatedSprite2D.SignalName.AnimationFinished);
        if (!GodotObject.IsInstanceValid(sprite) || !_enabled)
        {
            return;
        }

        PlayAnimatedSprite("idle");
    }

    private BaseStage? FindOwningStage()
    {
        var node = GetParent();
        while (node != null)
        {
            if (node is BaseStage stage)
            {
                return stage;
            }

            node = node.GetParent();
        }

        return null;
    }

    private static bool IsPlayer(Node body)
    {
        return body is PlayerComponent || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }

    private static void SetCollisionEnabledRecursive(Node node, bool enabled)
    {
        if (node is CollisionShape2D shape)
        {
            shape.SetDeferred(CollisionShape2D.PropertyName.Disabled, !enabled);
        }
        else if (node is CollisionPolygon2D polygon)
        {
            polygon.SetDeferred(CollisionPolygon2D.PropertyName.Disabled, !enabled);
        }

        foreach (var child in node.GetChildren())
        {
            SetCollisionEnabledRecursive(child, enabled);
        }
    }
}
