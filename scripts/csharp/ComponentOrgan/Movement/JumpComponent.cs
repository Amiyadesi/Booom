using Godot;

[GlobalClass]
public partial class JumpComponent : CharacterComponentBase
{
    [Signal] public delegate void jumpedEventHandler();
    [Signal] public delegate void landedEventHandler();
    [Signal] public delegate void phase_changedEventHandler(int newPhase);

    public enum JumpPhase { GROUNDED, RISING, FALLING }

    [ExportGroup("Jump Shape")]
    [Export] public float max_rise_height = 50.0f;
    [Export] public float min_rise_height = 28.0f;
    [Export] public float rise_time = 0.20f;
    [Export] public float fall_time = 0.15f;

    [ExportGroup("Jump Feel Curves")]
    [Export] public Curve? rise_curve;
    [Export] public Curve? fall_curve;

    [ExportGroup("Jump Settings")]
    [Export] public int max_jump_count = 1;

    [ExportGroup("Assist")]
    [Export] public float coyote_time = 0.12f;
    [Export] public float pre_jump_time = 0.12f;

    [ExportGroup("Dependencies")]
    [Export] public InputComponent? input_component;
    [Export] public GravityComponent? gravity_component;

    public bool is_jumping = false;
    public JumpPhase current_phase = JumpPhase.GROUNDED;
    public int current_jump_count = 0;
    public float active_rise_height = 0.0f;
    public float jump_height_multiplier = 1.0f;

    private float _riseTimer = 0.0f;
    private float _fallTimer = 0.0f;
    private float _coyoteTimer = 0.0f;
    private float _preJumpTimer = 0.0f;
    private bool _wasOnFloor = true;
    private bool _minHeightReached = false;
    private bool _jumpReleasedEarly = false;

    protected override void ComponentReady()
    {
        input_component ??= FindComponent<InputComponent>();
        gravity_component ??= FindComponent<GravityComponent>();

        if (input_component != null)
        {
            input_component.Connect(InputComponent.SignalName.jump_pressed, Callable.From(OnJumpPressed));
            input_component.Connect(InputComponent.SignalName.jump_released, Callable.From(OnJumpReleased));
        }
    }

    protected override void OnDisable()
    {
        is_jumping = false;
        current_jump_count = 0;
        _riseTimer = 0.0f;
        _fallTimer = 0.0f;
        _coyoteTimer = 0.0f;
        _preJumpTimer = 0.0f;
        _minHeightReached = false;
        _jumpReleasedEarly = false;
        _set_phase(JumpPhase.GROUNDED);
    }

    protected override void OnEnable()
    {
        if (character != null && character.IsOnFloor())
        {
            _wasOnFloor = true;
            _coyoteTimer = coyote_time;
        }
        else
        {
            _wasOnFloor = false;
            _coyoteTimer = 0.0f;
        }
        _set_phase(_wasOnFloor ? JumpPhase.GROUNDED : JumpPhase.FALLING);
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

        var onFloor = character.IsOnFloor();
        if (onFloor)
        {
            _coyoteTimer = coyote_time;
            current_jump_count = 0;
            if (!_wasOnFloor)
            {
                HandleLanded();
            }
        }
        else
        {
            _coyoteTimer = Mathf.Max(0.0f, _coyoteTimer - (float)delta);
            if (_coyoteTimer <= 0.0f && current_jump_count == 0)
            {
                current_jump_count = 1;
            }
        }

        if (_preJumpTimer > 0.0f)
        {
            _preJumpTimer -= (float)delta;
            if (onFloor)
            {
                ExecuteJump();
                _wasOnFloor = onFloor;
                return;
            }
        }

        switch (current_phase)
        {
            case JumpPhase.RISING:
                UpdateRising((float)delta);
                break;
            case JumpPhase.FALLING:
                if (!onFloor)
                {
                    UpdateFalling((float)delta);
                }
                break;
        }

        _wasOnFloor = onFloor;
    }

    private void OnJumpPressed()
    {
        if (!enabled || character == null)
        {
            return;
        }

        if (character.IsOnWall() && !character.IsOnFloor())
        {
            return;
        }

        if (_coyoteTimer > 0.0f || current_jump_count < max_jump_count)
        {
            ExecuteJump();
        }
        else
        {
            _preJumpTimer = pre_jump_time;
        }
    }

    private void OnJumpReleased()
    {
        if (current_phase != JumpPhase.RISING)
        {
            return;
        }

        if (_minHeightReached)
        {
            TransitionToFall();
        }
        else
        {
            _jumpReleasedEarly = true;
        }
    }

    private void ExecuteJump()
    {
        if (character == null)
        {
            return;
        }

        is_jumping = true;
        current_jump_count += 1;
        active_rise_height = max_rise_height * Mathf.Max(jump_height_multiplier, 0.01f);
        _riseTimer = 0.0f;
        _fallTimer = 0.0f;
        _coyoteTimer = 0.0f;
        _preJumpTimer = 0.0f;
        _minHeightReached = false;
        _jumpReleasedEarly = false;
        var velocity = character.Velocity;
        velocity.Y = -GetInitialJumpVelocity();
        character.Velocity = velocity;
        _set_phase(JumpPhase.RISING);
        EmitSignal(SignalName.jumped);
        input_component?.consume_buffered_input("jump");
    }

