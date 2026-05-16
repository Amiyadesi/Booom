using Godot;

[GlobalClass]
public partial class DashComponent : CharacterComponentBase
{
    [Signal] public delegate void dash_startedEventHandler(Vector2 direction);
    [Signal] public delegate void dash_endedEventHandler();
    [Signal] public delegate void dash_count_changedEventHandler(int current, int maxCount);
    [Signal] public delegate void dash_readyEventHandler();

    [ExportGroup("Dash")]
    [Export] public float dash_speed = 800.0f;
    [Export] public float dash_duration = 0.1f;
    [Export] public int max_dash_count = 1;
    [Export] public float cooldown_time = 1.0f;

    [ExportGroup("Dependencies")]
    [Export] public InputComponent? input_component;

    public bool is_dashing = false;
    public int current_dash_count = 1;
    public bool can_dash = true;

    private float _dashTimer = 0.0f;
    private float _cooldownTimer = 0.0f;
    private float _dashSuppressTimer = 0.0f;
    private Vector2 _dashDirection = Vector2.Zero;
    private bool _cooldownActive = false;

    protected override void ComponentReady()
    {
        input_component ??= FindComponent<InputComponent>();
        if (input_component != null)
        {
            input_component.Connect(InputComponent.SignalName.dash_pressed, Callable.From(OnDashPressed));
        }
        current_dash_count = max_dash_count;
    }

    protected override void OnDisable()
    {
        if (is_dashing)
        {
            is_dashing = false;
            _dashTimer = 0.0f;
            EmitSignal(SignalName.dash_ended);
        }

        _cooldownActive = false;
        _cooldownTimer = 0.0f;
    }

    protected override void OnEnable()
    {
        can_dash = true;
    }

    public override void _PhysicsProcess(double delta)
    {
        if (self_driven)
        {
            physics_tick(delta);
        }
    }

    public override void physics_tick(double delta)
    {
        if (!enabled || character == null)
        {
            return;
        }

        _dashSuppressTimer = Mathf.Max(0.0f, _dashSuppressTimer - (float)delta);

        if (_cooldownActive)
        {
            _cooldownTimer -= (float)delta;
            if (_cooldownTimer <= 0.0f)
            {
                _cooldownActive = false;
                can_dash = true;
                EmitSignal(SignalName.dash_ready);
            }
        }

        if (is_dashing)
        {
            character.Velocity = _dashDirection * dash_speed;
            _dashTimer -= (float)delta;
            if (_dashTimer <= 0.0f)
            {
                EndDash();
            }
        }

        if (character.IsOnFloor() && current_dash_count < max_dash_count)
        {
            restore_dash(max_dash_count - current_dash_count);
        }
    }

    private void OnDashPressed()
    {
        if (!enabled || !CanDash())
        {
            return;
        }
        start_dash();
    }

    public void start_dash() => start_dash(Vector2.Zero);

    public void start_dash(Vector2 overrideDirection)
    {
        if (character == null)
        {
            return;
        }

        _dashDirection = overrideDirection != Vector2.Zero ? overrideDirection.Normalized() : DetermineDirection();
        is_dashing = true;
        _dashTimer = dash_duration;
        current_dash_count -= 1;
        EmitSignal(SignalName.dash_count_changed, current_dash_count, max_dash_count);
        character.Velocity = _dashDirection * dash_speed;
        EmitSignal(SignalName.dash_started, _dashDirection);
    }

    private void EndDash()
    {
        if (character == null)
        {
            return;
        }

        is_dashing = false;
        _cooldownActive = true;
        _cooldownTimer = cooldown_time;
        can_dash = false;
        character.Velocity = Vector2.Zero;
        EmitSignal(SignalName.dash_ended);
    }

    private Vector2 DetermineDirection()
    {
        var inputDir = input_component?.get_direction() ?? Vector2.Zero;
        if (inputDir.LengthSquared() > 0.1f)
        {
            return inputDir.Normalized();
        }

        return character?.heading ?? Vector2.Right;
    }

    private bool CanDash() => can_dash && current_dash_count > 0 && !is_dashing && Mathf.IsZeroApprox(_dashSuppressTimer);

    public void suppress_dash_for_seconds(float seconds)
    {
        _dashSuppressTimer = Mathf.Max(_dashSuppressTimer, seconds);
    }

    public void restore_dash(int amount = 1)
    {
        current_dash_count = Mathf.Min(current_dash_count + amount, max_dash_count);
        EmitSignal(SignalName.dash_count_changed, current_dash_count, max_dash_count);
    }

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["is_dashing"] = is_dashing,
            ["can_dash"] = CanDash(),
            ["current_dash_count"] = current_dash_count,
            ["max_dash_count"] = max_dash_count,
            ["dash_speed"] = dash_speed,
            ["dash_duration"] = dash_duration,
            ["cooldown_time"] = cooldown_time,
            ["cooldown_remaining"] = _cooldownActive ? _cooldownTimer : 0.0f,
            ["dash_suppress_remaining"] = _dashSuppressTimer,
            ["dash_direction"] = _dashDirection,
        };
    }
}
