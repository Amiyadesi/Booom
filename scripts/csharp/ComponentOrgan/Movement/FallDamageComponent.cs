using Godot;

[GlobalClass]
public partial class FallDamageComponent : CharacterComponentBase
{
    [Signal] public delegate void fall_impactEventHandler(float startY, float endY, float fallDistance, int damage);

    [Export] public float safe_fall_distance = 180.0f;
    [Export] public float damage_per_pixel = 0.10f;
    [Export] public NodePath health_component_path = new("");
    [Export] public bool auto_apply_damage = true;

    public Node? health_component;

    private bool _wasOnFloor = true;
    private bool _trackingFall = false;
    private float _fallStartY = 0.0f;
    private float _highestPointY = 0.0f;

    protected override void ComponentReady()
    {
        if (character != null)
        {
            _wasOnFloor = character.IsOnFloor();
        }
        if (!health_component_path.IsEmpty)
        {
            health_component = GetNodeOrNull<Node>(health_component_path);
        }
    }

    protected override void OnDisable()
    {
        _trackingFall = false;
        _wasOnFloor = true;
        _highestPointY = 0.0f;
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
        if (!onFloor && _wasOnFloor)
        {
            _trackingFall = true;
            _fallStartY = character.GlobalPosition.Y;
            _highestPointY = character.GlobalPosition.Y;
        }
        else if (!onFloor && _trackingFall)
        {
            _highestPointY = Mathf.Min(_highestPointY, character.GlobalPosition.Y);
        }
        else if (onFloor && !_wasOnFloor && _trackingFall)
        {
            var endY = character.GlobalPosition.Y;
            var fallDistance = Mathf.Max(endY - _highestPointY, 0.0f);
            var damage = CalculateDamage(fallDistance);
            if (auto_apply_damage && damage > 0 && health_component != null)
            {
                health_component.Call("damage", damage);
            }
            EmitSignal(SignalName.fall_impact, _fallStartY, endY, fallDistance, damage);
            _trackingFall = false;
            _highestPointY = 0.0f;
        }

        _wasOnFloor = onFloor;
    }

    private int CalculateDamage(float fallDistance)
    {
        if (fallDistance <= safe_fall_distance)
        {
            return 0;
        }
        return Mathf.Max(Mathf.RoundToInt((fallDistance - safe_fall_distance) * damage_per_pixel), 1);
    }

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["safe_fall_distance"] = safe_fall_distance,
            ["damage_per_pixel"] = damage_per_pixel,
            ["tracking_fall"] = _trackingFall,
            ["fall_start_y"] = _fallStartY,
            ["highest_point_y"] = _highestPointY,
        };
    }
}
