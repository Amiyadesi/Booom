using Godot;

[GlobalClass]
public partial class MoveComponent : CharacterComponentBase
{
    [Signal] public delegate void started_movingEventHandler();
    [Signal] public delegate void stopped_movingEventHandler();

    [Export] public float speed = 400.0f;
    [Export] public float acceleration = 2048.0f;
    [Export] public float speed_multiplier = 1.0f;
    [Export] public float air_speed_multiplier = 0.5f;
    [Export] public InputComponent? input_component;

    public bool is_moving = false;
    private bool _prevMoving = false;

    protected override void ComponentReady()
    {
        input_component ??= FindComponent<InputComponent>();
    }

    protected override void OnDisable()
    {
        if (!is_moving)
        {
            return;
        }

        is_moving = false;
        _prevMoving = false;
        EmitSignal(SignalName.stopped_moving);
    }

    protected override void OnEnable()
    {
        _prevMoving = false;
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

        var dir = input_component?.get_direction() ?? Vector2.Zero;
        var effectiveMultiplier = speed_multiplier;
        if (!character.IsOnFloor())
        {
            effectiveMultiplier *= air_speed_multiplier;
        }

        var velocity = character.Velocity;
        var targetVx = dir.X * speed * effectiveMultiplier;
        velocity.X = Mathf.MoveToward(velocity.X, targetVx, acceleration * (float)delta);
        character.Velocity = velocity;

        is_moving = character.IsOnFloor() && Mathf.Abs(character.Velocity.X) > 1.0f;
        if (is_moving && !_prevMoving)
        {
            EmitSignal(SignalName.started_moving);
        }
        else if (!is_moving && _prevMoving)
        {
            EmitSignal(SignalName.stopped_moving);
        }
        _prevMoving = is_moving;
    }

    public void set_speed_multiplier(float multiplier) => speed_multiplier = multiplier;

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["speed"] = speed,
            ["acceleration"] = acceleration,
            ["speed_multiplier"] = speed_multiplier,
            ["is_moving"] = is_moving,
            ["current_velocity_x"] = character?.Velocity.X ?? 0.0f,
        };
    }
}
