using System;
using Godot;

[GlobalClass]
public partial class WindowAlignTarget : Node2D
{
    [Signal] public delegate void alignment_state_changedEventHandler(bool isAligned);
    [Signal] public delegate void alignedEventHandler();

    [Export] public Rect2I target_rect = new(new Vector2I(0, 0), new Vector2I(1280, 720));
    [Export(PropertyHint.Range, "0,128,1,suffix:px")] public int position_tolerance = 24;
    [Export(PropertyHint.Range, "0,128,1,suffix:px")] public int size_tolerance = 24;
    [Export] public NodePath glow_path = new("");
    [Export] public StringName window_id = new("");
    [Export] public bool monitor_in_process = true;

    private CanvasItem? _glow;
    private bool _isAligned;
    private bool _hasTestWindowRect;
    private Rect2I _testWindowRect;

    public override void _Ready()
    {
        _glow = ResolveNodePath<CanvasItem>(glow_path);
        SetProcess(monitor_in_process);
        update_alignment();
    }

    public override void _Process(double delta)
    {
        update_alignment();
    }

    public bool is_aligned() => _isAligned;

    public Rect2I get_target_rect() => target_rect;

    public Rect2I get_current_window_rect()
    {
        if (_hasTestWindowRect)
        {
            return _testWindowRect;
        }

        var manager = GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME);
        if (manager != null && manager.HasMethod("get_target_rect"))
        {
            return manager.Call("get_target_rect").AsRect2I();
        }

        var window = ResolveWindow();
        return window != null
            ? new Rect2I(window.Position, window.Size)
            : new Rect2I(Vector2I.Zero, Vector2I.Zero);
    }

    public void set_test_window_rect(Rect2I rect)
    {
        _hasTestWindowRect = true;
        _testWindowRect = rect;
        update_alignment();
    }

    public void clear_test_window_rect()
    {
        _hasTestWindowRect = false;
        update_alignment();
    }

    public bool evaluate_alignment_for_test(Rect2I rect)
    {
        return RectWithinTolerance(rect, target_rect, position_tolerance, size_tolerance);
    }

    public bool update_alignment()
    {
        var nextAligned = evaluate_alignment_for_test(get_current_window_rect());
        if (_glow != null)
        {
            _glow.Visible = nextAligned;
            _glow.Modulate = nextAligned
                ? new Color(0.35f, 1.0f, 0.78f, 0.72f)
                : new Color(0.35f, 1.0f, 0.78f, 0.18f);
        }

        if (_isAligned == nextAligned)
        {
            return _isAligned;
        }

        _isAligned = nextAligned;
        EmitSignal(SignalName.alignment_state_changed, _isAligned);
        if (_isAligned)
        {
            EmitSignal(SignalName.aligned);
        }

        return _isAligned;
    }

    public bool snap_window_to_target()
    {
        var manager = GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME);
        if (manager != null && manager.HasMethod("capture_base_window"))
        {
            manager.Call("capture_base_window", target_rect.Position, target_rect.Size);
            update_alignment();
            return true;
        }

        var window = ResolveWindow();
        if (window == null)
        {
            return false;
        }

        window.Position = target_rect.Position;
        window.Size = target_rect.Size;
        update_alignment();
        return true;
    }

    private Window? ResolveWindow()
    {
        if (!window_id.IsEmpty)
        {
            var manager = GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
            var managedWindow = manager?.get_window_by_id(window_id);
            if (managedWindow != null)
            {
                return managedWindow;
            }
        }

        return GetWindow();
    }

    private static bool RectWithinTolerance(Rect2I current, Rect2I target, int positionTolerance, int sizeTolerance)
    {
        return Math.Abs(current.Position.X - target.Position.X) <= positionTolerance
            && Math.Abs(current.Position.Y - target.Position.Y) <= positionTolerance
            && Math.Abs(current.Size.X - target.Size.X) <= sizeTolerance
            && Math.Abs(current.Size.Y - target.Size.Y) <= sizeTolerance;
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
