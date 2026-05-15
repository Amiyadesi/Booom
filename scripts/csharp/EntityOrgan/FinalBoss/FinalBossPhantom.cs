using System;
using Godot;

[GlobalClass]
public partial class FinalBossPhantom : Node2D
{
    private const string Phase1Tracking = "phase1_tracking";
    private const string Phase2WindowTug = "phase2_window_tug";
    private const string Phase3CameraDetach = "phase3_camera_detach";
    private const int VisibilityStatePartial = 1;
    private const int VisibilityStateFull = 2;

    public event Action<FinalBossPhantom>? PhantomDiedEvent;
    public event Action<Node2D>? ProjectileSpawned;

    [Export] public PackedScene? projectile_scene;
    [Export] public float projectile_spawn_offset = 76.0f;
    [Export] public float projectile_spread_degrees = 30.0f;
    [Export] public float laser_seconds = 1.2f;
    [Export] public float seen_kill_seconds = 1.0f;
    [Export] public float phase3_main_window_visual_scale = 1.55f;

    private string _phase = Phase1Tracking;
    private bool _dead;
    private float _seenTimer;
    private float _laserRemaining;
    private Vector2 _laserDirection = Vector2.Left;
    private Node? _mainViewportVisibility;
    private Polygon2D? _outerRing;
    private Polygon2D? _core;
    private LaserBeam2D? _laser;

    public override void _Ready()
    {
        _mainViewportVisibility = GetNodeOrNull<Node>("%MainViewportVisibility");
        _outerRing = GetNodeOrNull<Polygon2D>("Body/Visuals/OuterRing");
        _core = GetNodeOrNull<Polygon2D>("Body/Visuals/Core");
        _laser = GetNodeOrNull<LaserBeam2D>("BossLaserBeam");
        if (_laser != null)
        {
            _laser.team = LaserBeam2D.BOSS_TEAM;
            _laser.beam_color = new Color(1.0f, 0.18f, 0.04f, 0.78f);
            _laser.set_active(false);
        }
        ApplyVisual(false);
    }

    public override void _PhysicsProcess(double delta)
    {
        if (_dead)
        {
            return;
        }

        TickVisibilityDeath((float)delta);
        TickLaser((float)delta);
    }

    public void spawn_at(Vector2 globalPosition, string phase)
    {
        GlobalPosition = globalPosition;
        set_phase(phase);
        Visible = true;
        _dead = false;
        _seenTimer = 0.0f;
        _laserRemaining = 0.0f;
        Scale = phase == Phase3CameraDetach ? Vector2.One * Mathf.Max(phase3_main_window_visual_scale, 0.1f) : Vector2.One;
        ApplyVisual(IsVisibleToMainViewport());
        AudioCues.Play(AudioCue.BossPreAttack);
    }

    public void set_phase(string phase)
    {
        _phase = string.IsNullOrEmpty(phase) ? Phase1Tracking : phase;
        ApplyVisual(IsVisibleToMainViewport());
    }

    public void fire_spread_at_player(float speed)
    {
        if (_dead)
        {
            return;
        }

        var dir = GetDirectionToPlayer(0.08f);
        if (dir == Vector2.Zero)
        {
            dir = Vector2.Left;
        }

        for (var i = -1; i <= 1; i++)
        {
            var spread = Mathf.DegToRad(projectile_spread_degrees * i * 0.5f);
            SpawnProjectile(dir.Rotated(spread), speed);
        }
    }

    public void fire_laser_at_player(float seconds)
    {
        if (_dead || _laser == null)
        {
            return;
        }

        _laserDirection = GetDirectionToPlayer(0.0f);
        if (_laserDirection == Vector2.Zero)
        {
            _laserDirection = Vector2.Left;
        }
        _laserRemaining = Math.Max(seconds, 0.05f);
        _laser.set_source(GlobalPosition, _laserDirection);
        _laser.set_active(true);
    }

