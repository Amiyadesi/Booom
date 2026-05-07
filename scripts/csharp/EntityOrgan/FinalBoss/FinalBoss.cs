using System;
using System.Collections.Generic;
using Godot;
using GodotDictionary = Godot.Collections.Dictionary;

[GlobalClass]
public partial class FinalBoss : Node2D
{
    [Signal] public delegate void health_changedEventHandler(int current, int max);
    [Signal] public delegate void phase_changedEventHandler(string phase);
    [Signal] public delegate void defeatedEventHandler();

    private const string Phase1Tracking = "phase1_tracking";
    private const string Phase2WindowTug = "phase2_window_tug";
    private const string Phase3CameraDetach = "phase3_camera_detach";
    private const string BossLaserMaterialPath = "res://scenes/EntityOrgan/Boss/boss_laser_shader.tres";
    private const float Phase2HealthRatio = 0.70f;
    private const float Phase3HealthRatio = 0.35f;
    private const int VisibilityStateNone = 0;
    private const int VisibilityStatePartial = 1;
    private const int VisibilityStateFull = 2;

    private enum Phase3MotionState { Fleeing, Still }

    [Export] public int max_health = 240;
    [Export] public StringName window_id = new("game");
    [Export] public NodePath spawn_points_path = new("../SpawnPoints");
    [Export] public PackedScene? projectile_scene;
    [Export] public float visible_damage_per_second = 10.0f;
    [Export] public float offscreen_regen_per_second = 4.8f;

    [ExportGroup("Phase 1")]
    [Export] public float phase1_projectile_speed = 230.0f;
    [Export] public float phase1_shoot_interval = 2.0f;
    [Export] public float phase1_laser_interval = 5.0f;
    [Export] public float phase1_hurt_teleport_seconds = 0.5f;

    [ExportGroup("Phase 2")]
    [Export] public float phase2_projectile_speed = 260.0f;
    [Export] public float phase2_shoot_interval = 1.65f;
    [Export] public float window_crush_cooldown = 8.0f;
    [Export] public float window_crush_hold_seconds = 4.0f;
    [Export] public float phase2_counter_relief_seconds = 2.4f;
    [Export] public GodotDictionary window_crush_edges = new()
    {
        ["left"] = -192,
        ["top"] = -108,
        ["right"] = -192,
        ["bottom"] = -108,
    };
    [Export] public float gravity_cooldown = 6.0f;
    [Export] public float gravity_duration = 3.0f;
    [Export] public float gravity_strength = 200.0f;

    [ExportGroup("Phase 3")]
    [Export] public float phase3_projectile_speed = 295.0f;
    [Export] public float phase3_shoot_interval = 1.25f;
    [Export] public float phase3_flee_speed = 250.0f;
    [Export] public float phase3_flee_seconds = 3.5f;
    [Export] public float phase3_still_seconds = 2.0f;

    [ExportGroup("Attacks")]
    [Export] public float projectile_spawn_offset = 76.0f;
    [Export] public float projectile_spread_degrees = 30.0f;
    [Export] public float projectile_lead_seconds = 0.12f;
    [Export] public float laser_sweep_seconds = 1.2f;
    [Export] public float laser_sweep_arc_degrees = 78.0f;

    public int current_health;

    private readonly List<Marker2D> _spawnPoints = new();
    private readonly RandomNumberGenerator _rng = new();

    private string _phase = Phase1Tracking;
    private bool _defeated;
    private int _visibilityStateOverride = -1;
    private int _currentPointIndex;
    private float _shootTimer;
    private float _laserTimer;
    private float _hurtAccumulator;
    private float _visibleDamageAccumulator;
    private float _offscreenRegenAccumulator;
    private float _windowCrushTimer;
    private int _windowCrushToken;
    private float _windowCrushHoldRemaining;
    private float _gravityTimer;
    private float _gravityRemaining;
    private bool _gravityActive;
    private bool _laserSweepActive;
    private float _laserSweepTimer;
    private float _laserSweepStartAngle;
    private Vector2 _phase3FleeDirection = Vector2.Right;
    private Phase3MotionState _phase3MotionState = Phase3MotionState.Fleeing;
    private float _phase3StateTimer;
    private Node? _mainViewportVisibility;
    private Polygon2D? _outerRing;
    private Polygon2D? _core;
    private LaserBeam2D? _bossLaser;

