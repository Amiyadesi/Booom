using Godot;

[GlobalClass]
public partial class Stage3MechanismGate : AnimatableBody2D
{
    [Signal] public delegate void gate_state_changedEventHandler(bool isClosed);

    [Export] public NodePath visual_root_path = new("Visual");
    [Export] public NodePath collision_root_path = new(".");
    [Export] public bool closed_on_ready = true;

    private bool _isClosed = true;

    public override void _Ready()
    {
        set_enabled(closed_on_ready);
    }

    public void open() => set_enabled(false);

    public void close() => set_enabled(true);

    public void set_closed(bool closed) => set_enabled(closed);

    public void set_enabled(bool enabled)
    {
        _isClosed = enabled;
        Visible = enabled;
        ProcessMode = enabled ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;

        if (ResolveNodePath<CanvasItem>(visual_root_path) is { } visualRoot)
        {
            visualRoot.Visible = enabled;
        }

        var collisionRoot = ResolveNodePath<Node>(collision_root_path) ?? this;
        SetCollisionEnabledRecursive(collisionRoot, enabled);
        EmitSignal(SignalName.gate_state_changed, _isClosed);
    }

    public bool is_closed() => _isClosed;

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

    private T? ResolveNodePath<T>(NodePath path) where T : Node
    {
        if (path.IsEmpty)
        {
            return null;
        }

        return GetNodeOrNull<T>(path);
    }
}
