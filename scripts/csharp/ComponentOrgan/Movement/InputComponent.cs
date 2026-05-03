using System.Collections.Generic;
using Godot;

[GlobalClass]
public partial class InputComponent : CharacterComponentBase
{
    [Signal] public delegate void movement_inputEventHandler(Vector2 direction);
    [Signal] public delegate void jump_pressedEventHandler();
    [Signal] public delegate void jump_releasedEventHandler();
    [Signal] public delegate void dash_pressedEventHandler();
    [Signal] public delegate void dash_releasedEventHandler();
    [Signal] public delegate void interact_pressedEventHandler();

    public enum InputSource { Player, Ai, Replay }

    [Export] public InputSource input_source = InputSource.Player;
    [Export] public float buffer_time = 0.1f;

    [ExportGroup("Input Map")]
    [Export] public StringName action_left = "left";
    [Export] public StringName action_right = "right";
    [Export] public StringName action_up = "up";
    [Export] public StringName action_down = "down";
    [Export] public StringName action_jump = "jump";
    [Export] public StringName action_dash = "dash";
    [Export] public StringName action_interact = "interact";

    public Vector2 direction = Vector2.Zero;
    public bool is_jump_held = false;
    public bool is_dash_held = false;
    public float jump_hold_time = 0.0f;
    public float dash_hold_time = 0.0f;

    private readonly System.Collections.Generic.Dictionary<string, float> _inputBuffer = new();

    protected override void OnDisable() => clear_all();
    protected override void OnEnable() => clear_all();

    public override void _Process(double delta)
    {
        if (self_driven)
        {
            tick(delta);
        }
    }

    public override void tick(double delta)
    {
        if (!enabled)
        {
            return;
        }

        if (input_source == InputSource.Player)
        {
            ProcessPlayerInput();
        }

        EmitSignal(SignalName.movement_input, direction);
        UpdateHoldTimers((float)delta);
        UpdateBuffer((float)delta);
    }

    private void ProcessPlayerInput()
    {
        var dir = Vector2.Zero;
        dir.X = Input.GetActionStrength(action_right) - Input.GetActionStrength(action_left);
        dir.Y = Input.GetActionStrength(action_down) - Input.GetActionStrength(action_up);
        simulate_move(dir);

        if (Input.IsActionJustPressed(action_jump))
        {
            simulate_jump(true);
        }
        else if (Input.IsActionJustReleased(action_jump))
        {
            simulate_jump(false);
        }

        if (Input.IsActionJustPressed(action_dash))
        {
            simulate_dash(true);
        }
        else if (Input.IsActionJustReleased(action_dash))
        {
            simulate_dash(false);
        }

        if (Input.IsActionJustPressed(action_interact))
        {
            simulate_interact();
        }
    }

    public void simulate_move(Vector2 dir) => direction = dir;

    public void simulate_jump(bool pressed)
    {
        if (pressed)
        {
            if (is_jump_held)
            {
                return;
            }

            is_jump_held = true;
            jump_hold_time = 0.0f;
            BufferInput("jump");
            EmitSignal(SignalName.jump_pressed);
        }
        else if (is_jump_held)
        {
            is_jump_held = false;
            EmitSignal(SignalName.jump_released);
        }
    }

    public void simulate_dash(bool pressed)
    {
        if (pressed)
        {
            if (is_dash_held)
            {
                return;
            }

            is_dash_held = true;
            dash_hold_time = 0.0f;
            BufferInput("dash");
            EmitSignal(SignalName.dash_pressed);
        }
        else if (is_dash_held)
        {
            is_dash_held = false;
            EmitSignal(SignalName.dash_released);
        }
    }

    public void simulate_interact() => EmitSignal(SignalName.interact_pressed);

    public Vector2 get_direction() => enabled ? direction : Vector2.Zero;
    public bool is_jump_being_held() => is_jump_held;
    public bool has_buffered_input(string action) => _inputBuffer.ContainsKey(action);

    public bool consume_buffered_input(string action)
    {
        if (!_inputBuffer.ContainsKey(action))
        {
            return false;
        }

        _inputBuffer.Remove(action);
        return true;
    }

    public void clear_all()
    {
        direction = Vector2.Zero;
        is_jump_held = false;
        is_dash_held = false;
        jump_hold_time = 0.0f;
        dash_hold_time = 0.0f;
        _inputBuffer.Clear();
    }

    private void UpdateHoldTimers(float delta)
    {
        if (is_jump_held)
        {
            jump_hold_time += delta;
        }
        if (is_dash_held)
        {
            dash_hold_time += delta;
        }
    }

    private void BufferInput(string action) => _inputBuffer[action] = buffer_time;

    private void UpdateBuffer(float delta)
    {
        var expired = new List<string>();
        var keys = new List<string>(_inputBuffer.Keys);
        foreach (var key in keys)
        {
            _inputBuffer[key] -= delta;
            if (_inputBuffer[key] <= 0.0f)
            {
                expired.Add(key);
            }
        }

        foreach (var action in expired)
        {
            _inputBuffer.Remove(action);
        }
    }

    public override Godot.Collections.Dictionary get_component_data()
    {
        return new Godot.Collections.Dictionary
        {
            ["enabled"] = enabled,
            ["input_source"] = input_source.ToString(),
            ["direction"] = direction,
            ["is_jump_held"] = is_jump_held,
            ["is_dash_held"] = is_dash_held,
            ["jump_hold_time"] = jump_hold_time,
            ["dash_hold_time"] = dash_hold_time,
        };
    }
}
