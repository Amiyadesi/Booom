using System;
using System.Collections.Generic;
using Godot;

[GlobalClass]
public partial class MechanismButton2D : Area2D
{
    [Signal] public delegate void pressedEventHandler(MechanismButton2D button);
    [Signal] public delegate void releasedEventHandler(MechanismButton2D button);
    [Signal] public delegate void triggeredEventHandler(MechanismButton2D button, int triggerCount);
    [Signal] public delegate void activation_startedEventHandler(MechanismButton2D button, int triggerCount);
    [Signal] public delegate void activation_refreshedEventHandler(MechanismButton2D button, int triggerCount);
    [Signal] public delegate void activation_endedEventHandler(MechanismButton2D button);

    public event Action<MechanismButton2D>? PressedEvent;
    public event Action<MechanismButton2D>? ReleasedEvent;
    public event Action<MechanismButton2D, int>? TriggeredEvent;
    public event Action<MechanismButton2D, int>? ActivationStartedEvent;
    public event Action<MechanismButton2D, int>? ActivationRefreshedEvent;
    public event Action<MechanismButton2D>? ActivationEndedEvent;

    public enum TriggerMode
    {
        ONE_SHOT,
        REPEATABLE,
    }

    public enum ActivationMode
    {
        TRIGGER_ONLY,
        WHILE_PRESSED,
        TIMED,
    }

    [Export] public TriggerMode trigger_mode = TriggerMode.REPEATABLE;
    [Export] public ActivationMode activation_mode = ActivationMode.TRIGGER_ONLY;
    [Export(PropertyHint.Range, "0.0,30.0,0.05,suffix:s")] public float activation_seconds = 1.5f;
    [Export] public bool player_only = true;
    [Export] public StringName required_group = new("");
    [Export] public bool enabled = true;
    [Export] public bool timed_visual_releases_pressed = false;
    [Export] public NodePath visual_root_path = new("Visual");
    [Export] public NodePath plate_path = new("Visual/Plate");
    [Export] public NodePath status_light_path = new("Visual/StatusLight");
    [Export] public NodePath cable_glow_path = new("Visual/CableGlow");
    [Export] public Vector2 pressed_offset = new(0.0f, 5.0f);
    [Export(PropertyHint.Range, "0.0,1.0,0.01,suffix:s")] public double press_duration = 0.08;
    [Export] public bool latched_on_trigger = false;
    [Export] public Color normal_color = new(0.95f, 0.70f, 0.25f, 0.86f);
    [Export] public Color pressed_color = new(0.35f, 1.00f, 0.78f, 0.92f);
    [Export] public Color latched_color = new(0.18f, 0.95f, 1.00f, 0.95f);
    [Export] public Color error_color = new(1.00f, 0.18f, 0.12f, 0.95f);

    public int trigger_count = 0;

    private bool _hasTriggered;
    private bool _isPressed;
    private bool _isActive;
    private bool _isLatched;
    private ulong _activationExpiresAtMsec;
    private readonly Dictionary<ulong, Node> _pressingBodies = new();
    private Vector2 _plateRestPosition;
    private Vector2 _plateRestScale = Vector2.One;
    private Vector2 _visualRootRestScale = Vector2.One;
    private Tween? _plateTween;
    private Tween? _errorTween;
    private Tween? _feedbackTween;

    public override void _Ready()
    {
        SetProcess(false);
        BodyEntered += _on_body_entered;
        BodyExited += _on_body_exited;
        if (ResolveNodePath<Node2D>(plate_path) is { } plate)
        {
            _plateRestPosition = plate.Position;
            _plateRestScale = plate.Scale;
        }
        if (ResolveNodePath<Node2D>(visual_root_path) is { } visualRoot)
        {
            _visualRootRestScale = visualRoot.Scale;
        }
        ApplyVisualState();
    }

    public override void _Process(double delta)
    {
        if (activation_mode != ActivationMode.TIMED || !_isActive)
        {
            SetProcess(false);
            return;
        }

        if (Time.GetTicksMsec() >= _activationExpiresAtMsec)
        {
            _end_activation();
        }
    }

    public void reset_button()
    {
        trigger_count = 0;
        _hasTriggered = false;
        _isPressed = false;
        _isActive = false;
        _isLatched = false;
        _activationExpiresAtMsec = 0;
        _pressingBodies.Clear();
        SetProcess(false);
        ApplyVisualState();
    }

    public bool is_pressed() => _isPressed;
    public bool is_active() => _isActive;
    public bool is_latched() => _isLatched;

    public void set_latched(bool latched)
    {
        _isLatched = latched;
        ApplyVisualState();
    }

    public void flash_error()
    {
        _errorTween?.Kill();
        _errorTween = null;
        ApplyStatusColor(error_color);
        PulseVisualRoot(new Vector2(1.06f, 0.92f), 0.05, 0.11);
        if (!IsInsideTree())
        {
            return;
        }

        _errorTween = CreateTween();
        _errorTween.TweenInterval(0.16);
        _errorTween.TweenCallback(Callable.From(ApplyVisualState));
    }

    public void _on_body_entered(Node2D body)
    {
        if (!enabled || !_accepts_body(body))
        {
            return;
        }

        var bodyId = body.GetInstanceId();
        if (_pressingBodies.ContainsKey(bodyId))
        {
            return;
        }

        _pressingBodies[bodyId] = body;
        if (!_isPressed)
        {
            _set_pressed(true);
        }
    }

    public void _on_body_exited(Node2D body)
    {
        if (!_accepts_body(body))
        {
            return;
        }

        _pressingBodies.Remove(body.GetInstanceId());
        if (_isPressed && _pressingBodies.Count == 0)
        {
            _set_pressed(false);
        }
    }

