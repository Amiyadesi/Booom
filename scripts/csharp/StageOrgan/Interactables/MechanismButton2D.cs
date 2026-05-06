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

    public int trigger_count = 0;

    private bool _hasTriggered;
    private bool _isPressed;
    private bool _isActive;
    private ulong _activationExpiresAtMsec;
    private readonly Dictionary<ulong, Node> _pressingBodies = new();

    public override void _Ready()
    {
        SetProcess(false);
        BodyEntered += _on_body_entered;
        BodyExited += _on_body_exited;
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
        _activationExpiresAtMsec = 0;
        _pressingBodies.Clear();
        SetProcess(false);
    }

    public bool is_pressed() => _isPressed;
    public bool is_active() => _isActive;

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
        }

        ActivationEndedEvent?.Invoke(this);
        EmitSignal(SignalName.activation_ended, this);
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
}
