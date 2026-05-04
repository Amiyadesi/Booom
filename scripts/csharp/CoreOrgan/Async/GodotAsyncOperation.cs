using Godot;

public partial class GodotAsyncOperation : RefCounted
{
    [Signal]
    public delegate void completedEventHandler();

    public bool IsCompleted { get; private set; }

    public void Complete()
    {
        if (IsCompleted)
        {
            return;
        }

        IsCompleted = true;
        EmitSignal(SignalName.completed);
    }
}