    protected virtual void _set_pressed(bool value)
    {
        _isPressed = value;
        ApplyVisualState();
        if (_isPressed)
        {
            PressedEvent?.Invoke(this);
            EmitSignal(SignalName.pressed, this);
            _try_trigger();
            return;
        }

        ReleasedEvent?.Invoke(this);
        EmitSignal(SignalName.released, this);
        if (activation_mode == ActivationMode.WHILE_PRESSED)
        {
            _end_activation();
        }
    }

    protected virtual void _try_trigger()
    {
        if (trigger_mode == TriggerMode.ONE_SHOT && _hasTriggered)
        {
            return;
        }

        _hasTriggered = true;
        trigger_count += 1;
        if (latched_on_trigger)
        {
            set_latched(true);
        }
        TriggeredEvent?.Invoke(this, trigger_count);
        EmitSignal(SignalName.triggered, this, trigger_count);
        _update_activation_from_trigger();
    }

    protected virtual void _update_activation_from_trigger()
    {
        switch (activation_mode)
        {
            case ActivationMode.WHILE_PRESSED:
                _begin_or_refresh_activation();
                break;
            case ActivationMode.TIMED:
                _activationExpiresAtMsec = Time.GetTicksMsec() + (ulong)(Math.Max(activation_seconds, 0.0f) * 1000.0f);
                _begin_or_refresh_activation();
                if (activation_seconds <= 0.0f)
                {
                    _end_activation();
                }
                else
                {
                    SetProcess(true);
                }
                break;
        }
    }

    protected void _begin_or_refresh_activation()
    {
        if (_isActive)
        {
            ActivationRefreshedEvent?.Invoke(this, trigger_count);
            EmitSignal(SignalName.activation_refreshed, this, trigger_count);
            return;
        }

        _isActive = true;
        ActivationStartedEvent?.Invoke(this, trigger_count);
        EmitSignal(SignalName.activation_started, this, trigger_count);
    }

    protected void _end_activation()
    {
        if (!_isActive)
        {
            return;
        }

        _isActive = false;
        _activationExpiresAtMsec = 0;
        if (activation_mode == ActivationMode.TIMED)
        {
            SetProcess(false);
            if (timed_visual_releases_pressed)
            {
                _isPressed = false;
                _pressingBodies.Clear();
            }
        }

        ActivationEndedEvent?.Invoke(this);
        EmitSignal(SignalName.activation_ended, this);
        ApplyVisualState();
    }

    private bool _accepts_body(Node? body)
    {
        if (body is not Node2D)
        {
            return false;
        }

        if (player_only && !body.IsInGroup("player") && body is not CharacterBody2D)
        {
            return false;
        }

        if (!required_group.IsEmpty && !body.IsInGroup(required_group))
        {
            return false;
        }

        return true;
    }

    private void ApplyVisualState()
    {
        MovePlate(_isPressed || _isLatched);
        ApplyStatusColor(_isLatched ? latched_color : (_isPressed ? pressed_color : normal_color));
        if (ResolveNodePath<CanvasItem>(visual_root_path) is { } visualRoot)
        {
            visualRoot.Modulate = enabled ? Colors.White : new Color(1, 1, 1, 0.42f);
        }
    }

    private void MovePlate(bool pressed)
    {
        var plate = ResolveNodePath<Node2D>(plate_path);
        if (plate == null)
        {
            return;
        }

        var target = _plateRestPosition + (pressed ? pressed_offset : Vector2.Zero);
        var targetScale = pressed
            ? new Vector2(_plateRestScale.X * 1.06f, _plateRestScale.Y * 0.88f)
            : _plateRestScale;
        _plateTween?.Kill();
        _plateTween = null;
        if (!IsInsideTree() || press_duration <= 0.0)
        {
            plate.Position = target;
            plate.Scale = targetScale;
            return;
        }

        _plateTween = CreateTween();
        _plateTween.SetParallel(true);
        _plateTween.SetTrans(Tween.TransitionType.Cubic);
        _plateTween.SetEase(pressed ? Tween.EaseType.Out : Tween.EaseType.InOut);
        _plateTween.TweenProperty(plate, Node2D.PropertyName.Position.ToString(), target, press_duration);
        _plateTween.TweenProperty(plate, Node2D.PropertyName.Scale.ToString(), targetScale, press_duration);
    }

    private void ApplyStatusColor(Color color)
    {
        if (ResolveNodePath<CanvasItem>(status_light_path) is { } statusLight)
        {
            SetCanvasColor(statusLight, color);
        }

        if (ResolveNodePath<CanvasItem>(cable_glow_path) is { } cableGlow)
        {
            SetCanvasColor(cableGlow, new Color(color.R, color.G, color.B, Mathf.Min(color.A, 0.62f)));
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

    private void PulseVisualRoot(Vector2 targetScale, double attackSeconds, double releaseSeconds)
    {
        if (ResolveNodePath<Node2D>(visual_root_path) is not { } visualRoot || !IsInsideTree())
        {
            return;
        }

        _feedbackTween?.Kill();
        _feedbackTween = CreateTween();
        _feedbackTween.TweenProperty(visualRoot, Node2D.PropertyName.Scale.ToString(), targetScale, attackSeconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        _feedbackTween.TweenProperty(visualRoot, Node2D.PropertyName.Scale.ToString(), _visualRootRestScale, releaseSeconds)
            .SetTrans(Tween.TransitionType.Back)
            .SetEase(Tween.EaseType.Out);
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