    public override void _Ready()
    {
        _rng.Randomize();
        current_health = max_health;
        _mainViewportVisibility = GetNodeOrNull<Node>("%MainViewportVisibility");
        _outerRing = GetNodeOrNull<Polygon2D>("Body/Visuals/OuterRing");
        _core = GetNodeOrNull<Polygon2D>("Body/Visuals/Core");
        _bossLaser = GetNodeOrNull<LaserBeam2D>("BossLaserBeam");
        if (_bossLaser != null)
        {
            _bossLaser.team = LaserBeam2D.BOSS_TEAM;
            ApplyBossLaserMaterial();
            _bossLaser.beam_color = new Color(1.0f, 0.18f, 0.04f, 0.94f);
            _bossLaser.set_active(false);
        }

        if (projectile_scene == null)
        {
            projectile_scene = GD.Load<PackedScene>("res://scenes/EntityOrgan/Boss/polygon_boss_projectile_2d.tscn");
        }

        ResolveSpawnPoints();
        MoveToCurrentSpawnPoint();
        ResetPhase1Timers();
        EmitSignal(SignalName.health_changed, current_health, max_health);
        EmitSignal(SignalName.phase_changed, _phase);
    }

    public override void _PhysicsProcess(double delta)
    {
        TickBoss((float)delta);
    }

    private void ApplyBossLaserMaterial()
    {
        if (_bossLaser == null)
        {
            return;
        }

        var line = _bossLaser.GetNodeOrNull<Line2D>("Line2D");
        var sourceMaterial = GD.Load<Material>(BossLaserMaterialPath);
        if (line == null || sourceMaterial == null)
        {
            return;
        }

        if (sourceMaterial.Duplicate(true) is not Material material)
        {
            return;
        }

        material.ResourceLocalToScene = true;
        line.Material = material;
    }

    public void debug_physics_tick(float delta)
    {
        TickBoss(delta);
    }

    public void force_visibility_state_for_test(int state)
    {
        _visibilityStateOverride = Mathf.Clamp(state, VisibilityStateNone, VisibilityStateFull);
    }

    public void clear_visibility_state_override_for_test()
    {
        _visibilityStateOverride = -1;
    }

    public string get_current_phase() => _phase;
    public bool is_defeated() => _defeated;
    public bool is_phase2_pressure_active() => _phase == Phase2WindowTug && (_windowCrushHoldRemaining > 0.0f || _gravityActive);

