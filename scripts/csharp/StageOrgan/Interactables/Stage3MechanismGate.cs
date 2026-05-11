using Godot;
using Godot.Collections;

[GlobalClass]
public partial class Stage3MechanismGate : AnimatableBody2D
{
    [Signal] public delegate void gate_state_changedEventHandler(bool isClosed);

    [Export] public NodePath visual_root_path = new(".");
    [Export] public NodePath panel_group_path = new("PanelGroup");
    [Export] public NodePath collision_root_path = new(".");
    [Export] public bool closed_on_ready = true;
    [Export] public Vector2 open_offset = new(0.0f, -108.0f);
    [Export(PropertyHint.Range, "0.0,2.0,0.01,suffix:s")] public double open_duration = 0.18;
    [Export] public Color closed_color = new(0.20f, 0.94f, 1.00f, 0.72f);
    [Export] public Color open_color = new(0.42f, 1.00f, 0.78f, 0.86f);
    [Export] public Color warning_color = new(1.00f, 0.20f, 0.16f, 0.92f);
    [Export] public Array<NodePath> light_paths = new();

    private bool _isClosed = true;
    private Tween? _panelTween;

    public override void _Ready()
    {
        EnsureDefaultLightPaths();
        set_enabled(closed_on_ready);
    }

    public void open() => set_enabled(false);

    public void close() => set_enabled(true);

    public void set_closed(bool closed) => set_enabled(closed);

    public void set_enabled(bool enabled)
    {
        _isClosed = enabled;
        Visible = true;
        ProcessMode = ProcessModeEnum.Inherit;

        if (ResolveNodePath<CanvasItem>(visual_root_path) is { } visualRoot)
        {
            visualRoot.Visible = true;
        }

        MovePanels(enabled ? Vector2.Zero : open_offset);
        ApplyLightColor(enabled ? closed_color : open_color);

        var collisionRoot = ResolveNodePath<Node>(collision_root_path) ?? this;
        SetCollisionEnabledRecursive(collisionRoot, enabled);
        EmitSignal(SignalName.gate_state_changed, _isClosed);
    }

    public bool is_closed() => _isClosed;

    public void pulse_warning()
    {
        ApplyLightColor(warning_color);
    }

    private void MovePanels(Vector2 targetPosition)
    {
        var panelGroup = ResolveNodePath<Node2D>(panel_group_path);
        if (panelGroup == null)
        {
            return;
        }

        _panelTween?.Kill();
        _panelTween = null;
        if (!IsInsideTree() || open_duration <= 0.0)
        {
            panelGroup.Position = targetPosition;
            return;
        }

        _panelTween = CreateTween();
        _panelTween.SetTrans(Tween.TransitionType.Cubic);
        _panelTween.SetEase(Tween.EaseType.Out);
        _panelTween.TweenProperty(panelGroup, "position", targetPosition, open_duration);
    }

    private void ApplyLightColor(Color color)
    {
        foreach (var lightPath in light_paths)
        {
            if (ResolveNodePath<CanvasItem>(lightPath) is { } light)
            {
                SetCanvasColor(light, color);
            }
        }
    }

    private static void SetCanvasColor(CanvasItem item, Color color)
    {
        switch (item)
        {
            case Polygon2D polygon:
                polygon.Color = color;
                break;
            case Line2D line:
                line.DefaultColor = color;
                break;
            default:
                item.Modulate = color;
                break;
        }
    }

    private void EnsureDefaultLightPaths()
    {
        if (light_paths.Count > 0)
        {
            return;
        }

        light_paths.Add(new NodePath("LightStripLeft"));
        light_paths.Add(new NodePath("LightStripRight"));
        light_paths.Add(new NodePath("LockCore"));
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

    private T? ResolveNodePath<T>(NodePath path) where T : Node
    {
        if (path.IsEmpty)
        {
            return null;
        }

        return GetNodeOrNull<T>(path);
    }
}
