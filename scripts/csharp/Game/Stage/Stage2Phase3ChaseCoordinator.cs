using Godot;

[GlobalClass]
public partial class Stage2Phase3ChaseCoordinator : Node2D
{
    [Signal] public delegate void chase_startedEventHandler();
    [Signal] public delegate void chase_finishedEventHandler();
    [Signal] public delegate void chase_loopedEventHandler();

    [Export] public NodePath horizontal_chase_start_path = new("HorizontalChaseStart");
    [Export] public NodePath player_chase_start_path = new("PlayerChaseStart");
    [Export] public NodePath boss_chase_start_path = new("BossChaseStart");
    [Export] public NodePath spawner_path = new("Phase3ChasePlatformSpawner");
    [Export] public NodePath return_portal_path = new("Phase3ReturnPortal");
    [Export] public NodePath return_point_path = new("ReturnPoint");
    [Export] public NodePath flash_rect_path = new("FlashLayer/FlashRect");
    [Export] public float camera_pause_cooldown_seconds = 3.0f;
    [Export] public Vector2 phase3_respawn_offset_from_boss = new(-260.0f, -80.0f);
    [Export] public float edge_loop_margin_pixels = 96.0f;
    [Export] public float loop_cooldown_seconds = 0.55f;
    [Export(PropertyHint.Range, "0,2,0.01,suffix:s")] public double flash_before_teleport_seconds = 0.3;
    [Export(PropertyHint.Range, "0,2,0.01,suffix:s")] public double flash_before_loop_seconds = 0.16;

    private Node2D? _activePlayer;
    private Node2D? _activeBoss;
    private Node? _activeCamera;
    private bool _chaseActive;
    private bool _loopInFlight;
    private double _loopCooldownTimer;

    public override void _Process(double delta)
    {
        if (!_chaseActive)
        {
            return;
        }

        _loopCooldownTimer = Mathf.Max(0.0, _loopCooldownTimer - delta);
        TryLoopChaseAtViewportEdge();
    }

    public async void begin_chase(Node2D player, Node2D boss, Node camera)
    {
        _activePlayer = player;
        _activeBoss = boss;
        _activeCamera = camera;
        _chaseActive = false;
        _loopInFlight = false;
        _loopCooldownTimer = 0.0;
        set_return_portal_enabled(false);
        PlayFlash();
        if (flash_before_teleport_seconds > 0.0)
        {
            await ToSignal(GetTree().CreateTimer(flash_before_teleport_seconds), SceneTreeTimer.SignalName.Timeout);
        }

        TeleportToMarker(player, player_chase_start_path);
        TeleportToMarker(boss, boss_chase_start_path);
        ResetBodyVelocity(player);
        ConfigureBossHorizontalChase(boss, true);
        ResetPhase3Minions(boss);
        AlignSpawnerToChaseStart();
        ActivateSpawner(true, resetPool: true);
        SetCameraFollowTarget(camera, boss);
        SetCameraPauseCooldown(camera_pause_cooldown_seconds);
        _chaseActive = true;
        EmitSignal(SignalName.chase_started);
    }

    public void finish_chase(Node2D player, Node camera)
    {
        _chaseActive = false;
        _loopInFlight = false;
        ActivateSpawner(false);
        if (player != null)
        {
            SetCameraFollowTarget(camera, player);
        }

        SetCameraPauseCooldown(0.0f);
        ConfigureBossHorizontalChase(_activeBoss, false);
        _activePlayer = null;
        _activeBoss = null;
        _activeCamera = null;
        set_return_portal_enabled(true);
        EmitSignal(SignalName.chase_finished);
    }

    public void return_player_to_return_point(Node2D player, Node camera)
    {
        TeleportToMarker(player, return_point_path);
        ResetBodyVelocity(player);
        SetCameraFollowTarget(camera, player);
    }

    public void set_return_portal_enabled(bool enabled)
    {
        var portal = ResolveNodePath<Node>(return_portal_path);
        if (portal == null)
        {
            return;
        }

        if (portal.HasMethod("set_enabled"))
        {
            portal.Call("set_enabled", enabled);
            return;
        }

        if (portal is CanvasItem canvasItem)
        {
            canvasItem.Visible = enabled;
        }

        if (portal is Area2D area)
        {
            area.Monitoring = enabled;
            area.Monitorable = enabled;
        }

        portal.ProcessMode = enabled ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
    }

    public Vector2 get_horizontal_chase_start_position()
    {
        return ResolveNodePath<Node2D>(horizontal_chase_start_path)?.GlobalPosition ?? GlobalPosition;
    }

