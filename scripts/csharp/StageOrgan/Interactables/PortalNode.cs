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

    public override void _Ready()
    {
        BodyEntered += OnBodyEntered;
        set_enabled(enabled_on_ready);
    }

    public void set_enabled(bool enabled)
    {
        _enabled = enabled;
        Visible = enabled;
        SetDeferred(Area2D.PropertyName.Monitoring, enabled);
        SetDeferred(Area2D.PropertyName.Monitorable, enabled);
        ProcessMode = enabled ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        SetCollisionEnabledRecursive(this, enabled);
    }

    public bool is_enabled() => _enabled;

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
