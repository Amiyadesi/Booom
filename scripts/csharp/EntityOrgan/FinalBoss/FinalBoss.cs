using System;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class FinalBoss : Node2D
{
    [Signal] public delegate void health_changedEventHandler(int current, int max);
    [Signal] public delegate void phase_changedEventHandler(string phase);
    [Signal] public delegate void defeatedEventHandler();

    private const string PhaseEdgeEscape = "edge_escape";
    private const string PhaseWindowTug = "window_tug";
    private const string PhaseCameraDetach = "camera_detach";
    private const float Phase2HealthRatio = 0.70f;
    private const float Phase3HealthRatio = 0.35f;
    private const int VisibilityStateNone = 0;
    private const int VisibilityStatePartial = 1;
    private const int VisibilityStateFull = 2;

    [Export] public int max_health = 240;
    [Export] public StringName window_id = new("game");
    [Export] public float visible_damage_per_second = 10.0f;
    [Export] public float offscreen_regen_per_second = 5.0f;
    [Export] public float edge_escape_speed = 86.0f;
    [Export] public float window_tug_speed = 126.0f;
    [Export] public float camera_detach_speed = 158.0f;
    [Export] public double window_tug_interval = 3.1;
    [Export] public double window_tug_hold_seconds = 0.8;
    [Export] public double window_tug_duration = 0.26;
    [Export] public Dictionary window_tug_edges = new()
    {
        ["left"] = -120,
        ["top"] = -72,
        ["right"] = -120,
        ["bottom"] = -72,
    };

    public int current_health;

    private string _phase = PhaseEdgeEscape;
    private bool _defeated;
    private double _attackTimer;
    private int _activeTugToken;
    private bool _tugRunning;
    private float _visibleDamageAccumulator;
    private float _offscreenRegenAccumulator;
    private Node? _mainViewportVisibility;
    private Polygon2D? _outerRing;
    private Polygon2D? _core;
    private Vector2 _edgeOrbitDirection = Vector2.Right;

    public override void _Ready()
    {
        current_health = max_health;
        _mainViewportVisibility = GetNodeOrNull<Node>("%MainViewportVisibility");
        _outerRing = GetNodeOrNull<Polygon2D>("Body/Visuals/OuterRing");
        _core = GetNodeOrNull<Polygon2D>("Body/Visuals/Core");
        _attackTimer = window_tug_interval;
        EmitSignal(SignalName.health_changed, current_health, max_health);
        EmitSignal(SignalName.phase_changed, _phase);
    }

    public override void _PhysicsProcess(double delta)
    {
        if (_defeated)
        {
            return;
        }

        var visible = IsVisibleToMainViewport();
        if (visible)
        {
            ApplyPassiveDamage((float)delta);
        }
        else
        {
            ApplyOffscreenRegen((float)delta);
        }

        if (_phase == PhaseEdgeEscape)
        {
            perform_edge_escape((float)delta);
        }
        else if (_phase == PhaseWindowTug)
        {
            perform_window_tug((float)delta);
        }
        else if (_phase == PhaseCameraDetach)
        {
            perform_camera_detach_chase((float)delta);
        }

        UpdateVisualState(visible);
    }

    public bool receive_hit(Area2D? hitbox)
    {
        if (_defeated || !IsVisibleToMainViewport())
        {
            return false;
        }

        var damageValue = hitbox?.Get("damage").AsInt32() ?? 1;
        take_damage(Math.Max(damageValue, 1));
        return true;
    }

    public void take_damage(int amount)
    {
        if (_defeated || amount <= 0)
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

        UpdatePhaseFromHealth();
    }

    public string get_current_phase() => _phase;
    public bool is_defeated() => _defeated;

    public void perform_edge_escape(float delta)
    {
        var player = GetTree()?.GetFirstNodeInGroup("player") as Node2D;
        var away = player == null ? _edgeOrbitDirection : (GlobalPosition - player.GlobalPosition).Normalized();
        if (away == Vector2.Zero)
        {
            away = _edgeOrbitDirection;
        }

        _edgeOrbitDirection = _edgeOrbitDirection.Rotated(delta * 0.7f).Normalized();
        GlobalPosition += (away * 0.7f + _edgeOrbitDirection * 0.3f).Normalized() * edge_escape_speed * delta;
    }

    public async void perform_window_tug(float delta = 0.0f)
    {
        GlobalPosition += _edgeOrbitDirection.Rotated(0.35f).Normalized() * window_tug_speed * delta;
        _attackTimer -= delta;
        if (_attackTimer > 0.0)
        {
            return;
        }

        var bounds = ResolveWindowBoundsManager();
        if (bounds == null)
        {
            _attackTimer = window_tug_interval;
            return;
        }
        if (_tugRunning)
        {
            return;
        }

        _tugRunning = true;
        _attackTimer = window_tug_interval;
        if (_activeTugToken != 0)
        {
            bounds.end_temporary_edges(_activeTugToken);
            _activeTugToken = 0;
        }

        var previousDuration = bounds.animation_duration;
        bounds.animation_duration = window_tug_duration;
        _activeTugToken = bounds.begin_temporary_edges(window_tug_edges);
        bounds.animation_duration = previousDuration;
        AudioCues.Play(AudioCue.WindowResize);

        await ToSignal(GetTree().CreateTimer(window_tug_hold_seconds), SceneTreeTimer.SignalName.Timeout);
        if (_defeated || !IsInstanceValid(bounds) || _activeTugToken == 0)
        {
            _tugRunning = false;
            return;
        }

        previousDuration = bounds.animation_duration;
        bounds.animation_duration = window_tug_duration;
        bounds.end_temporary_edges(_activeTugToken);
        bounds.animation_duration = previousDuration;
        _activeTugToken = 0;
        _tugRunning = false;
    }

    public void trigger_phase3_camera_detach()
    {
        var stage4 = GetTree()?.GetFirstNodeInGroup("stage4");
        if (stage4 != null && stage4.HasMethod("trigger_phase3_camera_detach"))
        {
            stage4.Call("trigger_phase3_camera_detach");
        }
    }

    private void perform_camera_detach_chase(float delta)
    {
        GlobalPosition += _edgeOrbitDirection.Rotated(-0.5f).Normalized() * camera_detach_speed * delta;
        _edgeOrbitDirection = _edgeOrbitDirection.Rotated(delta * 1.2f).Normalized();
    }

    private bool IsVisibleToMainViewport()
    {
        // VisibilityState values come from MainViewportVisibilityBase2D.VisibilityState.
        var state = _mainViewportVisibility?.HasMethod("get_visibility_state") == true
            ? _mainViewportVisibility.Call("get_visibility_state").AsInt32()
            : VisibilityStatePartial;
        return state == VisibilityStatePartial || state == VisibilityStateFull;
    }

    private void ApplyPassiveDamage(float delta)
    {
        _visibleDamageAccumulator += visible_damage_per_second * delta;
        var damage = Mathf.FloorToInt(_visibleDamageAccumulator);
        if (damage <= 0)
        {
            return;
        }

        _visibleDamageAccumulator -= damage;
        take_damage(damage);
    }

    private void ApplyOffscreenRegen(float delta)
    {
        if (current_health >= max_health)
        {
            _offscreenRegenAccumulator = 0.0f;
            return;
        }

        _offscreenRegenAccumulator += offscreen_regen_per_second * delta;
        var regen = Mathf.FloorToInt(_offscreenRegenAccumulator);
        if (regen <= 0)
        {
            return;
        }

        _offscreenRegenAccumulator -= regen;
        current_health = Math.Min(max_health, current_health + regen);
        EmitSignal(SignalName.health_changed, current_health, max_health);
    }

    private void UpdatePhaseFromHealth()
    {
        var ratio = current_health / (float)Math.Max(max_health, 1);
        if (ratio <= Phase3HealthRatio && _phase != PhaseCameraDetach)
        {
            ChangePhase(PhaseCameraDetach);
            trigger_phase3_camera_detach();
        }
        else if (ratio <= Phase2HealthRatio && _phase == PhaseEdgeEscape)
        {
            ChangePhase(PhaseWindowTug);
        }
    }

    private void ChangePhase(string nextPhase)
    {
        _phase = nextPhase;
        _attackTimer = 0.0;
        AudioCues.Play(nextPhase == PhaseCameraDetach ? AudioCue.Phase3Flash : AudioCue.BossPreAttack);
        EmitSignal(SignalName.phase_changed, _phase);
    }

    private void UpdateVisualState(bool visible)
    {
        if (_outerRing != null)
        {
            var phaseDarken = _phase == PhaseCameraDetach ? 0.55f : 1.0f;
            _outerRing.Color = visible
                ? new Color(1.0f, 0.16f, 0.04f, 0.92f)
                : new Color(0.18f * phaseDarken, 0.08f * phaseDarken, 0.12f * phaseDarken, 0.45f);
        }
        if (_core != null)
        {
            _core.Color = _phase == PhaseCameraDetach
                ? new Color(0.32f, 0.05f, 0.08f, 0.92f)
                : new Color(0.08f, 0.95f, 1.0f, visible ? 0.95f : 0.42f);
        }
    }

    private void trigger_defeat()
    {
        if (_defeated)
        {
            return;
        }

        _defeated = true;
        if (_activeTugToken != 0)
        {
            ResolveWindowBoundsManager()?.end_temporary_edges(_activeTugToken);
            _activeTugToken = 0;
        }
        _tugRunning = false;

        ResolveWindowBoundsManager()?.restore_base_window(0.24);
        var stage4 = GetTree()?.GetFirstNodeInGroup("stage4");
        if (stage4 != null && stage4.HasMethod("restore_phase3_camera_detach"))
        {
            stage4.Call("restore_phase3_camera_detach");
        }

        AudioCues.Play(AudioCue.BossDeath1);
        GameEvents.EmitFinalBossDefeated();
        EmitSignal(SignalName.defeated);
    }

    private WindowBoundsManager? ResolveWindowBoundsManager()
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
}
