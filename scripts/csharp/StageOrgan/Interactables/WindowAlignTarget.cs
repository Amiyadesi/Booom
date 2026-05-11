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
    [Export] public StringName alignment_zone_id = new("");
    [Export] public bool monitor_in_process = true;
    [Export] public bool show_alignment_zone_on_ready = true;
    [Export] public bool hide_alignment_zone_on_exit = true;
    [Export] public bool use_actual_window_for_alignment_zone = true;
    [Export] public bool latch_when_aligned = false;
    [Export(PropertyHint.Range, "0.0,2.0,0.05,suffix:s")] public double stable_alignment_seconds = 0.3;
    [Export] public bool snap_when_stably_aligned = true;

    private CanvasItem? _glow;
    private bool _isAligned;
    private bool _stableAlignedEmitted;
    private double _stableAlignmentTimer;
    private bool _hasLastAlignedRect;
    private Rect2I _lastAlignedRect;
    private bool _hasTestWindowRect;
    private Rect2I _testWindowRect;

    public override void _Ready()
    {
        _glow = ResolveNodePath<CanvasItem>(glow_path);
        if (!alignment_zone_id.IsEmpty && show_alignment_zone_on_ready)
        {
            ResolveWindowManager()?.show_alignment_zone(alignment_zone_id, target_rect);
        }
        SetProcess(monitor_in_process);
        update_alignment();
    }

    public override void _ExitTree()
    {
        if (!alignment_zone_id.IsEmpty && hide_alignment_zone_on_exit)
        {
            ResolveWindowManager()?.hide_alignment_zone(alignment_zone_id);
        }
    }

    public override void _Process(double delta)
    {
        update_alignment(delta);
    }

    public bool is_aligned() => _isAligned;
    public bool is_stably_aligned() => _stableAlignedEmitted;

    public Rect2I get_target_rect()
    {
        if (!alignment_zone_id.IsEmpty)
        {
            var zoneRect = ResolveWindowManager()?.get_alignment_zone_rect(alignment_zone_id) ?? new Rect2I();
            if (zoneRect.Size != Vector2I.Zero)
            {
                return zoneRect;
            }
        }

        return target_rect;
    }

    public Rect2I get_current_window_rect()
    {
        if (_hasTestWindowRect)
        {
            return _testWindowRect;
        }

        if (!alignment_zone_id.IsEmpty && use_actual_window_for_alignment_zone)
        {
            var managedWindow = ResolveWindow();
            return managedWindow != null
                ? new Rect2I(managedWindow.Position, managedWindow.Size)
                : new Rect2I(Vector2I.Zero, Vector2I.Zero);
        }

        var boundsManager = ResolveWindowBoundsManager();
        if (boundsManager != null)
        {
            return boundsManager.get_target_rect();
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
        return RectWithinTolerance(rect, get_target_rect(), position_tolerance, size_tolerance);
    }

    public bool update_alignment()
    {
        return update_alignment(0.0);
    }

    public bool update_alignment(double delta)
    {
        var currentRect = get_current_window_rect();
        var nextAligned = latch_when_aligned && _stableAlignedEmitted && _isAligned
            ? true
            : evaluate_alignment_for_test(currentRect);
        if (_glow != null)
        {
            _glow.Visible = nextAligned;
            _glow.Modulate = nextAligned
                ? new Color(0.35f, 1.0f, 0.78f, 0.72f)
                : new Color(0.35f, 1.0f, 0.78f, 0.18f);
        }

        if (_isAligned == nextAligned)
        {
            if (_isAligned)
            {
                UpdateStableAlignment(currentRect, delta);
            }
            return _isAligned;
        }

        _isAligned = nextAligned;
        ResetStableAlignment(currentRect);
        EmitSignal(SignalName.alignment_state_changed, _isAligned);
        if (_isAligned)
        {
            UpdateStableAlignment(currentRect, delta);
        }

        return _isAligned;
    }

    public bool snap_window_to_target()
    {
        return SnapWindowToTarget(updateAlignment: true);
    }

    private bool SnapWindowToTarget(bool updateAlignment)
    {
        var resolvedTargetRect = get_target_rect();
        var manager = ResolveWindowBoundsManager();
        if (manager != null && alignment_zone_id.IsEmpty)
        {
            manager.capture_base_window(resolvedTargetRect.Position, resolvedTargetRect.Size);
            if (updateAlignment)
            {
                update_alignment();
            }
            return true;
        }

        var window = ResolveWindow();
        if (window == null)
        {
            return false;
        }

        window.Position = resolvedTargetRect.Position;
        window.Size = resolvedTargetRect.Size;
        if (updateAlignment)
        {
            update_alignment();
        }
        return true;
    }

    private void UpdateStableAlignment(Rect2I currentRect, double delta)
    {
        if (!_hasLastAlignedRect || currentRect != _lastAlignedRect)
        {
            _lastAlignedRect = currentRect;
            _hasLastAlignedRect = true;
            _stableAlignmentTimer = 0.0;
        }
        else
        {
            _stableAlignmentTimer += Math.Max(delta, 0.0);
        }

        if (_stableAlignedEmitted)
        {
            return;
        }

        if (_stableAlignmentTimer < stable_alignment_seconds)
        {
            return;
        }

        _stableAlignedEmitted = true;
        if (snap_when_stably_aligned)
        {
            SnapWindowToTarget(updateAlignment: false);
        }
        EmitSignal(SignalName.aligned);
    }

    private void ResetStableAlignment(Rect2I currentRect)
    {
        _stableAlignedEmitted = false;
        _stableAlignmentTimer = 0.0;
        _hasLastAlignedRect = _isAligned;
        _lastAlignedRect = currentRect;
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

        if (!alignment_zone_id.IsEmpty)
        {
            var manager = ResolveWindowManager();
            var managedWindow = manager?.get_window_by_id(WindowManager.GAME_WINDOW_ID);
            if (managedWindow != null)
            {
                return managedWindow;
            }
        }

        return GetWindow();
    }

    private WindowManager? ResolveWindowManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
    }

    private WindowBoundsManager? ResolveWindowBoundsManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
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