    public Vector2 get_player_chase_start_position()
    {
        return ResolveNodePath<Node2D>(player_chase_start_path)?.GlobalPosition ?? GlobalPosition;
    }

    public Vector2 get_boss_chase_start_position()
    {
        return ResolveNodePath<Node2D>(boss_chase_start_path)?.GlobalPosition ?? GlobalPosition;
    }

    public Vector2 get_phase3_respawn_position(Node2D player)
    {
        var spawner = ResolveNodePath<Node>(spawner_path);
        if (_activeBoss != null && GodotObject.IsInstanceValid(_activeBoss))
        {
            var respawn = _activeBoss.GlobalPosition + phase3_respawn_offset_from_boss;
            if (spawner != null && spawner.HasMethod("get_nearest_platform_to"))
            {
                var nearest = spawner.Call("get_nearest_platform_to", respawn).AsGodotObject() as Node2D;
                if (nearest != null)
                {
                    respawn.Y = Mathf.Min(respawn.Y, nearest.GlobalPosition.Y - 58.0f);
                }
            }

            return respawn;
        }

        var targetPosition = player?.GlobalPosition ?? get_player_chase_start_position();
        if (spawner != null && spawner.HasMethod("get_nearest_platform_to"))
        {
            var nearest = spawner.Call("get_nearest_platform_to", targetPosition).AsGodotObject() as Node2D;
            if (nearest != null)
            {
                return nearest.GlobalPosition + new Vector2(0.0f, -58.0f);
            }
        }

        return get_player_chase_start_position();
    }

    private void ActivateSpawner(bool active, bool resetPool = false)
    {
        var spawner = ResolveNodePath<Node>(spawner_path);
        if (spawner == null)
        {
            return;
        }

        var method = active ? "activate" : "deactivate";
        if (spawner.HasMethod(method))
        {
            spawner.Call(method);
        }
        if (active && resetPool && spawner.HasMethod("reset_all_platforms"))
        {
            spawner.Call("reset_all_platforms");
        }
    }

    private void TeleportToMarker(Node2D node, NodePath markerPath)
    {
        if (node == null)
        {
            return;
        }

        var marker = ResolveNodePath<Node2D>(markerPath);
        if (marker != null)
        {
            node.GlobalPosition = marker.GlobalPosition;
            node.ResetPhysicsInterpolation();
        }
    }

    private void AlignSpawnerToChaseStart()
    {
        var spawner = ResolveNodePath<Node2D>(spawner_path);
        var chaseStart = ResolveNodePath<Node2D>(horizontal_chase_start_path);
        if (spawner != null && chaseStart != null)
        {
            spawner.GlobalPosition = chaseStart.GlobalPosition;
        }
    }

    private static void ConfigureBossHorizontalChase(Node2D? boss, bool enabled)
    {
        if (boss != null && boss.HasMethod("set_phase3_horizontal_chase_enabled"))
        {
            boss.Call("set_phase3_horizontal_chase_enabled", enabled);
        }
    }

    private void TryLoopChaseAtViewportEdge()
    {
        if (_loopInFlight
            || _loopCooldownTimer > 0.0
            || _activePlayer == null
            || _activeBoss == null
            || !GodotObject.IsInstanceValid(_activePlayer)
            || !GodotObject.IsInstanceValid(_activeBoss))
        {
            return;
        }

        var worldRect = GetViewportWorldRect();
        var edgeX = worldRect.End.X - Mathf.Max(edge_loop_margin_pixels, 0.0f);
        if (_activePlayer.GlobalPosition.X < edgeX && _activeBoss.GlobalPosition.X < edgeX)
        {
            return;
        }

        LoopChaseBackToStartAsync();
    }

    private async void LoopChaseBackToStartAsync()
    {
        if (_loopInFlight)
        {
            return;
        }

        _loopInFlight = true;
        ConfigureBossHorizontalChase(_activeBoss, false);
        PlayFlash();
        if (flash_before_loop_seconds > 0.0)
        {
            await ToSignal(GetTree().CreateTimer(flash_before_loop_seconds), SceneTreeTimer.SignalName.Timeout);
        }

        ResetChaseActorsToStart();
        ConfigureBossHorizontalChase(_activeBoss, true);
        if (_activeCamera != null && _activeBoss != null && GodotObject.IsInstanceValid(_activeBoss))
        {
            SetCameraFollowTarget(_activeCamera, _activeBoss);
        }

        _loopCooldownTimer = loop_cooldown_seconds;
        _loopInFlight = false;
        EmitSignal(SignalName.chase_looped);
    }

