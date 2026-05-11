using Godot;

[GlobalClass]
public partial class WindowAlignmentGate : Node2D
{
    [Signal] public delegate void alignment_gate_openedEventHandler();
    [Signal] public delegate void alignment_state_changedEventHandler(bool isAligned);

    [Export] public NodePath target_path = new("WindowAlignTarget");
    [Export] public NodePath gate_path = new("GateBody");
    [Export] public StringName target_id = new("stage3_window_align");
    [Export] public Rect2I target_rect = new(new Vector2I(96, 160), new Vector2I(1280, 720));
    [Export(PropertyHint.Range, "0,128,1,suffix:px")] public int tolerance = 28;
    [Export] public bool latch_open = true;
    [Export] public bool closed_on_ready = true;
    [Export] public bool show_alignment_zone_on_ready = true;

    private WindowAlignTarget? _target;
    private Node? _gate;
    private bool _isOpen;

    public override void _EnterTree()
    {
        ConfigureTarget();
    }

    public override void _Ready()
    {
        ConfigureTarget();
        _gate = ResolveNodePath<Node>(gate_path);
        if (_target != null)
        {
            var stateCallable = Callable.From<bool>(OnAlignmentStateChanged);
            if (!_target.IsConnected("alignment_state_changed", stateCallable))
            {
                _target.Connect("alignment_state_changed", stateCallable);
            }
            var alignedCallable = Callable.From(OnAligned);
            if (!_target.IsConnected("aligned", alignedCallable))
            {
                _target.Connect("aligned", alignedCallable);
            }
        }

        if (closed_on_ready)
        {
            close();
        }
        if (_target?.is_stably_aligned() == true)
        {
            open();
        }
    }

    public void open()
    {
        _isOpen = true;
        if (_gate != null)
        {
            if (_gate.HasMethod("open"))
            {
                _gate.Call("open");
            }
            else if (_gate.HasMethod("set_closed"))
            {
                _gate.Call("set_closed", false);
            }
            else
            {
                _gate.ProcessMode = ProcessModeEnum.Disabled;
                if (_gate is CanvasItem canvasItem)
                {
                    canvasItem.Visible = false;
                }
            }
        }

        EmitSignal(SignalName.alignment_gate_opened);
    }

    public void close()
    {
        _isOpen = false;
        if (_gate != null)
        {
            if (_gate.HasMethod("close"))
            {
                _gate.Call("close");
            }
            else if (_gate.HasMethod("set_closed"))
            {
                _gate.Call("set_closed", true);
            }
            else
            {
                _gate.ProcessMode = ProcessModeEnum.Inherit;
                if (_gate is CanvasItem canvasItem)
                {
                    canvasItem.Visible = true;
                }
            }
        }
    }

    public void set_closed(bool closed)
    {
        if (closed)
        {
            close();
        }
        else
        {
            open();
        }
    }

    public bool is_closed() => !_isOpen;

    private void OnAlignmentStateChanged(bool isAligned)
    {
        EmitSignal(SignalName.alignment_state_changed, isAligned);
        if (!isAligned && !latch_open)
        {
            close();
        }
    }

    private void OnAligned()
    {
        _target?.snap_window_to_target();
        open();
    }

    private void ConfigureTarget()
    {
        _target = ResolveNodePath<WindowAlignTarget>(target_path);
        if (_target == null)
        {
            return;
        }

        _target.target_rect = target_rect;
        _target.alignment_zone_id = target_id;
        _target.window_id = WindowManager.GAME_WINDOW_ID;
        _target.position_tolerance = tolerance;
        _target.size_tolerance = tolerance;
        _target.latch_when_aligned = latch_open;
        _target.show_alignment_zone_on_ready = show_alignment_zone_on_ready;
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
