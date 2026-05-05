using Godot;

[GlobalClass]
public partial class Stage2Phase3ChaseCoordinator : Node2D
{
    [Signal] public delegate void chase_startedEventHandler();
    [Signal] public delegate void chase_finishedEventHandler();

    [Export] public NodePath horizontal_chase_start_path = new("HorizontalChaseStart");
    [Export] public NodePath player_chase_start_path = new("PlayerChaseStart");
    [Export] public NodePath boss_chase_start_path = new("BossChaseStart");
    [Export] public NodePath spawner_path = new("Phase3ChasePlatformSpawner");
    [Export] public NodePath return_portal_path = new("Phase3ReturnPortal");
    [Export] public NodePath flash_rect_path = new("FlashLayer/FlashRect");
    [Export] public StringName horizontal_chase_start_group = new("phase3_horizontal_chase_start");
    [Export] public StringName player_chase_start_group = new("phase3_player_chase_start");
    [Export] public StringName boss_chase_start_group = new("phase3_boss_chase_start");
    [Export] public StringName phase3_return_point_group = new("phase3_return_point");
    [Export] public float camera_pause_cooldown_seconds = 3.0f;
    [Export(PropertyHint.Range, "0,2,0.01,suffix:s")] public double flash_before_teleport_seconds = 0.3;

    private Node2D? _activeBoss;

    public async void begin_chase(Node2D player, Node2D boss, Node camera)
    {
        _activeBoss = boss;
        set_return_portal_enabled(false);
        PlayFlash();
        if (flash_before_teleport_seconds > 0.0)
        {
            await ToSignal(GetTree().CreateTimer(flash_before_teleport_seconds), SceneTreeTimer.SignalName.Timeout);
        }

        TeleportToMarker(player, player_chase_start_path, player_chase_start_group);
        TeleportToMarker(boss, boss_chase_start_path, boss_chase_start_group);
        ConfigureBossHorizontalChase(boss, true);
        ActivateSpawner(true);
        SetCameraFollowTarget(camera, boss);
        SetCameraPauseCooldown(camera_pause_cooldown_seconds);
        EmitSignal(SignalName.chase_started);
    }

    public void finish_chase(Node2D player, Node camera)
    {
        ActivateSpawner(false);
        if (player != null)
        {
            SetCameraFollowTarget(camera, player);
        }

        SetCameraPauseCooldown(0.0f);
        ConfigureBossHorizontalChase(_activeBoss ?? GetTree()?.GetFirstNodeInGroup("boss") as Node2D, false);
        _activeBoss = null;
        set_return_portal_enabled(true);
        EmitSignal(SignalName.chase_finished);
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
        return ResolveMarker<Node2D>(horizontal_chase_start_path, horizontal_chase_start_group)?.GlobalPosition ?? GlobalPosition;
    }

    public Vector2 get_player_chase_start_position()
    {
        return ResolveMarker<Node2D>(player_chase_start_path, player_chase_start_group)?.GlobalPosition ?? GlobalPosition;
    }

    public Vector2 get_boss_chase_start_position()
    {
        return ResolveMarker<Node2D>(boss_chase_start_path, boss_chase_start_group)?.GlobalPosition ?? GlobalPosition;
    }

    public Vector2 get_phase3_respawn_position(Node2D player)
    {
        var spawner = ResolveNodePath<Node>(spawner_path);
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

    private void ActivateSpawner(bool active)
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
    }

    private void TeleportToMarker(Node2D node, NodePath markerPath, StringName markerGroup)
    {
        if (node == null)
        {
            return;
        }

        var marker = ResolveMarker<Node2D>(markerPath, markerGroup);
        if (marker != null)
        {
            node.GlobalPosition = marker.GlobalPosition;
        }
    }

    private static void ConfigureBossHorizontalChase(Node2D? boss, bool enabled)
    {
        if (boss != null && boss.HasMethod("set_phase3_horizontal_chase_enabled"))
        {
            boss.Call("set_phase3_horizontal_chase_enabled", enabled);
        }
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
        flash.Modulate = new Color(flash.Modulate.R, flash.Modulate.G, flash.Modulate.B, 0.0f);
        var tween = CreateTween();
        tween.TweenProperty(flash, "modulate:a", 0.82f, 0.06f);
        tween.TweenProperty(flash, "modulate:a", 0.0f, 0.22f);
        tween.Finished += () =>
        {
            if (GodotObject.IsInstanceValid(flash))
            {
                flash.Visible = false;
            }
        };
    }

    private T? ResolveNodePath<T>(NodePath path) where T : Node
    {
        if (path.IsEmpty)
        {
            return null;
        }

        return GetNodeOrNull<T>(path);
    }

    private T? ResolveMarker<T>(NodePath path, StringName groupName) where T : Node
    {
        if (!groupName.IsEmpty)
        {
            var tree = GetTree();
            if (tree != null)
            {
                foreach (var node in tree.GetNodesInGroup(groupName))
                {
                    if (node is T typed)
                    {
                        return typed;
                    }
                }
            }
        }

        return ResolveNodePath<T>(path);
    }
}
