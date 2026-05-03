using Godot;

[GlobalClass]
public partial class Hitbox2D : Area2D
{
    [Signal] public delegate void hit_landedEventHandler(Area2D hurtbox);

    [Export] public int damage = 1;
    [Export] public bool one_shot = false;
    [Export] public bool is_lethal = false;

    public override void _Ready()
    {
        AreaEntered += OnAreaEntered;
    }

    private void OnAreaEntered(Area2D area)
    {
        if (!area.HasMethod("receive_hit"))
        {
            return;
        }

        if (area.Call("receive_hit", this).AsBool())
        {
            EmitSignal(SignalName.hit_landed, area);
            if (one_shot)
            {
                SetDeferred(Area2D.PropertyName.Monitoring, false);
            }
        }
    }
}
