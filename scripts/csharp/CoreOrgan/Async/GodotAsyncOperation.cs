using Godot;

public partial class GodotAsyncOperation : RefCounted
{
    [Signal]
    public delegate void completedEventHandler();

    public void Complete()
    {
        EmitSignal(SignalName.completed);
    }
}
