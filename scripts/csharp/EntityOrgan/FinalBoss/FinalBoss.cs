using System;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class FinalBoss : Node2D
{
    [Signal]
    public delegate void health_changedEventHandler(int current, int max);

    [Signal]
    public delegate void phase_changedEventHandler(string phase);

    [Signal]
    public delegate void defeatedEventHandler();

    [Export]
    public int max_health = 200;

    [Export]
    public StringName window_id = new("game");

    [Export]
    public double ui_deception_interval = 2.6;

    [Export]
    public double window_attack_interval = 3.2;

    [Export]
    public Vector2I window_shift_offset = new(180, -64);

    [Export]
    public Dictionary crush_edges = new()
    {
        ["left"] = -96,
        ["top"] = -48,
        ["right"] = -96,
        ["bottom"] = -72,
    };

    [Export]
    public double crush_duration = 0.28;

    [Export]
    public double crush_hold_seconds = 0.65;

    [Export]
    public int teaser_window_count = 3;

    public int current_health;

    private StringName _phase = new("ui");
    private CanvasLayer? _fakeUiLayer;
    private int _shiftSign = 1;
    private int _activeCrushToken;
    private bool _defeated;
    private double _tellTimer;
    private double _attackTimer;
    private int _attackIndex;

    public override void _Ready()
    {
        current_health = max_health;
        _tellTimer = 0.0;
        _attackTimer = 0.0;
        EmitSignal(SignalName.health_changed, current_health, max_health);
        EmitSignal(SignalName.phase_changed, _phase.ToString());
        perform_ui_deception();
    }

    public override void _PhysicsProcess(double delta)
    {
        if (_defeated)
        {
            return;
        }

        if (_phase == new StringName("ui"))
        {
            _tellTimer -= delta;
            if (_tellTimer <= 0.0)
            {
                perform_ui_deception();
                _tellTimer = ui_deception_interval;
            }

            return;
        }

        _attackTimer -= delta;
        if (_attackTimer > 0.0)
        {
            return;
        }

        if (_attackIndex % 2 == 0)
        {
            perform_window_crush();
        }
        else
        {
            perform_window_shift();
        }

        _attackIndex += 1;
        _attackTimer = window_attack_interval;
    }

    public bool receive_hit(Area2D? hitbox)
    {
        if (_defeated)
        {
            return false;
        }

        if (hitbox != null && hitbox.HasMethod("get_team") && hitbox.Call("get_team").AsStringName() != new StringName("player"))
        {
            return false;
        }

        var damageValue = hitbox?.Get("damage").AsInt32() ?? 1;
        take_damage(Math.Max(damageValue, 1));
        return true;
    }

    public void take_damage(int amount)
    {
        if (_defeated)
        {
            return;
        }

        current_health = Math.Max(current_health - amount, 0);
        EmitSignal(SignalName.health_changed, current_health, max_health);
        if (current_health <= 0)
        {
            trigger_defeat();
            return;
        }

        if (current_health <= (int)(max_health * 0.67) && _phase == new StringName("ui"))
        {
            _change_phase(new StringName("window"));
        }
    }

    public void perform_ui_deception()
    {
        spawn_fake_error("Boundary access violation", new Vector2(320.0f + GD.Randf() * 420.0f, 110.0f + GD.Randf() * 220.0f));
        var controller = _resolve_window_controller();
        controller?.shake(new Vector2I(10, 0), 0.16, 2);
    }

    public void spawn_fake_error(string message, Vector2 pos)
    {
        var layer = _ensure_fake_ui_layer();
        var panel = new PanelContainer
        {
            Position = pos,
            CustomMinimumSize = new Vector2(280.0f, 86.0f),
            Modulate = new Color(1, 1, 1, 0),
        };

        var style = new StyleBoxFlat
        {
            BgColor = new Color(0.05f, 0.05f, 0.06f, 0.92f),
            BorderColor = new Color(0.92f, 0.15f, 0.08f, 0.95f),
        };
        style.SetBorderWidthAll(2);
        panel.AddThemeStyleboxOverride("panel", style);

        var label = new Label
        {
            Text = $"ERROR\n{message}",
            AutowrapMode = TextServer.AutowrapMode.WordSmart,
        };
        label.AddThemeColorOverride("font_color", new Color(1.0f, 0.86f, 0.72f));
        panel.AddChild(label);
        layer.AddChild(panel);

        var tween = CreateTween();
        tween.TweenProperty(panel, "modulate:a", 1.0, 0.08);
        tween.TweenInterval(1.15);
        tween.TweenProperty(panel, "modulate:a", 0.0, 0.18);
        tween.TweenCallback(Callable.From(panel.QueueFree));
    }

    public void perform_window_crush()
    {
        crush_window(crush_edges, crush_hold_seconds, crush_duration);
    }

    public void perform_window_shift()
    {
        _shiftSign *= -1;
        shift_window(window_shift_offset * _shiftSign, 0.24);
    }

    public async void crush_window(Dictionary? edges = null, double holdSeconds = -1.0, double duration = -1.0)
    {
        var bounds = _resolve_window_bounds_manager();
        if (bounds == null)
        {
            return;
        }

        if (_activeCrushToken != 0)
        {
            bounds.end_temporary_edges(_activeCrushToken);
            _activeCrushToken = 0;
        }

        var resolvedEdges = edges == null || edges.Count == 0 ? crush_edges : edges;
        _activeCrushToken = _call_bounds_with_duration(bounds, "begin_temporary_edges", resolvedEdges, duration);
        if (holdSeconds < 0.0)
        {
            holdSeconds = crush_hold_seconds;
        }

        if (holdSeconds <= 0.0)
        {
            return;
        }

        await ToSignal(GetTree().CreateTimer(holdSeconds), SceneTreeTimer.SignalName.Timeout);
        if (_defeated || !IsInstanceValid(bounds) || _activeCrushToken == 0)
        {
            return;
        }

        _call_bounds_with_duration(bounds, "end_temporary_edges", _activeCrushToken, duration);
        _activeCrushToken = 0;
    }

    public void shift_window(Vector2I offset, double duration = 0.24)
    {
        var bounds = _resolve_window_bounds_manager();
        if (bounds != null)
        {
            bounds.shift_window(offset, duration);
            return;
        }

        var controller = _resolve_window_controller();
        var targetWindow = _resolve_managed_window();
        if (controller != null && targetWindow != null)
        {
            controller.animate_position(targetWindow.Position + offset, duration);
        }
    }

    public void restore_window(double duration = 0.24)
    {
        var bounds = _resolve_window_bounds_manager();
        if (bounds != null)
        {
            bounds.restore_base_window(duration);
            return;
        }

        _resolve_window_controller()?.restore_base_rect(duration);
    }

    public void show_multi_window_teaser()
    {
        var manager = _resolve_window_manager();
        manager?.spawn_observation_teaser_windows(teaser_window_count);
    }

    public void trigger_defeat()
    {
        if (_defeated)
        {
            return;
        }

        _defeated = true;
        restore_window(0.22);
        show_multi_window_teaser();
        GameEvents.EmitFinalBossDefeated();
        EmitSignal(SignalName.defeated);
    }

    private void _change_phase(StringName nextPhase)
    {
        _phase = nextPhase;
        _attackTimer = 0.0;
        _attackIndex = 0;
        EmitSignal(SignalName.phase_changed, _phase.ToString());
    }

    private CanvasLayer _ensure_fake_ui_layer()
    {
        if (_fakeUiLayer != null)
        {
            return _fakeUiLayer;
        }

        _fakeUiLayer = new CanvasLayer
        {
            Name = "FakeErrorLayer",
            Layer = 40,
        };
        AddChild(_fakeUiLayer);
        return _fakeUiLayer;
    }

    private WindowBoundsManager? _resolve_window_bounds_manager()
    {
        foreach (var node in GetTree().GetNodesInGroup(WindowBoundsManager.GROUP_NAME))
        {
            if (node is WindowBoundsManager manager && manager.window_id == window_id)
            {
                return manager;
            }
        }

        return GetTree().GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
    }

    private ManagedWindowController? _resolve_window_controller()
    {
        var manager = _resolve_window_manager();
        return manager?.get_controller_by_id(window_id);
    }

    private Window? _resolve_managed_window()
    {
        var manager = _resolve_window_manager();
        return manager?.get_window_by_id(window_id);
    }

    private WindowManager? _resolve_window_manager()
    {
        return GetTree().GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
    }

    private static int _call_bounds_with_duration(WindowBoundsManager bounds, string method, Variant firstArg, double duration)
    {
        var previousDuration = bounds.animation_duration;
        if (duration >= 0.0)
        {
            bounds.animation_duration = duration;
        }

        var result = 0;
        if (method == "begin_temporary_edges")
        {
            result = bounds.begin_temporary_edges(firstArg.AsGodotDictionary());
        }
        else if (method == "end_temporary_edges")
        {
            bounds.end_temporary_edges(firstArg.AsInt32());
        }

        if (duration >= 0.0)
        {
            bounds.animation_duration = previousDuration;
        }

        return result;
    }
}
