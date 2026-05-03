using Godot;

[GlobalClass]
public partial class GravityComponent : CharacterComponentBase
{
    [Signal] public delegate void started_fallingEventHandler();
    [Signal] public delegate void landedEventHandler();

    public enum GravityMode { NORMAL, LOW, NONE }

    [Export] public float gravity_force = 980.0f;
    [Export] public float low_gravity_multiplier = 0.1f;
    [Export] public float max_fall_speed = 1200.0f;

    public GravityMode gravity_mode = GravityMode.NORMAL;
    private bool _wasOnFloor = false;

    protected override void ComponentReady()
    {
        _wasOnFloor = true;
    }

    protected override void OnDisable()
    {
        if (character != null)
        {
            _wasOnFloor = character.IsOnFloor();
        }
    }

    protected override void OnEnable()
    {
        if (character != null)
        {
            _wasOnFloor = character.IsOnFloor();
        }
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

        var velocity = character.Velocity;
        switch (gravity_mode)
        {
            case GravityMode.NORMAL:
                velocity.Y += gravity_force * (float)delta;
                break;
            case GravityMode.LOW:
                velocity.Y += gravity_force * low_gravity_multiplier * (float)delta;
                break;
            case GravityMode.NONE:
                break;
        }

        if (velocity.Y > max_fall_speed)
        {
            velocity.Y = max_fall_speed;
        }
        character.Velocity = velocity;

        var onFloor = character.IsOnFloor();
        if (!_wasOnFloor && onFloor)
        {
            EmitSignal(SignalName.landed);
        }
        else if (_wasOnFloor && !onFloor && character.Velocity.Y > 0.0f)
        {
            EmitSignal(SignalName.started_falling);
        }
        _wasOnFloor = onFloor;
    }

    public void set_mode(GravityMode mode) => gravity_mode = mode;
    public void set_mode(int mode) => gravity_mode = (GravityMode)Mathf.Clamp(mode, 0, 2);

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["gravity_force"] = gravity_force,
            ["gravity_mode"] = gravity_mode.ToString(),
            ["low_gravity_multiplier"] = low_gravity_multiplier,
            ["max_fall_speed"] = max_fall_speed,
            ["is_on_floor"] = character?.IsOnFloor() ?? false,
        };
    }
}