    public bool counter_phase2_pressure()
    {
        if (!is_phase2_pressure_active())
        {
            return false;
        }

        ClearWindowCrush();
        StopGravity();
        _windowCrushTimer = Math.Max(_windowCrushTimer, phase2_counter_relief_seconds);
        _gravityTimer = Math.Max(_gravityTimer, phase2_counter_relief_seconds);
        play_window_crush_vfx();
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        UpdateVisualState(IsVisibleToMainViewport());
        return true;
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

    private void TickBoss(float delta)
    {
        if (_defeated)
        {
            return;
        }

        var visible = IsVisibleToMainViewport();
        if (visible)
        {
            ApplyPassiveDamage(delta);
        }
        else
        {
            ApplyOffscreenRegen(delta);
        }

        TickLaserSweep(delta);
        switch (_phase)
        {
            case Phase1Tracking:
                PerformPhase1Tracking(delta, visible);
                break;
            case Phase2WindowTug:
                PerformPhase2WindowTug(delta);
                break;
            case Phase3CameraDetach:
                PerformPhase3CameraDetach(delta);
                break;
        }

        UpdateVisualState(visible);
    }

    private void PerformPhase1Tracking(float delta, bool visible)
    {
        TickSpreadBullets(delta, phase1_shoot_interval, phase1_projectile_speed);
        TickLaserAttack(delta, phase1_laser_interval);

        if (visible)
        {
            _hurtAccumulator += delta;
            if (_hurtAccumulator >= phase1_hurt_teleport_seconds)
            {
                TeleportToNextPoint();
                _hurtAccumulator = 0.0f;
            }
        }
        else
        {
            _hurtAccumulator = 0.0f;
        }
    }

    private void PerformPhase2WindowTug(float delta)
    {
        TickSpreadBullets(delta, phase2_shoot_interval, phase2_projectile_speed);
        TickLaserAttack(delta, phase1_laser_interval * 0.85f);

        TickWindowCrushHold(delta);
        _windowCrushTimer -= delta;
        if (_windowCrushTimer <= 0.0f)
        {
            if (_gravityActive)
            {
                _windowCrushTimer = 0.45f;
            }
            else
            {
                PerformWindowCrush();
                _windowCrushTimer = window_crush_cooldown;
            }
        }

        if (CanStartGravityPressure())
        {
            _gravityTimer -= delta;
            if (_gravityTimer <= 0.0f)
            {
                StartGravity();
                _gravityTimer = gravity_cooldown;
            }
        }

        if (_gravityActive)
        {
            _gravityRemaining -= delta;
            ApplyGravityToPlayer(delta);
            if (_gravityRemaining <= 0.0f)
            {
                StopGravity();
            }
        }
    }

    private void PerformPhase3CameraDetach(float delta)
    {
        TickSpreadBullets(delta, phase3_shoot_interval, phase3_projectile_speed);
        _phase3StateTimer -= delta;

        if (_phase3MotionState == Phase3MotionState.Fleeing)
        {
            GlobalPosition += _phase3FleeDirection * phase3_flee_speed * delta;
            _phase3FleeDirection = _phase3FleeDirection.Rotated(delta * 0.35f).Normalized();
            if (_phase3StateTimer <= 0.0f)
            {
                StartPhase3Still();
            }
        }
        else
        {
            play_still_glow_vfx();
            if (_phase3StateTimer <= 0.0f)
            {
                StartPhase3Fleeing();
            }
        }
    }

    private void TickSpreadBullets(float delta, float interval, float speed)
    {
        _shootTimer -= delta;
        if (_shootTimer > 0.0f)
        {
            return;
        }

        FireSpreadBullets(speed);
        _shootTimer = interval;
    }

    private void FireSpreadBullets(float speed)
    {
        var direction = GetDirectionToPlayer(projectile_lead_seconds);
        if (direction == Vector2.Zero)
        {
            direction = Vector2.Left;
        }

        for (var i = -1; i <= 1; i++)
        {
            var spread = Mathf.DegToRad(projectile_spread_degrees * i * 0.5f);
            SpawnProjectile(direction.Rotated(spread), speed);
        }
    }

    private void SpawnProjectile(Vector2 direction, float speed)
    {
        var projectile = projectile_scene?.Instantiate();
        if (projectile == null)
        {
            return;
        }

        var parent = GetParent() ?? GetTree()?.CurrentScene;
        if (parent == null)
        {
            projectile.QueueFree();
            return;
        }

        var dir = direction == Vector2.Zero ? Vector2.Left : direction.Normalized();
        parent.AddChild(projectile);
        if (projectile is Node2D node2D)
        {
            node2D.GlobalPosition = GlobalPosition + dir * projectile_spawn_offset;
        }
        if (projectile.HasMethod("set_phase"))
        {
            projectile.Call("set_phase", GetProjectilePhaseIndex());
        }
        if (projectile.HasMethod("set_motion"))
        {
            projectile.Call("set_motion", dir, speed);
        }
    }

    private void TickLaserAttack(float delta, float interval)
    {
        _laserTimer -= delta;
        if (_laserTimer > 0.0f)
        {
            return;
        }

        BeginLaserSweep();
        _laserTimer = interval;
    }

    private void BeginLaserSweep()
    {
        if (_bossLaser == null)
        {
            return;
        }

        var centerDirection = GetDirectionToPlayer(0.0f);
        if (centerDirection == Vector2.Zero)
        {
            centerDirection = Vector2.Left;
        }

        _laserSweepActive = true;
        _laserSweepTimer = laser_sweep_seconds;
        _laserSweepStartAngle = centerDirection.Angle() - Mathf.DegToRad(laser_sweep_arc_degrees) * 0.5f;
        _bossLaser.set_source(GlobalPosition, centerDirection);
        _bossLaser.set_active(true);
        AudioCues.Play(AudioCue.BossLaser);
    }

    private void TickLaserSweep(float delta)
    {
        if (!_laserSweepActive || _bossLaser == null)
        {
            return;
        }

        _laserSweepTimer -= delta;
        var progress = 1.0f - Mathf.Clamp(_laserSweepTimer / Math.Max(laser_sweep_seconds, 0.001f), 0.0f, 1.0f);
        var angle = _laserSweepStartAngle + Mathf.DegToRad(laser_sweep_arc_degrees) * progress;
        _bossLaser.set_source(GlobalPosition, Vector2.Right.Rotated(angle));
        _bossLaser.set_active(true);
        if (_laserSweepTimer <= 0.0f)
        {
            StopLaserSweep();
        }
    }

    private void StopLaserSweep()
    {
        _laserSweepActive = false;
        _bossLaser?.set_active(false);
    }

    private void PerformWindowCrush()
    {
        ClearWindowCrush();
        var manager = ResolveWindowBoundsManager();
        _windowCrushToken = manager?.apply_timed_edges(window_crush_edges, window_crush_hold_seconds) ?? 0;
        _windowCrushHoldRemaining = (float)Math.Max(window_crush_hold_seconds, 0.0f);
        play_window_crush_vfx();
        AudioCues.Play(AudioCue.WindowResize);
    }

    private void TickWindowCrushHold(float delta)
    {
        if (_windowCrushHoldRemaining <= 0.0f)
        {
            return;
        }

        _windowCrushHoldRemaining = Math.Max(_windowCrushHoldRemaining - delta, 0.0f);
        // Keep the token after the local hold timer expires. WindowBoundsManager's own
        // timer removes the effect idempotently, and ClearWindowCrush can still cancel
        // the edge effect during phase changes/defeat/counter windows.
    }

    private bool CanStartGravityPressure() => !_gravityActive && _windowCrushHoldRemaining <= 0.0f;

    private void ClearWindowCrush()
    {
        if (_windowCrushToken != 0)
        {
            ResolveWindowBoundsManager()?.end_timed_edges(_windowCrushToken);
        }

        _windowCrushToken = 0;
        _windowCrushHoldRemaining = 0.0f;
    }

    private void StartGravity()
    {
        _gravityActive = true;
        _gravityRemaining = gravity_duration;
        play_gravity_vfx();
        AudioCues.StartLoop(AudioCue.SqueezePressureLoop, "final_boss_gravity_pressure", "", 0.12f);
    }

    private void StopGravity()
    {
        _gravityActive = false;
        AudioCues.StopLoop("final_boss_gravity_pressure", 0.12f);
        UpdateVisualState(IsVisibleToMainViewport());
    }

    private void ApplyGravityToPlayer(float delta)
    {
        var player = GetTree()?.GetFirstNodeInGroup("player") as Node2D;
        if (player == null)
        {
            return;
        }

        var direction = (GlobalPosition - player.GlobalPosition).Normalized();
        if (direction == Vector2.Zero)
        {
            return;
        }

        if (player is PlayerComponent playerComponent)
        {
            playerComponent.apply_external_force(direction * gravity_strength * delta);
        }
        else if (player.HasMethod("apply_external_force"))
        {
            player.Call("apply_external_force", direction * gravity_strength * delta);
        }
    }

    private void TeleportToNextPoint()
    {
        if (_spawnPoints.Count <= 1)
        {
            return;
        }

        var offset = _rng.RandiRange(1, _spawnPoints.Count - 1);
        _currentPointIndex = (_currentPointIndex + offset) % _spawnPoints.Count;
        play_teleport_vfx();
        MoveToCurrentSpawnPoint();
    }

    private void MoveToCurrentSpawnPoint()
    {
        if (_spawnPoints.Count == 0)
        {
            return;
        }

        _currentPointIndex = Mathf.Clamp(_currentPointIndex, 0, _spawnPoints.Count - 1);
        GlobalPosition = _spawnPoints[_currentPointIndex].GlobalPosition;
    }

    private void ResolveSpawnPoints()
    {
        _spawnPoints.Clear();
        var path = spawn_points_path.ToString();
        var root = string.IsNullOrEmpty(path)
            ? GetNodeOrNull<Node>("../SpawnPoints")
            : GetNodeOrNull<Node>(spawn_points_path);
        if (root == null)
        {
            return;
        }

        foreach (var child in root.GetChildren())
        {
            if (child is Marker2D marker)
            {
                _spawnPoints.Add(marker);
            }
        }
    }

    private Vector2 GetDirectionToPlayer(float leadSeconds)
    {
        var player = GetTree()?.GetFirstNodeInGroup("player") as Node2D;
        if (player == null)
        {
            return Vector2.Zero;
        }

        var target = player.GlobalPosition;
        if (leadSeconds > 0.0f && player is CharacterBody2D body)
        {
            target += body.Velocity * leadSeconds;
        }
        return (target - GlobalPosition).Normalized();
    }

    private bool IsVisibleToMainViewport()
    {
        if (_visibilityStateOverride >= 0)
        {
            return _visibilityStateOverride == VisibilityStatePartial || _visibilityStateOverride == VisibilityStateFull;
        }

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
        var cap = GetPhaseHealthCap();
        if (current_health >= cap)
        {
            _offscreenRegenAccumulator = 0.0f;
            current_health = Math.Min(current_health, cap);
            return;
        }

        _offscreenRegenAccumulator += offscreen_regen_per_second * delta;
        var regen = Mathf.FloorToInt(_offscreenRegenAccumulator);
        if (regen <= 0)
        {
            return;
        }

        _offscreenRegenAccumulator -= regen;
        current_health = Math.Min(cap, current_health + regen);
        EmitSignal(SignalName.health_changed, current_health, max_health);
    }

    private int GetPhaseHealthCap()
    {
        var ratio = _phase switch
        {
            Phase3CameraDetach => Phase3HealthRatio,
            Phase2WindowTug => Phase2HealthRatio,
            _ => 1.0f,
        };
        return Mathf.CeilToInt(max_health * ratio);
    }

    private void UpdatePhaseFromHealth()
    {
        var ratio = current_health / (float)Math.Max(max_health, 1);
        if (ratio <= Phase3HealthRatio && _phase != Phase3CameraDetach)
        {
            ChangePhase(Phase3CameraDetach);
        }
        else if (ratio <= Phase2HealthRatio && _phase == Phase1Tracking)
        {
            ChangePhase(Phase2WindowTug);
        }
    }

    private void ChangePhase(string nextPhase)
    {
        if (_phase == nextPhase)
        {
            return;
        }

        _phase = nextPhase;
        _shootTimer = 0.35f;
        _laserTimer = 1.25f;
        _hurtAccumulator = 0.0f;
        ClearWindowCrush();
        StopGravity();

        if (nextPhase == Phase2WindowTug)
        {
            _windowCrushTimer = 3.0f;
            _gravityTimer = 5.0f;
        }
        else if (nextPhase == Phase3CameraDetach)
        {
            StopLaserSweep();
            trigger_phase3_camera_detach();
            StartPhase3Fleeing();
        }

        AudioCues.Play(nextPhase == Phase3CameraDetach ? AudioCue.Phase3Flash : AudioCue.BossPreAttack);
        EmitSignal(SignalName.phase_changed, _phase);
    }

    public void trigger_phase3_camera_detach()
    {
        var stage4 = GetTree()?.GetFirstNodeInGroup("stage4");
        if (stage4 != null && stage4.HasMethod("trigger_phase3_camera_detach"))
        {
            stage4.Call("trigger_phase3_camera_detach");
        }
    }

    private void StartPhase3Fleeing()
    {
        _phase3MotionState = Phase3MotionState.Fleeing;
        _phase3StateTimer = phase3_flee_seconds;
        _phase3FleeDirection = new Vector2(_rng.RandfRange(-1.0f, 1.0f), _rng.RandfRange(-1.0f, 1.0f)).Normalized();
        if (_phase3FleeDirection == Vector2.Zero)
        {
            _phase3FleeDirection = Vector2.Right;
        }
        stop_still_glow_vfx();
    }

    private void StartPhase3Still()
    {
        _phase3MotionState = Phase3MotionState.Still;
        _phase3StateTimer = phase3_still_seconds;
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        play_still_glow_vfx();
    }

    public void play_teleport_vfx()
    {
        AudioCues.Play(AudioCue.EyePlatformTeleport);
        var tween = CreateTween();
        tween.TweenProperty(this, "scale", Vector2.One * 0.82f, 0.06).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.In);
        tween.TweenProperty(this, "scale", Vector2.One, 0.12).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
    }

