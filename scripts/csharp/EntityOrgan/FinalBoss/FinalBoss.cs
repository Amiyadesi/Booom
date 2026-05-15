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
    [Export] public int phase1_required_observations = 7;
    [Export] public float phase1_seen_confirm_seconds = 0.18f;

    [ExportGroup("Phase 2")]
    [Export] public float phase2_projectile_speed = 260.0f;
    [Export] public float phase2_shoot_interval = 1.65f;
    [Export] public float phase2_roam_speed = 145.0f;
    [Export] public float phase2_roam_margin = 96.0f;
    [Export] public float phase2_view_avoid_margin = 128.0f;
    [Export] public float phase2_view_flee_boost_seconds = 1.15f;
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
    [Export] public float phase3_lock_seconds = 3.5f;
    [Export] public float phase3_fling_restore_seconds = 1.2f;
    [Export] public float phase3_min_window_size = 180.0f;
    [Export] public float phase3_boss_radius = 64.0f;
    [Export] public int phase3_max_player_deaths = 5;
    [Export] public float phase3_superlaser_windup = 1.5f;
    [Export] public float phase3_lock_shoot_interval = 0.8f;
    [Export] public float phase3_contained_speed_multiplier = 0.42f;
    [Export] public float phase3_roam_margin = 128.0f;
    [Export] public float phase3_main_window_visual_scale = 1.55f;
    [Export] public float phase3_projectile_visual_scale = 1.45f;
    [Export] public float phase3_laser_width_multiplier = 1.65f;
    [Export] public int phase3_window_hit_shrink_pixels = 28;
    [Export] public float phase3_window_hit_cooldown_seconds = 0.12f;
    [Export(PropertyHint.Range, "4,64,1")] public int phase3_laser_hit_samples = 24;
    [Export] public float phase3_mouse_projectile_click_radius = 42.0f;
    [Export] public float phase3_mouse_defense_observation_cost_per_second = 0.16f;
    [Export] public float phase3_mouse_defense_line_width = 5.0f;

    [ExportGroup("Attacks")]
    [Export] public float projectile_spawn_offset = 76.0f;
    [Export] public float projectile_spread_degrees = 30.0f;
    [Export] public float projectile_lead_seconds = 0.12f;
    [Export] public float laser_sweep_seconds = 1.2f;
    [Export] public float laser_sweep_arc_degrees = 78.0f;

    [ExportGroup("Phantom")]
    [Export] public PackedScene? phantom_scene;
    [Export] public float phantom_summon_chance = 0.28f;
    [Export] public float phantom_cooldown_seconds = 5.0f;
    [Export] public float phantom_seen_kill_seconds = 1.0f;

    public int current_health;

    private readonly List<Marker2D> _spawnPoints = new();
    private readonly List<Node2D> _phase3Projectiles = new();
    private readonly RandomNumberGenerator _rng = new();

    private string _phase = Phase1Tracking;
    private bool _defeated;
    private int _visibilityStateOverride = -1;
    private int _currentPointIndex;
    private int _phase1ObservationCount;
    private float _phase1SeenTimer;
    private bool _phase1SeenArmed = true;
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
    private Vector2 _phase2RoamDirection = Vector2.Zero;
    private float _phase2FleeBoostRemaining;
    private Vector2 _phase3FleeDirection = Vector2.Right;
    private Phase3MotionState _phase3MotionState = Phase3MotionState.Fleeing;
    private float _phase3StateTimer;
    private float _phase3LockTimer;
    private bool _phase3WindowFlung;
    private float _phase3FlingRestoreTimer;
    private int _phase3DeathCount;
    private bool _phase3FailureTriggered;
    private float _phase3LockShootTimer;
    private bool _phase3BossContained;
    private Vector2 _phase3BossScreenPosition;
    private bool _phase3ScreenPositionInitialized;
    private Rect2I _phase3WindowBaseRect;
    private bool _phase3WindowBaseRectCaptured;
    private Node? _phase3OriginalParent;
    private int _phase3OriginalChildIndex = -1;
    private int _phase3OriginalZIndex;
    private bool _phase3OriginalTopLevel;
    private Node2D? _phase3MainWindowLayer;
    private bool _phase3BossInMainWindow;
    private Vector2 _phase3OriginalScale = Vector2.One;
    private float _phase3OriginalLaserWidth = -1.0f;
    private bool _phase3LaserWidthScaled;
    private float _phase3WindowHitCooldown;
    private Vector2 _laserSweepDirection = Vector2.Left;
    private Node? _mainViewportVisibility;
    private Polygon2D? _outerRing;
    private Polygon2D? _core;
    private ShaderMaterial? _coreShaderMaterial;
    private float _coreShaderBaseSpeed = 0.005f;
    private Tween? _coreGlitchTween;
    private LaserBeam2D? _bossLaser;
    private FinalBossPhantom? _activePhantom;
    private float _phantomCooldownRemaining;
    private Line2D? _mouseDefenseLine;
    private bool _mouseDefenseActive;
    private Vector2 _mouseDefensePosition;
    private bool _mouseDefensePowered;
    private bool _rootOverlayInteractive;

    public override void _Ready()
    {
        _rng.Randomize();
        current_health = max_health;
        _mainViewportVisibility = GetNodeOrNull<Node>("%MainViewportVisibility");
        _outerRing = GetNodeOrNull<Polygon2D>("Body/Visuals/OuterRing");
        _core = GetNodeOrNull<Polygon2D>("Body/Visuals/Core");
        PrepareCoreShaderMaterial();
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
        if (phantom_scene == null)
        {
            phantom_scene = GD.Load<PackedScene>("res://scenes/EntityOrgan/FinalBoss/final_boss_phantom.tscn");
        }

        ResolveSpawnPoints();
        MoveToCurrentSpawnPoint();
        ResetPhase1Timers();
        SetProcessInput(true);
        EmitSignal(SignalName.health_changed, current_health, max_health);
        EmitSignal(SignalName.phase_changed, _phase);
    }

    public override void _PhysicsProcess(double delta)
    {
        TickBoss((float)delta);
    }

    public override void _Input(InputEvent @event)
    {
        if (_phase != Phase3CameraDetach || _phase3FailureTriggered)
        {
            return;
        }

        if (@event is InputEventMouseMotion motion)
        {
            _mouseDefensePosition = motion.Position;
            return;
        }

        if (@event is not InputEventMouseButton button || button.ButtonIndex != MouseButton.Left)
        {
            return;
        }

        _mouseDefensePosition = button.Position;
        _mouseDefenseActive = button.Pressed;
        if (button.Pressed)
        {
            DestroyPhase3ProjectileNearMouse(_mouseDefensePosition);
        }
    }

    public override void _ExitTree()
    {
        SetRootOverlayInteractive(false);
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

    private void PrepareCoreShaderMaterial()
    {
        if (_core?.Material is not ShaderMaterial sourceMaterial)
        {
            return;
        }

        _coreShaderMaterial = sourceMaterial.Duplicate(true) as ShaderMaterial;
        if (_coreShaderMaterial == null)
        {
            return;
        }

        _coreShaderMaterial.ResourceLocalToScene = true;
        _core.Material = _coreShaderMaterial;
        var speed = _coreShaderMaterial.GetShaderParameter("speed");
        if (speed.VariantType != Variant.Type.Nil)
        {
            _coreShaderBaseSpeed = (float)speed.AsDouble();
        }
    }

    private void PulseCoreGlitchSpeed()
    {
        if (_coreShaderMaterial == null)
        {
            return;
        }

        _coreGlitchTween?.Kill();
        SetCoreShaderSpeed(_coreShaderBaseSpeed * 4.0f);
        _coreGlitchTween = CreateTween();
        _coreGlitchTween.TweenMethod(Callable.From<float>(SetCoreShaderSpeed), _coreShaderBaseSpeed * 4.0f, _coreShaderBaseSpeed, 0.38)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
    }

    private void SetCoreShaderSpeed(float speed)
    {
        _coreShaderMaterial?.SetShaderParameter("speed", speed);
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
        if (_defeated || _phase == Phase3CameraDetach || !IsPlayerAttack(hitbox))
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
        TickPhantom(delta);
        if (_phase == Phase3CameraDetach)
        {
            TickLaserSweep(delta);
            PerformPhase3CameraDetach(delta);
            UpdateVisualState(_phase3BossContained);
            return;
        }

        if (_phase == Phase1Tracking)
        {
            _offscreenRegenAccumulator = 0.0f;
        }
        else if (visible)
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
        TickPhase1Observation(delta, visible);
    }

    private void TickPhase1Observation(float delta, bool visible)
    {
        if (!visible)
        {
            _phase1SeenTimer = 0.0f;
            if (!_phase1SeenArmed)
            {
                _phase1SeenArmed = true;
            }
            return;
        }

        if (!_phase1SeenArmed)
        {
            return;
        }

        _phase1SeenTimer += delta;
        if (_phase1SeenTimer < Math.Max(phase1_seen_confirm_seconds, 0.0f))
        {
            return;
        }

        _phase1SeenArmed = false;
        _phase1SeenTimer = 0.0f;
        ApplyPhase1ObservationDamage();
        if (_phase == Phase1Tracking)
        {
            TeleportToNextPoint();
        }
    }

    private void PerformPhase2WindowTug(float delta)
    {
        HandlePhase2ViewAvoidance(delta);
        var fleeMultiplier = _phase2FleeBoostRemaining > 0.0f ? 1.75f : 1.0f;
        TickRoamMovement(delta, phase2_roam_speed, phase2_roam_margin, fleeMultiplier, ref _phase2RoamDirection);
        _phase2FleeBoostRemaining = Math.Max(_phase2FleeBoostRemaining - delta, 0.0f);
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
            ApplyGravityToPlayer(delta);
        }
    }

    private void HandlePhase2ViewAvoidance(float delta)
    {
        var viewRect = ResolveMainViewportWorldRect();
        if (viewRect.Size == Vector2.Zero)
        {
            return;
        }

        if (!viewRect.Grow(Mathf.Max(phase2_view_avoid_margin, 0.0f)).HasPoint(GlobalPosition))
        {
            return;
        }

        var away = (GlobalPosition - viewRect.GetCenter()).Normalized();
        _phase2RoamDirection = away == Vector2.Zero ? RandomDirection() : away;
        _phase2FleeBoostRemaining = Math.Max(_phase2FleeBoostRemaining, phase2_view_flee_boost_seconds);

        if (_windowCrushHoldRemaining <= 0.0f && !_gravityActive && _windowCrushTimer <= 1.0f)
        {
            PerformWindowCrush();
            _windowCrushTimer = window_crush_cooldown;
            return;
        }

        if (CanStartGravityPressure() && _gravityTimer <= 1.0f)
        {
            StartGravity();
            _gravityTimer = gravity_cooldown;
        }
    }

    private void PerformPhase3CameraDetach(float delta)
    {
        if (_phase3FailureTriggered)
        {
            return;
        }

        InitializePhase3ScreenPosition();
        var subWindowRect = GetPhase3SubWindowScreenRect();
        var bossScreenPosition = GetBossScreenPosition();
        _phase3BossContained = subWindowRect.Size != Vector2I.Zero
            && IsCircleFullyInsideRect(bossScreenPosition, Phase3EffectiveBossRadius(), subWindowRect);

        if (_phase3WindowFlung)
        {
            StopGravity();
            _phase3LockTimer = 0.0f;
            TickSpreadBullets(delta, phase3_shoot_interval, phase3_projectile_speed);
        }
        else if (_phase3BossContained)
        {
            StopGravity();
            _phase3LockTimer += delta;
            ApplyPassiveDamage(delta);
            TickPhase3LockAttack(delta);
            if (_phase3LockTimer >= phase3_lock_seconds)
            {
                TriggerWindowFling();
            }
        }
        else
        {
            _phase3LockTimer = 0.0f;
            TickPhase3GravityPressure(delta);
            TickSpreadBullets(delta, phase3_shoot_interval, phase3_projectile_speed);
            TickLaserAttack(delta, phase1_laser_interval * 0.72f);
        }

        TickPhase3MouseDefense(delta);
        TickPhase3WindowAttackHits(delta);
        TickPhase3FlingRestore(delta);
        CheckPhase3FailureConditions();
        var speedMultiplier = _phase3BossContained ? phase3_contained_speed_multiplier : 1.0f;
        TickPhase3ScreenRoam(delta, speedMultiplier);
        ApplyPhase3ScreenPositionToNode();
    }

    private void TickPhase3LockAttack(float delta)
    {
        _phase3LockShootTimer -= delta;
        if (_phase3LockShootTimer > 0.0f)
        {
            return;
        }

        FireSpreadBullets(phase3_projectile_speed * 0.72f);
        _phase3LockShootTimer = Math.Max(phase3_lock_shoot_interval, 0.1f);
    }

    private void TickRoamMovement(float delta, float speed, float margin, float speedMultiplier, ref Vector2 direction)
    {
        if (speed <= 0.0f)
        {
            return;
        }

        if (direction == Vector2.Zero)
        {
            direction = RandomDirection();
        }

        var bounds = ResolveRoamBounds(margin);
        var nextPosition = GlobalPosition + direction.Normalized() * speed * speedMultiplier * delta;
        var bounced = false;
        if (nextPosition.X < bounds.Position.X || nextPosition.X > bounds.End.X)
        {
            direction.X *= -1.0f;
            bounced = true;
        }
        if (nextPosition.Y < bounds.Position.Y || nextPosition.Y > bounds.End.Y)
        {
            direction.Y *= -1.0f;
            bounced = true;
        }

        if (bounced)
        {
            direction = direction.Rotated(_rng.RandfRange(-0.35f, 0.35f)).Normalized();
            nextPosition = new Vector2(
                Mathf.Clamp(nextPosition.X, bounds.Position.X, bounds.End.X),
                Mathf.Clamp(nextPosition.Y, bounds.Position.Y, bounds.End.Y));
        }
        else
        {
            direction = direction.Rotated(delta * 0.18f).Normalized();
        }

        GlobalPosition = nextPosition;
    }

    private Rect2 ResolveRoamBounds(float margin)
    {
        if (_spawnPoints.Count == 0)
        {
            return new Rect2(new Vector2(120.0f, 120.0f), new Vector2(1040.0f, 480.0f));
        }

        var min = _spawnPoints[0].GlobalPosition;
        var max = min;
        foreach (var point in _spawnPoints)
        {
            var position = point.GlobalPosition;
            min = new Vector2(Mathf.Min(min.X, position.X), Mathf.Min(min.Y, position.Y));
            max = new Vector2(Mathf.Max(max.X, position.X), Mathf.Max(max.Y, position.Y));
        }

        var grow = Mathf.Max(margin, 0.0f);
        return new Rect2(min - Vector2.One * grow, (max - min) + Vector2.One * grow * 2.0f);
    }

    private Vector2 RandomDirection()
    {
        var direction = new Vector2(_rng.RandfRange(-1.0f, 1.0f), _rng.RandfRange(-1.0f, 1.0f));
        return direction == Vector2.Zero ? Vector2.Right : direction.Normalized();
    }

    private void TickPhase3ScreenRoam(float delta, float speedMultiplier)
    {
        if (phase3_flee_speed <= 0.0f)
        {
            return;
        }

        if (_phase3FleeDirection == Vector2.Zero)
        {
            _phase3FleeDirection = RandomDirection();
        }

        var screenRect = ResolveScreenRect();
        var margin = Mathf.Max(phase3_roam_margin, Phase3EffectiveBossRadius());
        var (min, max) = ResolveInsetScreenBounds(screenRect, margin);
        var nextPosition = _phase3BossScreenPosition + _phase3FleeDirection.Normalized() * phase3_flee_speed * speedMultiplier * delta;
        var bounced = false;
        if (nextPosition.X < min.X || nextPosition.X > max.X)
        {
            _phase3FleeDirection.X *= -1.0f;
            bounced = true;
        }
        if (nextPosition.Y < min.Y || nextPosition.Y > max.Y)
        {
            _phase3FleeDirection.Y *= -1.0f;
            bounced = true;
        }

        if (bounced)
        {
            _phase3FleeDirection = _phase3FleeDirection.Rotated(_rng.RandfRange(-0.35f, 0.35f)).Normalized();
        }
        else
        {
            _phase3FleeDirection = _phase3FleeDirection.Rotated(delta * 0.16f).Normalized();
        }

        _phase3BossScreenPosition = new Vector2(
            Mathf.Clamp(nextPosition.X, min.X, max.X),
            Mathf.Clamp(nextPosition.Y, min.Y, max.Y));
    }

    private static (Vector2 Min, Vector2 Max) ResolveInsetScreenBounds(Rect2I rect, float requestedMargin)
    {
        var position = new Vector2(rect.Position.X, rect.Position.Y);
        var size = new Vector2(Mathf.Max(rect.Size.X, 0), Mathf.Max(rect.Size.Y, 0));
        var margin = Mathf.Max(requestedMargin, 0.0f);
        var insetX = Mathf.Min(margin, Mathf.Max(size.X * 0.5f - 1.0f, 0.0f));
        var insetY = Mathf.Min(margin, Mathf.Max(size.Y * 0.5f - 1.0f, 0.0f));
        var min = position + new Vector2(insetX, insetY);
        var max = position + size - new Vector2(insetX, insetY);

        if (min.X > max.X)
        {
            min.X = max.X = position.X + size.X * 0.5f;
        }
        if (min.Y > max.Y)
        {
            min.Y = max.Y = position.Y + size.Y * 0.5f;
        }

        return (min, max);
    }

    private float Phase3EffectiveBossRadius()
    {
        return Math.Max(phase3_boss_radius, 1.0f) * Mathf.Max(phase3_main_window_visual_scale, 0.1f);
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
        var direction = ResolveAttackDirection(projectile_lead_seconds);
        if (direction == Vector2.Zero)
        {
            direction = Vector2.Left;
        }

        for (var i = -1; i <= 1; i++)
        {
            var spread = Mathf.DegToRad(projectile_spread_degrees * i * 0.5f);
            SpawnProjectile(direction.Rotated(spread), speed);
        }
        _activePhantom?.fire_spread_at_player(speed);
        TrySummonPhantom();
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
        if (_phase == Phase3CameraDetach && projectile is Node2D phase3Projectile)
        {
            phase3Projectile.Scale *= Mathf.Max(phase3_projectile_visual_scale, 0.1f);
            _phase3Projectiles.Add(phase3Projectile);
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

        var centerDirection = ResolveAttackDirection(0.0f);
        if (centerDirection == Vector2.Zero)
        {
            centerDirection = Vector2.Left;
        }

        _laserSweepActive = true;
        _laserSweepTimer = laser_sweep_seconds;
        _laserSweepDirection = centerDirection;
        _bossLaser.set_source(GlobalPosition, centerDirection);
        _bossLaser.set_active(true);
        _activePhantom?.fire_laser_at_player(laser_sweep_seconds);
        TrySummonPhantom();
        AudioCues.Play(AudioCue.BossLaser);
    }

    private void TickLaserSweep(float delta)
    {
        if (!_laserSweepActive || _bossLaser == null)
        {
            return;
        }

        _bossLaser.set_source(GlobalPosition, _laserSweepDirection);
        _bossLaser.set_active(true);
        _laserSweepTimer -= delta;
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
        if (_gravityActive)
        {
            return;
        }

        _gravityActive = true;
        _gravityRemaining = gravity_duration;
        SetGameCameraPausedForBoss(true);
        play_gravity_vfx();
        AudioCues.StartLoop(AudioCue.SqueezePressureLoop, "final_boss_gravity_pressure", "", 0.12f);
    }

    private void StopGravity()
    {
        if (!_gravityActive)
        {
            return;
        }

        _gravityActive = false;
        SetGameCameraPausedForBoss(false);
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

        var direction = (ResolveGravitySourceWorldPosition() - player.GlobalPosition).Normalized();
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

    private Vector2 ResolveGravitySourceWorldPosition()
    {
        if (_phase == Phase3CameraDetach && _phase3ScreenPositionInitialized)
        {
            var gameWindow = ResolveWindowManager()?.get_window_by_id(window_id) ?? GetWindow();
            var viewport = GetViewport();
            if (gameWindow != null && viewport != null)
            {
                var windowPosition = new Vector2(gameWindow.Position.X, gameWindow.Position.Y);
                return viewport.CanvasTransform.AffineInverse() * (_phase3BossScreenPosition - windowPosition);
            }
        }

        return GlobalPosition;
    }

    private void TickPhase3GravityPressure(float delta)
    {
        StartGravity();
        if (_gravityActive)
        {
            ApplyGravityToPlayer(delta);
        }
    }

    private void SetGameCameraPausedForBoss(bool paused)
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("force_camera_pause"))
        {
            game.Call("force_camera_pause", paused);
        }
        if (!paused && game != null && game.HasMethod("set_camera_pause_cooldown_seconds"))
        {
            game.Call("set_camera_pause_cooldown_seconds", 0.0);
        }
    }

    private Rect2I GetPhase3SubWindowScreenRect()
    {
        var subWindow = ResolveWindowManager()?.get_window_by_id(window_id);
        return subWindow == null
            ? new Rect2I()
            : new Rect2I(subWindow.Position, subWindow.Size);
    }

    private Rect2I ResolvePhase3SubWindowTargetRect()
    {
        var rect = ResolveWindowBoundsManager()?.get_target_rect() ?? new Rect2I();
        return rect.Size == Vector2I.Zero ? GetPhase3SubWindowScreenRect() : rect;
    }

    private Vector2 GetBossScreenPosition()
    {
        if (_phase == Phase3CameraDetach && _phase3ScreenPositionInitialized)
        {
            return _phase3BossScreenPosition;
        }

        return GetBossScreenPositionFromWorld();
    }

    private Vector2 GetBossScreenPositionFromWorld()
    {
        var window = GetWindow();
        var viewport = GetViewport();
        var canvasPosition = viewport != null
            ? viewport.CanvasTransform * GlobalPosition
            : GlobalPosition;
        var windowPosition = window != null
            ? new Vector2(window.Position.X, window.Position.Y)
            : Vector2.Zero;
        return windowPosition + canvasPosition;
    }

    private void InitializePhase3ScreenPosition()
    {
        if (_phase3ScreenPositionInitialized)
        {
            return;
        }

        CapturePhase3WindowBaseRectIfNeeded();
        _phase3BossScreenPosition = GetBossScreenPositionFromWorld();
        _phase3ScreenPositionInitialized = true;
        MoveBossToMainWindowLayer();
    }

    private void ApplyPhase3ScreenPositionToNode()
    {
        if (!_phase3ScreenPositionInitialized)
        {
            return;
        }

        if (_phase3BossInMainWindow)
        {
            GlobalPosition = ScreenToMainWindowPosition(_phase3BossScreenPosition);
            return;
        }

        var gameWindow = ResolveWindowManager()?.get_window_by_id(window_id) ?? GetWindow();
        var viewport = GetViewport();
        if (gameWindow == null || viewport == null)
        {
            return;
        }

        var windowPosition = new Vector2(gameWindow.Position.X, gameWindow.Position.Y);
        GlobalPosition = viewport.CanvasTransform.AffineInverse() * (_phase3BossScreenPosition - windowPosition);
    }

    private static bool IsCircleFullyInsideRect(Vector2 center, float radius, Rect2I rect)
    {
        return center.X - radius >= rect.Position.X
            && center.X + radius <= rect.End.X
            && center.Y - radius >= rect.Position.Y
            && center.Y + radius <= rect.End.Y;
    }

    private void TickPhase3WindowAttackHits(float delta)
    {
        _phase3WindowHitCooldown = Math.Max(_phase3WindowHitCooldown - delta, 0.0f);
        var hitRect = GetPhase3SubWindowMainWindowRect();
        if (hitRect.Size == Vector2.Zero)
        {
            CleanupPhase3ProjectileList();
            return;
        }

        TickPhase3ProjectileWindowHits(hitRect);
        TickPhase3LaserWindowHit(hitRect);
    }

    private void TickPhase3ProjectileWindowHits(Rect2 hitRect)
    {
        for (var i = _phase3Projectiles.Count - 1; i >= 0; i--)
        {
            var projectile = _phase3Projectiles[i];
            if (!GodotObject.IsInstanceValid(projectile) || projectile.IsQueuedForDeletion())
            {
                _phase3Projectiles.RemoveAt(i);
                continue;
            }

            if (!hitRect.HasPoint(projectile.GlobalPosition))
            {
                continue;
            }

            DamagePhase3SubWindow(phase3_window_hit_shrink_pixels);
            DestroyPhase3Projectile(projectile);
            _phase3Projectiles.RemoveAt(i);
        }
    }

    private void TickPhase3LaserWindowHit(Rect2 hitRect)
    {
        if (_laserSweepActive && _bossLaser != null)
        {
            var direction = _laserSweepDirection == Vector2.Zero ? Vector2.Left : _laserSweepDirection.Normalized();
            var screenRect = ResolveScreenRect();
            var length = Mathf.Max(screenRect.Size.X, screenRect.Size.Y) * 1.8f;
            var end = GlobalPosition + direction * length;
            if (SegmentIntersectsRect(GlobalPosition, end, hitRect)
                && !IsPhase3LaserBlockedByMouse(GlobalPosition, end))
            {
                DamagePhase3SubWindow(phase3_window_hit_shrink_pixels);
            }
        }

        if (_activePhantom == null || !_activePhantom.is_laser_active())
        {
            return;
        }

        var phantomStart = _activePhantom.get_laser_start();
        var phantomEnd = _activePhantom.get_laser_end();
        if (SegmentIntersectsRect(phantomStart, phantomEnd, hitRect)
            && !IsPhase3LaserBlockedByMouse(phantomStart, phantomEnd))
        {
            DamagePhase3SubWindow(phase3_window_hit_shrink_pixels);
        }
    }

    private bool DamagePhase3SubWindow(int pixels)
    {
        if (_phase != Phase3CameraDetach || _phase3WindowHitCooldown > 0.0f)
        {
            return false;
        }

        AdjustSubWindowEdges(-Math.Abs(pixels), 0.07);
        _phase3WindowHitCooldown = Math.Max(phase3_window_hit_cooldown_seconds, 0.02f);
        play_window_crush_vfx();
        AudioCues.Play(AudioCue.WindowResize);
        return true;
    }

    private Rect2 GetPhase3SubWindowMainWindowRect()
    {
        var screenRect = ResolvePhase3SubWindowTargetRect();
        if (screenRect.Size == Vector2I.Zero)
        {
            return new Rect2();
        }

        return new Rect2(
            ScreenToMainWindowPosition(new Vector2(screenRect.Position.X, screenRect.Position.Y)),
            new Vector2(screenRect.Size.X, screenRect.Size.Y));
    }

    private bool SegmentIntersectsRect(Vector2 start, Vector2 end, Rect2 rect)
    {
        if (rect.HasPoint(start) || rect.HasPoint(end))
        {
            return true;
        }

        var samples = Math.Max(phase3_laser_hit_samples, 4);
        for (var i = 1; i < samples; i++)
        {
            var t = i / (float)samples;
            if (rect.HasPoint(start.Lerp(end, t)))
            {
                return true;
            }
        }

        return false;
    }

    private static bool SegmentsIntersect(Vector2 a, Vector2 b, Vector2 c, Vector2 d)
    {
        var denominator = Cross(b - a, d - c);
        if (Mathf.IsZeroApprox(denominator))
        {
            return false;
        }

        var t = Cross(c - a, d - c) / denominator;
        var u = Cross(c - a, b - a) / denominator;
        return t >= 0.0f && t <= 1.0f && u >= 0.0f && u <= 1.0f;
    }

    private static float Cross(Vector2 a, Vector2 b)
    {
        return a.X * b.Y - a.Y * b.X;
    }

    private void DestroyPhase3Projectile(Node projectile)
    {
        if (!GodotObject.IsInstanceValid(projectile))
        {
            return;
        }

        if (projectile.HasMethod("_destroy"))
        {
            projectile.Call("_destroy", true);
            return;
        }

        projectile.QueueFree();
    }

    private void CleanupPhase3ProjectileList()
    {
        for (var i = _phase3Projectiles.Count - 1; i >= 0; i--)
        {
            var projectile = _phase3Projectiles[i];
            if (!GodotObject.IsInstanceValid(projectile) || projectile.IsQueuedForDeletion())
            {
                _phase3Projectiles.RemoveAt(i);
            }
        }
    }

    private void ClearPhase3Projectiles()
    {
        foreach (var projectile in _phase3Projectiles)
        {
            if (GodotObject.IsInstanceValid(projectile) && !projectile.IsQueuedForDeletion())
            {
                projectile.QueueFree();
            }
        }

        _phase3Projectiles.Clear();
    }

    private void TickPhase3MouseDefense(float delta)
    {
        var line = ResolveMouseDefenseLine();
        if (line == null)
        {
            return;
        }

        if (_phase != Phase3CameraDetach || _phase3FailureTriggered || !_mouseDefenseActive)
        {
            _mouseDefensePowered = false;
            line.Visible = false;
            return;
        }

        var player = ResolvePlayerComponent();
        var cost = Math.Max(phase3_mouse_defense_observation_cost_per_second, 0.0f) * delta;
        if (player != null && cost > 0.0f && !player.spend_observation(cost))
        {
            _mouseDefenseActive = false;
            _mouseDefensePowered = false;
            line.Visible = false;
            return;
        }

        var center = GetPhase3SubWindowMainWindowRect().GetCenter();
        _mouseDefensePowered = true;
        line.Visible = true;
        line.ClearPoints();
        line.AddPoint(_mouseDefensePosition);
        line.AddPoint(center);
    }

    private Line2D? ResolveMouseDefenseLine()
    {
        if (_mouseDefenseLine != null && GodotObject.IsInstanceValid(_mouseDefenseLine))
        {
            return _mouseDefenseLine;
        }

        var layer = ResolveOrCreatePhase3MainWindowLayer();
        if (layer == null)
        {
            return null;
        }

        _mouseDefenseLine = new Line2D
        {
            Name = "MouseDefenseLine",
            Width = Mathf.Max(phase3_mouse_defense_line_width, 1.0f),
            DefaultColor = new Color(0.25f, 0.95f, 1.0f, 0.74f),
            ZIndex = 1300,
            Visible = false,
        };
        layer.AddChild(_mouseDefenseLine);
        return _mouseDefenseLine;
    }

    private bool IsPhase3LaserBlockedByMouse(Vector2 start, Vector2 end)
    {
        if (!_mouseDefenseActive || !_mouseDefensePowered || _phase != Phase3CameraDetach)
        {
            return false;
        }

        var center = GetPhase3SubWindowMainWindowRect().GetCenter();
        return SegmentsIntersect(start, end, _mouseDefensePosition, center);
    }

    private void DestroyPhase3ProjectileNearMouse(Vector2 mousePosition)
    {
        var radiusSquared = Mathf.Pow(Mathf.Max(phase3_mouse_projectile_click_radius, 1.0f), 2.0f);
        for (var i = _phase3Projectiles.Count - 1; i >= 0; i--)
        {
            var projectile = _phase3Projectiles[i];
            if (!GodotObject.IsInstanceValid(projectile) || projectile.IsQueuedForDeletion())
            {
                _phase3Projectiles.RemoveAt(i);
                continue;
            }

            if (projectile.GlobalPosition.DistanceSquaredTo(mousePosition) > radiusSquared)
            {
                continue;
            }

            DestroyPhase3Projectile(projectile);
            _phase3Projectiles.RemoveAt(i);
            AudioCues.Play(AudioCue.Phase3Flash);
        }
    }

    private void AdjustSubWindowEdges(int edgeDelta, double duration)
    {
        if (edgeDelta == 0)
        {
            return;
        }

        CapturePhase3WindowBaseRectIfNeeded();
        ResolveWindowBoundsManager()?.adjust_base_window_by_edges(new GodotDictionary
        {
            ["left"] = edgeDelta,
            ["top"] = edgeDelta,
            ["right"] = edgeDelta,
            ["bottom"] = edgeDelta,
        }, duration);
    }

    private void TickPhase3FlingRestore(float delta)
    {
        if (!_phase3WindowFlung)
        {
            return;
        }

        _phase3FlingRestoreTimer -= delta;
        if (_phase3FlingRestoreTimer <= 0.0f)
        {
            _phase3WindowFlung = false;
            _phase3BossContained = false;
        }
    }

    private void TriggerWindowFling()
    {
        _phase3LockTimer = 0.0f;
        _phase3WindowFlung = true;
        _phase3FlingRestoreTimer = Math.Max(phase3_fling_restore_seconds, 0.1f);
        CapturePhase3WindowBaseRectIfNeeded();

        var subWindowRect = ResolvePhase3SubWindowTargetRect();
        if (subWindowRect.Size == Vector2I.Zero)
        {
            return;
        }

        var bossScreenPosition = GetBossScreenPosition();
        var screenRect = ResolveScreenRect();
        var margin = 24;
        var candidates = new[]
        {
            screenRect.Position + new Vector2I(margin, margin),
            new Vector2I(screenRect.End.X - subWindowRect.Size.X - margin, screenRect.Position.Y + margin),
            new Vector2I(screenRect.Position.X + margin, screenRect.End.Y - subWindowRect.Size.Y - margin),
            screenRect.End - subWindowRect.Size - new Vector2I(margin, margin),
        };

        var bestPosition = candidates[0];
        var bestDistance = -1.0f;
        foreach (var candidate in candidates)
        {
            var center = new Vector2(candidate.X + subWindowRect.Size.X * 0.5f, candidate.Y + subWindowRect.Size.Y * 0.5f);
            var distance = center.DistanceSquaredTo(bossScreenPosition);
            if (distance <= bestDistance)
            {
                continue;
            }

            bestDistance = distance;
            bestPosition = candidate;
        }

        var manager = ResolveWindowBoundsManager();
        if (manager == null)
        {
            return;
        }

        manager.move_base_window_to_position(bestPosition, 0.55);
        AudioCues.Play(AudioCue.Phase3Flash);
        play_window_crush_vfx();
    }

    private void CheckPhase3FailureConditions()
    {
        if (_phase3FailureTriggered || _phase != Phase3CameraDetach)
        {
            return;
        }

        var subWindowRect = ResolvePhase3SubWindowTargetRect();
        if (subWindowRect.Size != Vector2I.Zero
            && (subWindowRect.Size.X <= phase3_min_window_size || subWindowRect.Size.Y <= phase3_min_window_size))
        {
            TriggerPhase3Failure();
        }
    }

    public void notify_phase3_player_death()
    {
        if (_phase != Phase3CameraDetach || _phase3FailureTriggered)
        {
            return;
        }

        _phase3DeathCount++;
        if (_phase3DeathCount >= Math.Max(phase3_max_player_deaths, 1))
        {
            TriggerPhase3Failure();
        }
    }

    private async void TriggerPhase3Failure()
    {
        if (_phase3FailureTriggered)
        {
            return;
        }

        _phase3FailureTriggered = true;
        StopLaserSweep();
        ClearWindowCrush();
        StopGravity();
        ClearPhase3Projectiles();
        AudioCues.Play(AudioCue.BossLaser);
        play_window_crush_vfx();
        RestorePhase3WindowBase(0.35);

        if (IsInsideTree())
        {
            await ToSignal(GetTree().CreateTimer(Math.Max(phase3_superlaser_windup, 0.0f)), SceneTreeTimer.SignalName.Timeout);
        }

        var stage4 = GetTree()?.GetFirstNodeInGroup("stage4");
        if (stage4 != null && stage4.HasMethod("reset_final_boss_for_retry"))
        {
            stage4.Call("reset_final_boss_for_retry");
        }
        else
        {
            reset_for_retry();
        }
    }

    private static Rect2I ResolveScreenRect()
    {
        var screenIndex = DisplayServer.WindowGetCurrentScreen();
        return new Rect2I(DisplayServer.ScreenGetPosition(screenIndex), DisplayServer.ScreenGetSize(screenIndex));
    }

    private PlayerComponent? ResolvePlayerComponent()
    {
        return GetTree()?.GetFirstNodeInGroup("player") as PlayerComponent;
    }

    private void CapturePhase3WindowBaseRectIfNeeded()
    {
        if (_phase3WindowBaseRectCaptured)
        {
            return;
        }

        var manager = ResolveWindowBoundsManager();
        var rect = manager?.get_target_rect() ?? GetPhase3SubWindowScreenRect();
        if (rect.Size == Vector2I.Zero)
        {
            return;
        }

        _phase3WindowBaseRect = rect;
        _phase3WindowBaseRectCaptured = true;
    }

    private void RestorePhase3WindowBase(double duration)
    {
        var manager = ResolveWindowBoundsManager();
        if (manager == null)
        {
            return;
        }

        if (_phase3WindowBaseRectCaptured && _phase3WindowBaseRect.Size != Vector2I.Zero)
        {
            manager.set_base_window_rect(_phase3WindowBaseRect, duration);
            return;
        }

        manager.restore_base_window(duration);
    }

    private void MoveBossToMainWindowLayer()
    {
        if (_phase3BossInMainWindow)
        {
            return;
        }

        var layer = ResolveOrCreatePhase3MainWindowLayer();
        if (layer == null)
        {
            return;
        }

        _phase3OriginalParent = GetParent();
        _phase3OriginalChildIndex = GetIndex();
        _phase3OriginalZIndex = ZIndex;
        _phase3OriginalTopLevel = TopLevel;
        _phase3OriginalScale = Scale;
        Reparent(layer, false);
        _phase3BossInMainWindow = true;
        TopLevel = false;
        ZIndex = 1200;
        Scale = _phase3OriginalScale * Mathf.Max(phase3_main_window_visual_scale, 0.1f);
        SetPhase3LaserWidthScaled(true);
        GlobalPosition = ScreenToMainWindowPosition(_phase3BossScreenPosition);
        SetRootOverlayInteractive(true);
    }

    private void ReturnBossToStageWindowLayer()
    {
        if (!_phase3BossInMainWindow)
        {
            return;
        }

        var originalParent = _phase3OriginalParent;
        if (originalParent != null && GodotObject.IsInstanceValid(originalParent))
        {
            Reparent(originalParent, false);
            if (_phase3OriginalChildIndex >= 0 && _phase3OriginalChildIndex < originalParent.GetChildCount())
            {
                originalParent.MoveChild(this, _phase3OriginalChildIndex);
            }

            ApplyScreenPositionToStageWindow();
        }

        _phase3BossInMainWindow = false;
        ZIndex = _phase3OriginalZIndex;
        TopLevel = _phase3OriginalTopLevel;
        Scale = _phase3OriginalScale;
        SetPhase3LaserWidthScaled(false);
        _phase3OriginalParent = null;
        _phase3OriginalChildIndex = -1;
        SetRootOverlayInteractive(false);
    }

    private void SetRootOverlayInteractive(bool interactive)
    {
        if (_rootOverlayInteractive == interactive)
        {
            return;
        }

        var windowManager = ResolveWindowManager();
        if (windowManager != null && windowManager.HasMethod("set_root_overlay_click_through"))
        {
            windowManager.Call("set_root_overlay_click_through", !interactive);
            _rootOverlayInteractive = interactive;
        }
    }

    private void SetPhase3LaserWidthScaled(bool scaled)
    {
        var line = _bossLaser?.GetNodeOrNull<Line2D>("Line2D");
        if (line == null)
        {
            return;
        }

        if (scaled)
        {
            if (_phase3LaserWidthScaled)
            {
                return;
            }

            _phase3OriginalLaserWidth = line.Width;
            line.Width = _phase3OriginalLaserWidth * Mathf.Max(phase3_laser_width_multiplier, 0.1f);
            _phase3LaserWidthScaled = true;
            return;
        }

        if (!_phase3LaserWidthScaled)
        {
            return;
        }

        if (_phase3OriginalLaserWidth > 0.0f)
        {
            line.Width = _phase3OriginalLaserWidth;
        }
        _phase3LaserWidthScaled = false;
        _phase3OriginalLaserWidth = -1.0f;
    }

    private Node2D? ResolveOrCreatePhase3MainWindowLayer()
    {
        if (_phase3MainWindowLayer != null && GodotObject.IsInstanceValid(_phase3MainWindowLayer))
        {
            return _phase3MainWindowLayer;
        }

        var windowManager = ResolveWindowManager();
        if (windowManager == null)
        {
            return null;
        }

        _phase3MainWindowLayer = windowManager.GetNodeOrNull<Node2D>("Phase3FinalBossLayer");
        if (_phase3MainWindowLayer != null)
        {
            return _phase3MainWindowLayer;
        }

        _phase3MainWindowLayer = new Node2D
        {
            Name = "Phase3FinalBossLayer",
            TopLevel = true,
            ZIndex = 1200,
        };
        windowManager.AddChild(_phase3MainWindowLayer);
        return _phase3MainWindowLayer;
    }

    private Vector2 ScreenToMainWindowPosition(Vector2 screenPosition)
    {
        var rootPosition = ResolveWindowManager()?.GetWindow().Position ?? Vector2I.Zero;
        return screenPosition - new Vector2(rootPosition.X, rootPosition.Y);
    }

    private void ApplyScreenPositionToStageWindow()
    {
        var gameWindow = ResolveWindowManager()?.get_window_by_id(window_id) ?? GetWindow();
        var viewport = GetViewport();
        if (!_phase3ScreenPositionInitialized || gameWindow == null || viewport == null)
        {
            return;
        }

        var windowPosition = new Vector2(gameWindow.Position.X, gameWindow.Position.Y);
        GlobalPosition = viewport.CanvasTransform.AffineInverse() * (_phase3BossScreenPosition - windowPosition);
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

    private Vector2 ResolveAttackDirection(float leadSeconds)
    {
        if (_phase == Phase3CameraDetach && !_phase3BossContained)
        {
            var target = GetPhase3SubWindowMainWindowRect().GetCenter();
            if (target != Vector2.Zero)
            {
                return (target - GlobalPosition).Normalized();
            }
        }

        if (_phase == Phase2WindowTug && !IsVisibleToMainViewport())
        {
            var viewRect = ResolveMainViewportWorldRect();
            if (viewRect.Size != Vector2.Zero)
            {
                return (viewRect.GetCenter() - GlobalPosition).Normalized();
            }
        }

        return GetDirectionToPlayer(leadSeconds);
    }

    private Vector2 WorldToMainWindowPosition(Vector2 worldPosition)
    {
        var gameWindow = ResolveWindowManager()?.get_window_by_id(window_id) ?? GetWindow();
        var viewport = GetViewport();
        var canvasPosition = viewport != null ? viewport.CanvasTransform * worldPosition : worldPosition;
        var windowPosition = gameWindow != null ? new Vector2(gameWindow.Position.X, gameWindow.Position.Y) : Vector2.Zero;
        return ScreenToMainWindowPosition(windowPosition + canvasPosition);
    }

    private void ApplyPhase1ObservationDamage()
    {
        if (_phase != Phase1Tracking)
        {
            return;
        }

        var required = Math.Max(phase1_required_observations, 1);
        _phase1ObservationCount = Math.Min(_phase1ObservationCount + 1, required);
        var phase2Cap = Mathf.CeilToInt(max_health * Phase2HealthRatio);
        var totalDamage = max_health - phase2Cap;
        var targetHealth = _phase1ObservationCount >= required
            ? phase2Cap
            : max_health - Mathf.RoundToInt(totalDamage * (_phase1ObservationCount / (float)required));
        current_health = Math.Min(current_health, Math.Max(targetHealth, phase2Cap));
        _visibleDamageAccumulator = 0.0f;
        _offscreenRegenAccumulator = 0.0f;
        PulseCoreGlitchSpeed();
        EmitSignal(SignalName.health_changed, current_health, max_health);
        if (_phase1ObservationCount < required)
        {
            AudioCues.Play(AudioCue.BossPreAttack);
        }
        UpdatePhaseFromHealth();
    }

    private bool IsPlayerAttack(Area2D? hitbox)
    {
        if (hitbox == null)
        {
            return true;
        }

        if (hitbox is LaserBeam2D laser)
        {
            return laser.get_team() == LaserBeam2D.PLAYER_TEAM;
        }

        if (hitbox.HasMethod("get_team"))
        {
            return hitbox.Call("get_team").AsStringName() == LaserBeam2D.PLAYER_TEAM;
        }

        return true;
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

    private Rect2 ResolveMainViewportWorldRect()
    {
        var viewport = GetViewport();
        if (viewport == null)
        {
            return new Rect2();
        }

        var rect = viewport.GetVisibleRect();
        if ((rect.Size.X <= 0.0f || rect.Size.Y <= 0.0f) && GetWindow() != null)
        {
            rect = new Rect2(Vector2.Zero, GetWindow().Size);
        }
        if (rect.Size.X <= 0.0f || rect.Size.Y <= 0.0f)
        {
            return new Rect2();
        }

        var inverse = viewport.CanvasTransform.AffineInverse();
        var a = inverse * rect.Position;
        var b = inverse * rect.End;
        var min = new Vector2(Mathf.Min(a.X, b.X), Mathf.Min(a.Y, b.Y));
        var max = new Vector2(Mathf.Max(a.X, b.X), Mathf.Max(a.Y, b.Y));
        return new Rect2(min, max - min);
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
        if (_phase == Phase1Tracking)
        {
            _offscreenRegenAccumulator = 0.0f;
            return;
        }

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
        _phase1SeenTimer = 0.0f;
        _phase1SeenArmed = true;
        ClearWindowCrush();
        StopGravity();

        if (nextPhase == Phase2WindowTug)
        {
            _windowCrushTimer = 3.0f;
            _gravityTimer = 5.0f;
            _phase2RoamDirection = RandomDirection();
            _activePhantom?.set_phase(nextPhase);
        }
        else if (nextPhase == Phase3CameraDetach)
        {
            KillActivePhantom(withFeedback: false);
            StopLaserSweep();
            ResetPhase3ContainmentState(resetDeathCount: true);
            trigger_phase3_camera_detach();
            StartPhase3Fleeing();
        }
        else
        {
            _activePhantom?.set_phase(nextPhase);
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
        AudioCues.PlayEyePlatformTeleport();
        var tween = CreateTween();
        tween.TweenProperty(this, "scale", Vector2.One * 0.82f, 0.06).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.In);
        tween.TweenProperty(this, "scale", Vector2.One, 0.12).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.Out);
    }

    public void play_window_crush_vfx()
    {
        if (GetTree()?.GetFirstNodeInGroup("game") is Game game)
        {
            game.PulseWindowVignette(0.7, 0.35);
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
        _phase2RoamDirection = RandomDirection();
    }

    private void ResetPhase3ContainmentState(bool resetDeathCount)
    {
        _phase3LockTimer = 0.0f;
        _phase3WindowFlung = false;
        _phase3FlingRestoreTimer = 0.0f;
        _phase3FailureTriggered = false;
        _phase3LockShootTimer = 0.0f;
        _phase3BossContained = false;
        _phase3ScreenPositionInitialized = false;
        _phase3BossScreenPosition = Vector2.Zero;
        _phase3WindowBaseRect = new Rect2I();
        _phase3WindowBaseRectCaptured = false;
        _phase3WindowHitCooldown = 0.0f;
        _mouseDefenseActive = false;
        _mouseDefensePowered = false;
        _mouseDefenseLine?.Hide();
        ClearPhase3Projectiles();
        ReturnBossToStageWindowLayer();
        if (resetDeathCount)
        {
            _phase3DeathCount = 0;
        }
    }

    private void TickPhantom(float delta)
    {
        if (_activePhantom != null
            && (!GodotObject.IsInstanceValid(_activePhantom) || _activePhantom.IsQueuedForDeletion()))
        {
            _activePhantom = null;
            _phantomCooldownRemaining = Math.Max(_phantomCooldownRemaining, phantom_cooldown_seconds);
        }

        if (_activePhantom == null)
        {
            _phantomCooldownRemaining = Math.Max(_phantomCooldownRemaining - delta, 0.0f);
        }
    }

    private void TrySummonPhantom()
    {
        if (_defeated || _activePhantom != null || _phantomCooldownRemaining > 0.0f)
        {
            return;
        }
        if (phantom_scene == null || _rng.Randf() > Mathf.Clamp(phantom_summon_chance, 0.0f, 1.0f))
        {
            return;
        }

        var instance = phantom_scene.Instantiate();
        if (instance is not FinalBossPhantom phantom)
        {
            instance?.QueueFree();
            return;
        }

        var parent = _phase3BossInMainWindow
            ? ResolveOrCreatePhase3MainWindowLayer()
            : GetParent() ?? GetTree()?.CurrentScene;
        if (parent == null)
        {
            phantom.QueueFree();
            return;
        }

        parent.AddChild(phantom);
        phantom.projectile_scene = projectile_scene;
        phantom.projectile_spawn_offset = projectile_spawn_offset;
        phantom.projectile_spread_degrees = projectile_spread_degrees;
        phantom.laser_seconds = laser_sweep_seconds;
        phantom.seen_kill_seconds = phantom_seen_kill_seconds;
        phantom.phase3_main_window_visual_scale = phase3_main_window_visual_scale;
        phantom.PhantomDiedEvent += OnPhantomDied;
        phantom.ProjectileSpawned += OnPhantomProjectileSpawned;
        var spawnPosition = ResolvePhantomSpawnPosition();
        if (_phase3BossInMainWindow)
        {
            spawnPosition = WorldToMainWindowPosition(spawnPosition);
        }
        phantom.spawn_at(spawnPosition, _phase);
        _activePhantom = phantom;
    }

    private Vector2 ResolvePhantomSpawnPosition()
    {
        if (_spawnPoints.Count == 0)
        {
            return GlobalPosition;
        }

        if (_spawnPoints.Count == 1)
        {
            return _spawnPoints[0].GlobalPosition;
        }

        if (_phase == Phase1Tracking)
        {
            var offset = _rng.RandiRange(1, _spawnPoints.Count - 1);
            var index = (_currentPointIndex + offset) % _spawnPoints.Count;
            return _spawnPoints[index].GlobalPosition;
        }

        var currentNearest = 0;
        var bestDistance = float.MaxValue;
        for (var i = 0; i < _spawnPoints.Count; i++)
        {
            var distance = _spawnPoints[i].GlobalPosition.DistanceSquaredTo(GlobalPosition);
            if (distance < bestDistance)
            {
                bestDistance = distance;
                currentNearest = i;
            }
        }

        var candidateIndex = _rng.RandiRange(0, _spawnPoints.Count - 2);
        if (candidateIndex >= currentNearest)
        {
            candidateIndex++;
        }

        return _spawnPoints[candidateIndex].GlobalPosition;
    }

    private void OnPhantomDied(FinalBossPhantom phantom)
    {
        if (_activePhantom != phantom)
        {
            return;
        }

        phantom.PhantomDiedEvent -= OnPhantomDied;
        phantom.ProjectileSpawned -= OnPhantomProjectileSpawned;
        _activePhantom = null;
        _phantomCooldownRemaining = Math.Max(phantom_cooldown_seconds, 0.0f);
    }

    private void OnPhantomProjectileSpawned(Node2D projectile)
    {
        if (_phase != Phase3CameraDetach || projectile == null)
        {
            return;
        }

        projectile.Scale *= Mathf.Max(phase3_projectile_visual_scale, 0.1f);
        _phase3Projectiles.Add(projectile);
    }

    private void KillActivePhantom(bool withFeedback)
    {
        if (_activePhantom == null || !GodotObject.IsInstanceValid(_activePhantom))
        {
            _activePhantom = null;
            return;
        }

        _activePhantom.kill(withFeedback);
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
        KillActivePhantom(withFeedback: false);
        ClearWindowCrush();
        RestorePhase3WindowBase(0.24);
        ClearPhase3Projectiles();
        ReturnBossToStageWindowLayer();
        var stage4 = GetTree()?.GetFirstNodeInGroup("stage4");
        if (stage4 != null && stage4.HasMethod("restore_phase3_camera_detach"))
        {
            stage4.Call("restore_phase3_camera_detach");
        }

        AudioCues.Play(AudioCue.BossDeath1);
        GameEvents.EmitFinalBossDefeated();
        EmitSignal(SignalName.defeated);
    }

    public void reset_for_retry()
    {
        _defeated = false;
        _phase = Phase1Tracking;
        current_health = max_health;
        _visibilityStateOverride = -1;
        _currentPointIndex = 0;
        _phase1ObservationCount = 0;
        _phase1SeenTimer = 0.0f;
        _phase1SeenArmed = true;
        _hurtAccumulator = 0.0f;
        _visibleDamageAccumulator = 0.0f;
        _offscreenRegenAccumulator = 0.0f;
        StopLaserSweep();
        StopGravity();
        KillActivePhantom(withFeedback: false);
        _phantomCooldownRemaining = 0.0f;
        ClearWindowCrush();
        RestorePhase3WindowBase(0.24);
        ResetPhase3ContainmentState(resetDeathCount: true);
        MoveToCurrentSpawnPoint();
        ResetPhase1Timers();
        UpdateVisualState(IsVisibleToMainViewport());
        EmitSignal(SignalName.health_changed, current_health, max_health);
        EmitSignal(SignalName.phase_changed, _phase);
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

    private WindowManager? ResolveWindowManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
    }
}