    public bool receive_hit(Area2D? hitbox)
    {
        if (_dead || !IsPlayerAttack(hitbox))
        {
            return false;
        }

        kill(withFeedback: true);
        return true;
    }

    public void kill(bool withFeedback)
    {
        if (_dead)
        {
            return;
        }

        _dead = true;
        _laser?.set_active(false);
        PhantomDiedEvent?.Invoke(this);
        if (!withFeedback || !IsInsideTree())
        {
            QueueFree();
            return;
        }

        AudioCues.Play(AudioCue.Phase3Flash);
        var tween = CreateTween();
        tween.TweenProperty(this, "scale", Scale * 1.12f, 0.08);
        tween.TweenProperty(this, "scale", Vector2.Zero, 0.16).SetTrans(Tween.TransitionType.Back).SetEase(Tween.EaseType.In);
        tween.Finished += QueueFree;
    }

    public bool is_laser_active() => _laserRemaining > 0.0f && _laser?.is_active() == true;
    public Vector2 get_laser_start() => _laser?.get_segment_start() ?? GlobalPosition;
    public Vector2 get_laser_end() => _laser?.get_segment_end() ?? GlobalPosition;

    private Vector2 GetDirectionToPlayer(float leadSeconds)
    {
        if (_phase == Phase3CameraDetach)
        {
            var windowManager = GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
            var gameWindow = windowManager?.get_window_by_id(WindowManager.GAME_WINDOW_ID);
            if (gameWindow != null)
            {
                var rootPosition = windowManager?.GetWindow().Position ?? Vector2I.Zero;
                var windowTarget = new Vector2(
                    gameWindow.Position.X - rootPosition.X + gameWindow.Size.X * 0.5f,
                    gameWindow.Position.Y - rootPosition.Y + gameWindow.Size.Y * 0.5f);
                return (windowTarget - GlobalPosition).Normalized();
            }
        }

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

    private void TickVisibilityDeath(float delta)
    {
        var visible = IsVisibleToMainViewport();
        ApplyVisual(visible);
        if (!visible)
        {
            _seenTimer = 0.0f;
            return;
        }

        if (_phase == Phase1Tracking)
        {
            kill(withFeedback: true);
            return;
        }

        _seenTimer += delta;
        if (_seenTimer >= Math.Max(seen_kill_seconds, 0.05f))
        {
            kill(withFeedback: true);
        }
    }

    private void TickLaser(float delta)
    {
        if (_laserRemaining <= 0.0f || _laser == null)
        {
            return;
        }

        _laserRemaining = Math.Max(_laserRemaining - delta, 0.0f);
        _laser.set_source(GlobalPosition, _laserDirection);
        _laser.set_active(true);
        if (_laserRemaining <= 0.0f)
        {
            _laser.set_active(false);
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
            ProjectileSpawned?.Invoke(node2D);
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

    private int GetProjectilePhaseIndex()
    {
        return _phase switch
        {
            Phase2WindowTug => 2,
            Phase3CameraDetach => 3,
            _ => 1,
        };
    }

    private bool IsVisibleToMainViewport()
    {
        var state = _mainViewportVisibility?.HasMethod("get_visibility_state") == true
            ? _mainViewportVisibility.Call("get_visibility_state").AsInt32()
            : 0;
        return state == VisibilityStatePartial || state == VisibilityStateFull;
    }

    private static bool IsPlayerAttack(Area2D? hitbox)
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

    private void ApplyVisual(bool visible)
    {
        if (_outerRing != null)
        {
            _outerRing.Color = visible
                ? new Color(1.0f, 0.26f, 0.04f, 0.62f)
                : new Color(0.24f, 0.06f, 0.10f, 0.34f);
        }
        if (_core != null)
        {
            _core.Color = visible
                ? new Color(0.95f, 0.18f, 0.04f, 0.72f)
                : new Color(0.08f, 0.60f, 0.76f, 0.30f);
        }
    }
}