    private void ResetChaseActorsToStart()
    {
        if (_activePlayer != null && GodotObject.IsInstanceValid(_activePlayer))
        {
            TeleportToMarker(_activePlayer, player_chase_start_path);
            ResetBodyVelocity(_activePlayer);
        }
        if (_activeBoss != null && GodotObject.IsInstanceValid(_activeBoss))
        {
            TeleportToMarker(_activeBoss, boss_chase_start_path);
            ResetPhase3Minions(_activeBoss);
        }

        AlignSpawnerToChaseStart();
        ResetSpawnerPool();
    }

    private void ResetSpawnerPool()
    {
        var spawner = ResolveNodePath<Node>(spawner_path);
        if (spawner != null && spawner.HasMethod("reset_all_platforms"))
        {
            spawner.Call("reset_all_platforms");
        }
    }

    private static void ResetPhase3Minions(Node2D? boss)
    {
        if (boss != null && GodotObject.IsInstanceValid(boss) && boss.HasMethod("reset_phase3_chase_minions"))
        {
            boss.Call("reset_phase3_chase_minions");
        }
    }

    private static void ResetBodyVelocity(Node2D? node)
    {
        if (node is CharacterBody2D body)
        {
            body.Velocity = Vector2.Zero;
            return;
        }

        if (node != null && ObjectHasProperty(node, "velocity"))
        {
            node.Set("velocity", Vector2.Zero);
        }
    }

    private Rect2 GetViewportWorldRect()
    {
        var viewport = GetViewport();
        if (viewport == null)
        {
            return new Rect2(GlobalPosition - new Vector2(640.0f, 360.0f), new Vector2(1280.0f, 720.0f));
        }

        var viewportRect = viewport.GetVisibleRect();
        var inverseCanvas = viewport.CanvasTransform.AffineInverse();
        var corners = new[]
        {
            viewportRect.Position,
            new Vector2(viewportRect.End.X, viewportRect.Position.Y),
            viewportRect.End,
            new Vector2(viewportRect.Position.X, viewportRect.End.Y),
        };
        var worldRect = new Rect2(inverseCanvas * corners[0], Vector2.Zero);
        for (var i = 1; i < corners.Length; i++)
        {
            worldRect = worldRect.Expand(inverseCanvas * corners[i]);
        }

        return worldRect.Abs();
    }

    private static void SetCameraFollowTarget(Node camera, Node2D target)
    {
        if (camera == null || target == null)
        {
            return;
        }

        if (camera.HasMethod("set_follow_target"))
        {
            camera.Call("set_follow_target", target);
            return;
        }

        foreach (var info in camera.GetPropertyList())
        {
            if (info.TryGetValue("name", out var name) && name.AsString() == "follow_target")
            {
                camera.Set("follow_target", target);
                return;
            }
        }
    }

    private void SetCameraPauseCooldown(float seconds)
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("set_camera_pause_cooldown_seconds"))
        {
            game.Call("set_camera_pause_cooldown_seconds", seconds);
        }
    }

    private void PlayFlash()
    {
        var flash = ResolveNodePath<ColorRect>(flash_rect_path);
        if (flash == null)
        {
            return;
        }

        flash.Visible = true;
        flash.Color = new Color(1.0f, 0.08f, 0.32f, 1.0f);
        flash.Modulate = new Color(flash.Modulate.R, flash.Modulate.G, flash.Modulate.B, 0.0f);
        var tween = CreateTween();
        tween.TweenProperty(flash, "modulate:a", 0.82f, 0.06f);
        tween.Parallel().TweenProperty(flash, "color", new Color(0.22f, 0.86f, 1.0f, 1.0f), 0.12f);
        tween.TweenProperty(flash, "color", new Color(0.74f, 0.14f, 1.0f, 1.0f), 0.08f);
        tween.Parallel().TweenProperty(flash, "modulate:a", 0.0f, 0.22f);
        tween.Finished += () =>
        {
            if (GodotObject.IsInstanceValid(flash))
            {
                flash.Visible = false;
            }
        };
    }

    private static bool ObjectHasProperty(GodotObject obj, string propertyName)
    {
        foreach (var info in obj.GetPropertyList())
        {
            if (info.TryGetValue("name", out var name) && name.AsString() == propertyName)
            {
                return true;
            }
        }

        return false;
    }

    private T? ResolveNodePath<T>(NodePath path) where T : Node
    {
        if (path.IsEmpty)
        {
            return null;
        }

        return GetNodeOrNull<T>(path);
    }
}
