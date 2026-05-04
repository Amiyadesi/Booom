using Godot;

[GlobalClass]
public partial class PlayerMovementParticles2D : Node2D
{
    [Export] public NodePath particles_path = new("DustParticles");
    [Export(PropertyHint.Range, "0.0,400.0,1.0,suffix:px/s")] public float min_ground_speed = 28.0f;

    private CharacterBody2D? _body;
    private GpuParticles2D? _particles;

    public override void _Ready()
    {
        _body = GetParentOrNull<CharacterBody2D>();
        _particles = GetNodeOrNull<GpuParticles2D>(particles_path);
        SetProcess(_particles != null);
    }

    public override void _Process(double delta)
    {
        if (_body == null || _particles == null)
        {
            return;
        }

        var velocity = _body.Velocity;
        var shouldEmit = _body.IsOnFloor() && Mathf.Abs(velocity.X) >= min_ground_speed;
        _particles.Emitting = shouldEmit;

        if (shouldEmit)
        {
            Scale = new Vector2(velocity.X < 0.0f ? -1.0f : 1.0f, 1.0f);
        }
    }
}
