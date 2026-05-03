using Godot;

[GlobalClass]
public partial class Hurtbox2D : Area2D
{
    [Signal] public delegate void hit_receivedEventHandler(Area2D hitbox);

    [Export] public NodePath receiver_path = new("");

    public bool receive_hit(Area2D hitbox)
    {
        EmitSignal(SignalName.hit_received, hitbox);
        var receiver = receiver_path.IsEmpty ? Owner : GetNodeOrNull<Node>(receiver_path);
        if (receiver != null && receiver.HasMethod("receive_hit"))
        {
            receiver.Call("receive_hit", hitbox);
        }
        return true;
    }
}
