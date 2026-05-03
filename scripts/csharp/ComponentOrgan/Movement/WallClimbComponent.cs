using Godot;

[GlobalClass]
public partial class WallClimbComponent : CharacterComponentBase
{
    [Signal] public delegate void wall_slide_startedEventHandler();
    [Signal] public delegate void wall_slide_endedEventHandler();
    [Signal] public delegate void wall_jumpedEventHandler(Vector2 direction);
    [Signal] public delegate void wall_jump_lock_startedEventHandler();
    [Signal] public delegate void wall_jump_lock_endedEventHandler();

    [ExportGroup("Wall Slide")]
    [Export] public float wall_slide_speed = 80.0f;
    [Export] public float wall_slide_gravity = 200.0f;

    [ExportGroup("Wall Jump")]
    [Export] public Vector2 wall_jump_speed = new(350.0f, 450.0f);
    [Export] public float wall_jump_lock_time = 0.15f;

    [ExportGroup("Dependencies")]
    [Export] public InputComponent? input_component;
    [Export] public GravityComponent? gravity_component;

    public bool is_wall_sliding = false;
    public Vector2 wall_normal = Vector2.Zero;
    private float _wallJumpLockTimer = 0.0f;

    protected override void ComponentReady()
    {
        input_component ??= FindComponent<InputComponent>();
        gravity_component ??= FindComponent<GravityComponent>();
        if (input_component != null)
        {
            input_component.Connect(InputComponent.SignalName.jump_pressed, Callable.From(OnJumpPressed));
        }
    }

    protected override void OnDisable()
    {
        if (is_wall_sliding)
        {
            is_wall_sliding = false;
            EmitSignal(SignalName.wall_slide_ended);
        }
        if (_wallJumpLockTimer > 0.0f)
        {
            _wallJumpLockTimer = 0.0f;
            EmitSignal(SignalName.wall_jump_lock_ended);
        }
    }

    protected override void OnEnable()
    {
        wall_normal = Vector2.Zero;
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

        if (_wallJumpLockTimer > 0.0f)
        {
            _wallJumpLockTimer -= (float)delta;
            if (_wallJumpLockTimer <= 0.0f)
            {
                EmitSignal(SignalName.wall_jump_lock_ended);
            }
        }

        var wasSliding = is_wall_sliding;
        is_wall_sliding = CheckWallSlide();
        if (is_wall_sliding)
        {
            ApplyWallSlide((float)delta);
            if (!wasSliding)
            {
                EmitSignal(SignalName.wall_slide_started);
            }
        }
        else if (wasSliding)
        {
            EmitSignal(SignalName.wall_slide_ended);
        }
    }

    private bool CheckWallSlide()
    {
        if (character == null || !character.IsOnWall() || character.IsOnFloor() || character.Velocity.Y < 0.0f)
        {
            return false;
        }

        if (input_component == null)
        {
            return false;
        }

        wall_normal = character.GetWallNormal();
        return input_component.get_direction().Dot(wall_normal) < -0.1f;
    }

    private void ApplyWallSlide(float delta)
    {
        if (character == null)
        {
            return;
        }

        var velocity = character.Velocity;
        velocity.Y = Mathf.Min(velocity.Y + wall_slide_gravity * delta, wall_slide_speed);
        character.Velocity = velocity;
    }

    private void OnJumpPressed()
    {
        if (!enabled || !is_wall_sliding)
        {
            return;
        }
        ExecuteWallJump();
    }

    private void ExecuteWallJump()
    {
        if (character == null)
        {
            return;
        }

        is_wall_sliding = false;
        EmitSignal(SignalName.wall_slide_ended);
        character.Velocity = new Vector2(wall_normal.X * wall_jump_speed.X, -wall_jump_speed.Y);
        _wallJumpLockTimer = wall_jump_lock_time;
        EmitSignal(SignalName.wall_jump_lock_started);
        EmitSignal(SignalName.wall_jumped, wall_normal);
        input_component?.consume_buffered_input("jump");
    }

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["is_wall_sliding"] = is_wall_sliding,
            ["wall_normal"] = wall_normal,
            ["wall_slide_speed"] = wall_slide_speed,
            ["wall_jump_speed"] = wall_jump_speed,
            ["wall_jump_lock_remaining"] = _wallJumpLockTimer,
        };
    }
}
