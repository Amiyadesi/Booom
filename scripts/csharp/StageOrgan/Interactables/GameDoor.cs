using Godot;

[GlobalClass]
public partial class GameDoor : Area2D
{
    [Signal]
    public delegate void door_activatedEventHandler(StringName sourceDoorId, int targetStageId, StringName targetDoorId);

    [Export]
    public StringName door_id = new("");

    [Export(PropertyHint.Range, "1,10")]
    public int target_stage_id = 1;

    [Export]
    public StringName target_door_id = new("");

    [Export]
    public Vector2 spawn_offset = Vector2.Zero;

    public bool is_player_in_flag;
    public bool is_in_transition_flag;

    private Sprite2D? button_sprite;
    private AnimatedSprite2D? door_animated_sprite_2d;

    public override void _Ready()
    {
        button_sprite = GetNodeOrNull<Sprite2D>("ButtonSprite");
        door_animated_sprite_2d = GetNodeOrNull<AnimatedSprite2D>("DoorAnimatedSprite2D");

        BodyEntered += _ =>
        {
            is_player_in_flag = true;
            button_sprite?.Show();
        };

        BodyExited += _ =>
        {
            is_player_in_flag = false;
            button_sprite?.Hide();
        };

        button_sprite?.Hide();
    }

    public override void _Input(InputEvent @event)
    {
        TryActivate(@event);
    }

    public override void _UnhandledKeyInput(InputEvent @event)
    {
        TryActivate(@event);
    }

    private void TryActivate(InputEvent @event)
    {
        if (!is_player_in_flag)
        {
            return;
        }

        if (@event.IsActionPressed("interact") && !is_in_transition_flag)
        {
            door_animated_sprite_2d?.Play("door_open");
            is_in_transition_flag = true;
            EmitSignal(SignalName.door_activated, get_door_id(), target_stage_id, target_door_id);
        }
    }

    public StringName get_door_id()
    {
        return door_id.IsEmpty ? new StringName(Name) : door_id;
    }

    public Vector2 get_spawn_position()
    {
        return GlobalPosition + spawn_offset;
    }
}
