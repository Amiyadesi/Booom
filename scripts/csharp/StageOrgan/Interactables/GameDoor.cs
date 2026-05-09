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

    [Export]
    public bool show_door_art = true;

    [Export]
    public bool lock_player_on_transition = true;

    public bool is_player_in_flag;
    public bool is_in_transition_flag;

    private Sprite2D? button_sprite;
    private AnimatedSprite2D? door_animated_sprite_2d;
    private Sprite2D? navigate_sprite;
    private PlayerComponent? _transitionLockedPlayer;

    public override void _Ready()
    {
        button_sprite = GetNodeOrNull<Sprite2D>("ButtonSprite");
        door_animated_sprite_2d = GetNodeOrNull<AnimatedSprite2D>("DoorAnimatedSprite2D");
        navigate_sprite = GetNodeOrNull<Sprite2D>("Navigate");
        var doorIdText = door_id.ToString();
        if (navigate_sprite != null && doorIdText.Length > 5 && char.IsDigit(doorIdText[5]))
        {
            navigate_sprite.Frame = Mathf.Max(0, doorIdText[5] - '1');
        }
        ApplyDoorArtVisibility();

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

    private async void TryActivate(InputEvent @event)
    {
        if (!is_player_in_flag)
        {
            return;
        }

        if (@event.IsActionPressed("interact") && !is_in_transition_flag)
        {
            GetViewport()?.SetInputAsHandled();
            is_in_transition_flag = true;
            SetTransitionInputLocked(true);
            if (show_door_art && door_animated_sprite_2d != null)
            {
                door_animated_sprite_2d.Play("door_open");
                await ToSignal(door_animated_sprite_2d, AnimatedSprite2D.SignalName.AnimationFinished);
            }
            EmitSignal(SignalName.door_activated, get_door_id(), target_stage_id, target_door_id);
        }
    }

    public void play_close_animation()
    {
        if (show_door_art && door_animated_sprite_2d != null)
        {
            door_animated_sprite_2d.Play("door_close");
        }
    }

    public void release_transition_input_lock()
    {
        SetTransitionInputLocked(false);
    }

    public StringName get_door_id()
    {
        return door_id.IsEmpty ? new StringName(Name) : door_id;
    }

    public Vector2 get_spawn_position()
    {
        return GlobalPosition + spawn_offset;
    }

    private void ApplyDoorArtVisibility()
    {
        if (door_animated_sprite_2d != null)
        {
            door_animated_sprite_2d.Visible = show_door_art;
        }
        if (navigate_sprite != null)
        {
            navigate_sprite.Visible = show_door_art;
        }
    }

    private void SetTransitionInputLocked(bool locked)
    {
        if (!lock_player_on_transition)
        {
            return;
        }

        var player = _transitionLockedPlayer ?? FindPlayer();
        if (player == null)
        {
            return;
        }

        player.set_dialogue_control_locked(locked);
        player.Set("can_pause", !locked);
        _transitionLockedPlayer = locked ? player : null;
    }

    private PlayerComponent? FindPlayer()
    {
        foreach (var body in GetOverlappingBodies())
        {
            if (body is PlayerComponent player)
            {
                return player;
            }
        }

        return GetTree()?.GetFirstNodeInGroup("player") as PlayerComponent;
    }
}