    public void play_window_crush_vfx()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("PulseWindowVignette"))
        {
            game.Call("PulseWindowVignette", 0.7, 0.35);
        }
    }

    public void play_gravity_vfx()
    {
        if (_outerRing != null)
        {
            _outerRing.Color = new Color(0.9f, 0.04f, 0.18f, 0.96f);
        }
    }

    public void play_still_glow_vfx()
    {
        if (_core == null)
        {
            return;
        }

        var pulse = 0.75f + 0.25f * Mathf.Sin(Time.GetTicksMsec() * 0.001f * Mathf.Tau * 4.0f);
        _core.Color = new Color(1.0f, 0.34f + 0.28f * pulse, 0.08f, 0.96f);
    }

    public void stop_still_glow_vfx()
    {
        UpdateVisualState(IsVisibleToMainViewport());
    }

    private int GetProjectilePhaseIndex()
    {
        return _phase switch
        {
            Phase2WindowTug => 2,
            Phase3CameraDetach => 3,
            _ => 1,
        };
    }

    private void ResetPhase1Timers()
    {
        _shootTimer = 0.2f;
        _laserTimer = 1.4f;
        _windowCrushTimer = 3.0f;
        _gravityTimer = 5.0f;
    }

    private void UpdateVisualState(bool visible)
    {
        var phaseDarken = _phase == Phase3CameraDetach ? 0.55f : 1.0f;
        if (_outerRing != null)
        {
            _outerRing.Color = visible
                ? new Color(1.0f, 0.16f, 0.04f, 0.92f)
                : new Color(0.18f * phaseDarken, 0.08f * phaseDarken, 0.12f * phaseDarken, 0.45f);
        }
        if (_core != null && _phase3MotionState != Phase3MotionState.Still)
        {
            _core.Color = _phase == Phase3CameraDetach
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
        StopLaserSweep();
        StopGravity();
        ClearWindowCrush();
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
