using Godot;

[GlobalClass]
public partial class VisualBlock2D : Node2D
{
    private const int VisibilityNone = 0;
    private const int VisibilityPartial = 1;
    private const int VisibilityFull = 2;

    [Signal] public delegate void block_state_changedEventHandler(bool isActive);

    [Export] public NodePath visibility_path = new("MainViewportVisibility2D");
    [Export] public NodePath visual_root_path = new(".");
    [Export] public NodePath collision_root_path = new(".");
    [Export] public bool active_when_partial = true;
    [Export] public bool active_when_full = true;
    [Export] public bool disable_collision_when_hidden = true;

    private Node? _visibility;
    private CanvasItem? _visualRoot;
    private Node? _collisionRoot;
    private bool _isActive = true;

    public override void _Ready()
    {
        _visibility = ResolveNodePath<Node>(visibility_path);
        _visualRoot = ResolveNodePath<CanvasItem>(visual_root_path);
        _collisionRoot = ResolveNodePath<Node>(collision_root_path);

        if (_visibility != null)
        {
            var callable = Callable.From<int, int>(_on_visibility_state_changed);
            if (!_visibility.IsConnected("visibility_state_changed", callable))
            {
                _visibility.Connect("visibility_state_changed", callable);
            }

            if (_visibility.HasMethod("get_visibility_state"))
            {
                var state = _visibility.Call("get_visibility_state").AsInt32();
                apply_visibility_state(state);
            }
        }
    }

    public bool is_block_active() => _isActive;

    public void apply_visibility_state(int state)
    {
        var nextActive = state switch
        {
            VisibilityPartial => active_when_partial,
            VisibilityFull => active_when_full,
            _ => false,
        };

        if (_visualRoot != null)
        {
            _visualRoot.Visible = nextActive;
        }

        if (disable_collision_when_hidden && _collisionRoot != null)
        {
            SetCollisionEnabledRecursive(_collisionRoot, nextActive);
        }

        if (_isActive == nextActive)
        {
            return;
        }

        _isActive = nextActive;
        EmitSignal(SignalName.block_state_changed, _isActive);
    }

    public void _on_visibility_state_changed(int state, int previousState)
    {
        apply_visibility_state(state);
    }

    private static void SetCollisionEnabledRecursive(Node node, bool enabled)
    {
        if (node.HasMethod("set_enabled"))
        {
            node.Call("set_enabled", enabled);
            return;
        }
        if (node.HasMethod("set_closed"))
        {
            node.Call("set_closed", enabled);
            return;
        }

        if (node is CollisionShape2D shape)
        {
            shape.Disabled = !enabled;
        }
        else if (node is CollisionPolygon2D polygon)
        {
            polygon.Disabled = !enabled;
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
