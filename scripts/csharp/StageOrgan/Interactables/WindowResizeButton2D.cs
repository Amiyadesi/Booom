using Godot;
using Godot.Collections;

[GlobalClass]
public partial class WindowResizeButton2D : MechanismButton2D
{
    public enum EffectMode
    {
        PERMANENT,
        ACTIVE,
    }

    [Export] public EffectMode effect_mode = EffectMode.PERMANENT;
    [Export] public StringName effect_id = new("");
    [Export] public int left_delta = 0;
    [Export] public int top_delta = 0;
    [Export] public int right_delta = 0;
    [Export] public int bottom_delta = 0;

    private int _temporaryToken;

    public override void _Ready()
    {
        if (effect_mode == EffectMode.ACTIVE && activation_mode == ActivationMode.TRIGGER_ONLY)
        {
            activation_mode = ActivationMode.WHILE_PRESSED;
        }

        base._Ready();
        Connect("triggered", Callable.From<MechanismButton2D, int>(_on_triggered));
        Connect("activation_started", Callable.From<MechanismButton2D, int>(_on_activation_started));
        Connect("activation_ended", Callable.From<MechanismButton2D>(_on_activation_ended));
    }

    public void _on_triggered(MechanismButton2D button, int triggerCount)
    {
        var manager = _resolve_manager();
        if (manager == null || effect_mode != EffectMode.PERMANENT)
        {
            return;
        }

        manager.Call("apply_permanent_edges", _edge_deltas(), _resolve_effect_id());
    }

    public void _on_activation_started(MechanismButton2D button, int triggerCount)
    {
        if (effect_mode != EffectMode.ACTIVE || _temporaryToken != 0)
        {
            return;
        }

        var manager = _resolve_manager();
        if (manager == null)
        {
            return;
        }

        _temporaryToken = manager.Call("begin_temporary_edges", _edge_deltas(), (int)GetInstanceId()).AsInt32();
    }

    public void _on_activation_ended(MechanismButton2D button)
    {
        if (effect_mode != EffectMode.ACTIVE || _temporaryToken == 0)
        {
            return;
        }

        _resolve_manager()?.Call("end_temporary_edges", _temporaryToken);
        _temporaryToken = 0;
    }

    private Dictionary _edge_deltas()
    {
        return new Dictionary
        {
            ["left"] = left_delta,
            ["top"] = top_delta,
            ["right"] = right_delta,
            ["bottom"] = bottom_delta,
        };
    }

    private StringName _resolve_effect_id()
    {
        return !effect_id.IsEmpty ? effect_id : new StringName(GetPath().ToString());
    }

    private Node? _resolve_manager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME);
    }
}