    private void UpdateRising(float delta)
    {
        if (character == null)
        {
            return;
        }

        _riseTimer += delta;
        var t = Mathf.Clamp(_riseTimer / Mathf.Max(rise_time, 0.001f), 0.0f, 1.0f);
        var curveValue = SampleRiseCurve(1.0f - t);
        var velocity = character.Velocity;
        velocity.Y = -GetInitialJumpVelocity() * curveValue;
        character.Velocity = velocity;

        var minRatio = Mathf.Clamp(GetEffectiveMinRiseHeight() / Mathf.Max(active_rise_height, 0.001f), 0.0f, 1.0f);
        if (t >= minRatio)
        {
            _minHeightReached = true;
            if (_jumpReleasedEarly)
            {
                TransitionToFall();
                return;
            }
        }

        if (t >= 1.0f)
        {
            TransitionToFall();
        }
    }

    private void UpdateFalling(float delta)
    {
        if (character == null)
        {
            return;
        }

        _fallTimer += delta;
        var t = Mathf.Clamp(_fallTimer / Mathf.Max(fall_time, 0.001f), 0.0f, 1.0f);
        var gravityMultiplier = SampleFallCurve(t);
        var velocity = character.Velocity;
        velocity.Y += GetFallGravity() * gravityMultiplier * delta;
        if (gravity_component != null)
        {
            velocity.Y = Mathf.Min(velocity.Y, gravity_component.max_fall_speed);
        }
        character.Velocity = velocity;
    }

    private void TransitionToFall()
    {
        if (character == null)
        {
            return;
        }

        _set_phase(JumpPhase.FALLING);
        _fallTimer = 0.0f;
        var velocity = character.Velocity;
        velocity.Y = Mathf.Max(velocity.Y, 0.0f);
        character.Velocity = velocity;
    }

    public void release_to_normal_gravity()
    {
        is_jumping = false;
        _riseTimer = 0.0f;
        _fallTimer = 0.0f;
        _coyoteTimer = 0.0f;
        _preJumpTimer = 0.0f;
        _minHeightReached = false;
        _jumpReleasedEarly = false;
        if (character != null && !character.IsOnFloor())
        {
            current_jump_count = Mathf.Max(current_jump_count, 1);
        }
        _set_phase(JumpPhase.GROUNDED);
    }

    private void HandleLanded()
    {
        is_jumping = false;
        _riseTimer = 0.0f;
        _fallTimer = 0.0f;
        _minHeightReached = false;
        _jumpReleasedEarly = false;
        _set_phase(JumpPhase.GROUNDED);
        EmitSignal(SignalName.landed);
    }

    public void _set_phase(JumpPhase nextPhase)
    {
        if (current_phase == nextPhase)
        {
            return;
        }

        current_phase = nextPhase;
        EmitSignal(SignalName.phase_changed, (int)current_phase);
    }

    public void _set_phase(int nextPhase)
    {
        _set_phase((JumpPhase)Mathf.Clamp(nextPhase, 0, 2));
    }

    private float SampleRiseCurve(float x)
    {
        var clampedX = Mathf.Clamp(x, 0.0f, 1.0f);
        return rise_curve == null ? clampedX : Mathf.Clamp(rise_curve.Sample(clampedX), 0.0f, 1.0f);
    }

    private float SampleFallCurve(float x)
    {
        var clampedX = Mathf.Clamp(x, 0.0f, 1.0f);
        return fall_curve == null ? clampedX : Mathf.Clamp(fall_curve.Sample(clampedX), 0.0f, 1.0f);
    }

    private float GetInitialJumpVelocity() => 2.0f * active_rise_height / Mathf.Max(rise_time, 0.001f);
    private float GetFallGravity() => 2.0f * active_rise_height / Mathf.Max(fall_time * fall_time, 0.001f);

    private float GetEffectiveMinRiseHeight()
    {
        var safeMax = Mathf.Max(active_rise_height, 1.0f);
        return Mathf.Clamp(min_rise_height * Mathf.Max(jump_height_multiplier, 0.01f), 1.0f, safeMax - 1.0f);
    }

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["phase"] = current_phase.ToString(),
            ["is_jumping"] = is_jumping,
            ["current_jump_count"] = current_jump_count,
            ["active_rise_height"] = active_rise_height,
            ["jump_height_multiplier"] = jump_height_multiplier,
            ["rise_timer"] = _riseTimer,
            ["fall_timer"] = _fallTimer,
            ["coyote_timer"] = _coyoteTimer,
            ["pre_jump_timer"] = _preJumpTimer,
            ["initial_jump_velocity"] = GetInitialJumpVelocity(),
            ["fall_gravity"] = GetFallGravity(),
            ["is_on_floor"] = character?.IsOnFloor() ?? false,
        };
    }
}
