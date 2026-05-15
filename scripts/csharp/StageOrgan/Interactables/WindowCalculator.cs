using System;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class WindowCalculator : Node
{
    [Signal] public delegate void calculation_appliedEventHandler(Dictionary edges);
    [Signal] public delegate void calculation_failedEventHandler();
    [Signal] public delegate void calculation_resetEventHandler();
    [Signal] public delegate void input_changedEventHandler(Dictionary edges, Array<StringName> pressedButtons);
    [Signal] public delegate void countdown_changedEventHandler(Dictionary edges, Array<StringName> pressedButtons, double remainingSeconds);

    [Export] public Array<StringName> required_combination = new();
    [Export] public Dictionary button_edge_deltas = new();
    [Export(PropertyHint.Range, "0.1,10,0.1,suffix:s")] public double timeout_between_presses = 4.0;
    [Export(PropertyHint.Range, "1,5,1")] public int max_button_count = 5;
    [Export(PropertyHint.Range, "0,30,0.1,suffix:s")] public double restore_after_seconds = 5.0;
    [Export(PropertyHint.Range, "0,30,0.1,suffix:s")] public double preview_restore_after_seconds = 5.0;
    [Export] public StringName success_effect_id = new("stage3_calculator_window_growth");
    [Export] public Dictionary success_edges = new();

    private readonly Array<StringName> _pressedButtons = new();
    private Dictionary _currentEdges = NewEdges();
    private int _temporaryToken;
    private double _pendingTimer;
    private bool _isCalculating;
    private bool _isApplied;
    private bool _isFailedPreview;
    private bool _isCommitted;

    public override void _Process(double delta)
    {
        if (!_isCalculating || _isApplied)
        {
            SetProcess(false);
            return;
        }

        _pendingTimer += delta;
        if (_pendingTimer >= timeout_between_presses)
        {
            submit_combination();
            return;
        }

        EmitCountdownChanged();
    }

    public override void _Ready()
    {
        if (required_combination.Count == 0)
        {
            required_combination.Add(new StringName("B"));
            required_combination.Add(new StringName("C"));
            required_combination.Add(new StringName("E"));
        }

        if (button_edge_deltas.Count == 0)
        {
            button_edge_deltas = DefaultButtonEdges();
        }
    }

    public Dictionary get_current_edges() => _currentEdges.Duplicate();
    public Dictionary get_success_edges() => ResolveSuccessEdges().Duplicate();

    public bool has_uncommitted_preview() => _isApplied && !_isCommitted;

    public bool press_button(StringName buttonId)
    {
        if (buttonId.IsEmpty || _isCommitted)
        {
            return false;
        }

        if (_isApplied)
        {
            if (!_isFailedPreview)
            {
                return false;
            }

            restore_current_edges();
        }
        else if (_isFailedPreview)
        {
            restore_current_edges();
        }

        if (ContainsButton(_pressedButtons, buttonId) || _pressedButtons.Count >= Mathf.Clamp(max_button_count, 1, 5))
        {
            return false;
        }

        _pressedButtons.Add(buttonId);
        _currentEdges = AddEdges(_currentEdges, ResolveButtonEdges(buttonId));
        _pendingTimer = 0.0;
        _isCalculating = true;
        SetProcess(true);
        EmitInputChanged();
        EmitCountdownChanged();

        return true;
    }

    public bool submit_combination()
    {
        if (_isCommitted)
        {
            return false;
        }

        if (_pressedButtons.Count == 0)
        {
            return false;
        }

        if (_isApplied)
        {
            return !_isFailedPreview;
        }

        if (CombinationMatches())
        {
            apply_current_edges();
            return true;
        }

        apply_failed_edges();
        EmitSignal(SignalName.calculation_failed);
        return false;
    }

    public void apply_current_edges()
    {
        var manager = ResolveManager();
        if (manager == null)
        {
            return;
        }

        _isCalculating = false;
        _isApplied = true;
        _isFailedPreview = false;
        _isCommitted = false;
        SetProcess(false);
        EndActiveTemporary(manager);
        _temporaryToken = manager.begin_temporary_edges(_currentEdges, (int)GetInstanceId());
        EmitSignal(SignalName.calculation_applied, _currentEdges);
    }

    public void expire_current_effect()
    {
        if (_isCommitted || _isFailedPreview)
        {
            return;
        }

        restore_current_edges();
    }

    public bool commit_current_edges_permanent()
    {
        var manager = ResolveManager();
        if (manager == null || !_isApplied || _isFailedPreview)
        {
            return false;
        }

        var committedEdges = ResolveSuccessEdges();
        EndActiveTemporary(manager);
        manager.apply_permanent_edges(committedEdges, success_effect_id);
        _isCommitted = true;
        _isCalculating = false;
        _isApplied = false;
        _isFailedPreview = false;
        _pressedButtons.Clear();
        _currentEdges = NewEdges();
        SetProcess(false);
        return true;
    }

    public void restore_current_edges()
    {
        var manager = ResolveManager();
        if (manager != null)
        {
            EndActiveTemporary(manager);
        }

        _pressedButtons.Clear();
        _currentEdges = NewEdges();
        _pendingTimer = 0.0;
        _isCalculating = false;
        _isApplied = false;
        _isFailedPreview = false;
        _isCommitted = false;
        SetProcess(false);
        EmitSignal(SignalName.calculation_reset);
    }

    private void apply_failed_edges()
    {
        var manager = ResolveManager();
        _isCalculating = false;
        _isApplied = true;
        _isFailedPreview = true;
        _isCommitted = false;
        SetProcess(false);
        if (manager != null)
        {
            EndActiveTemporary(manager);
            _temporaryToken = manager.begin_temporary_edges(_currentEdges, (int)GetInstanceId());
        }
    }

    private bool CombinationMatches()
    {
        if (_pressedButtons.Count != required_combination.Count)
        {
            return false;
        }

        foreach (var required in required_combination)
        {
            if (!ContainsButton(_pressedButtons, required))
            {
                return false;
            }
        }

        return true;
    }

    private static bool ContainsButton(Array<StringName> buttons, StringName target)
    {
        foreach (var button in buttons)
        {
            if (button == target)
            {
                return true;
            }
        }

        return false;
    }

    private Dictionary ResolveButtonEdges(StringName buttonId)
    {
        var configuredEdges = button_edge_deltas.Count > 0 ? button_edge_deltas : DefaultButtonEdges();
        if (configuredEdges.TryGetValue(buttonId, out var directValue)
            && directValue.VariantType == Variant.Type.Dictionary)
        {
            return NormalizeEdges(directValue.AsGodotDictionary());
        }

        var key = buttonId.ToString();
        if (configuredEdges.TryGetValue(key, out var stringValue)
            && stringValue.VariantType == Variant.Type.Dictionary)
        {
            return NormalizeEdges(stringValue.AsGodotDictionary());
        }

        return NewEdges();
    }

    private void EndActiveTemporary(WindowBoundsManager manager)
    {
        if (_temporaryToken == 0)
        {
            return;
        }

        manager.end_temporary_edges(_temporaryToken);
        _temporaryToken = 0;
    }

    private double PreviewRestoreSeconds()
    {
        return preview_restore_after_seconds > 0.0 ? preview_restore_after_seconds : restore_after_seconds;
    }

    private void EmitInputChanged()
    {
        EmitSignal(SignalName.input_changed, _currentEdges, _pressedButtons.Duplicate());
    }

    private void EmitCountdownChanged()
    {
        EmitSignal(
            SignalName.countdown_changed,
            _currentEdges,
            _pressedButtons.Duplicate(),
            Math.Max(timeout_between_presses - _pendingTimer, 0.0));
    }

    private Dictionary ResolveSuccessEdges()
    {
        var normalizedSuccessEdges = NormalizeEdges(success_edges);
        if (HasNonzeroEdges(normalizedSuccessEdges))
        {
            return normalizedSuccessEdges;
        }

        var requiredEdges = ResolveRequiredCombinationEdges();
        return HasNonzeroEdges(requiredEdges) ? requiredEdges : NormalizeEdges(_currentEdges);
    }

    private Dictionary ResolveRequiredCombinationEdges()
    {
        var edges = NewEdges();
        foreach (var button in required_combination)
        {
            edges = AddEdges(edges, ResolveButtonEdges(button));
        }

        return edges;
    }

    private WindowBoundsManager? ResolveManager()
    {
        if (!IsInsideTree())
        {
            return null;
        }

        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
    }

    private static Dictionary DefaultButtonEdges()
    {
        return new Dictionary
        {
            ["A"] = new Dictionary { ["left"] = 160, ["top"] = 0, ["right"] = 0, ["bottom"] = 0 },
            ["B"] = new Dictionary { ["left"] = 0, ["top"] = 80, ["right"] = 0, ["bottom"] = 0 },
            ["C"] = new Dictionary { ["left"] = 0, ["top"] = 0, ["right"] = 0, ["bottom"] = 80 },
            ["D"] = new Dictionary { ["left"] = 0, ["top"] = 0, ["right"] = 160, ["bottom"] = 0 },
            ["E"] = new Dictionary { ["left"] = 0, ["top"] = 40, ["right"] = 0, ["bottom"] = 40 },
        };
    }

    private static Dictionary AddEdges(Dictionary left, Dictionary right)
    {
        return new Dictionary
        {
            ["left"] = EdgeValue(left, "left") + EdgeValue(right, "left"),
            ["top"] = EdgeValue(left, "top") + EdgeValue(right, "top"),
            ["right"] = EdgeValue(left, "right") + EdgeValue(right, "right"),
            ["bottom"] = EdgeValue(left, "bottom") + EdgeValue(right, "bottom"),
        };
    }

    private static Dictionary NormalizeEdges(Dictionary edges)
    {
        return new Dictionary
        {
            ["left"] = EdgeValue(edges, "left"),
            ["top"] = EdgeValue(edges, "top"),
            ["right"] = EdgeValue(edges, "right"),
            ["bottom"] = EdgeValue(edges, "bottom"),
        };
    }

    private static Dictionary NewEdges()
    {
        return new Dictionary
        {
            ["left"] = 0,
            ["top"] = 0,
            ["right"] = 0,
            ["bottom"] = 0,
        };
    }

    private static int EdgeValue(Dictionary edges, string key)
    {
        return edges.TryGetValue(key, out var value) ? value.AsInt32() : 0;
    }

    private static bool HasNonzeroEdges(Dictionary edges)
    {
        return EdgeValue(edges, "left") != 0
            || EdgeValue(edges, "top") != 0
            || EdgeValue(edges, "right") != 0
            || EdgeValue(edges, "bottom") != 0;
    }
}
