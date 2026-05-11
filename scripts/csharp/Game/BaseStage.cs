using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class BaseStage : Node2D
{
    [Signal]
    public delegate void door_travel_requestedEventHandler(int nextStageId, StringName targetDoorId);

    [Signal]
    public delegate void dialogue_requestedEventHandler(Resource dialogueResource, string title);

    [Signal]
    public delegate void dialogue_finishedEventHandler(string title);

    [Export]
    public Array<Node> doors = new();

    [Export]
    public Resource? dialogue_resource;

    public PlayerComponent? player;
    public Camera2D? camera;

    public virtual void enter()
    {
        enter(new StringName(""), false);
    }

    public virtual void enter(StringName spawnDoorId)
    {
        enter(spawnDoorId, false);
    }

    public virtual void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        _connect_doors();
        PlacePlayerForEntry(spawnDoorId, restoreSavedPosition);
    }

    public void snap_camera_to_player()
    {
        _ = SnapCameraToPlayerAsync();
    }

    public async Task SnapCameraToPlayerAsync()
    {
        if (player == null || camera == null)
        {
            return;
        }

        SnapCameraToPlayerNow();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        SnapCameraToPlayerNow();

        if (!SnapPhantomCameraToPlayer())
        {
            camera.GlobalPosition = player.GlobalPosition;
        }

        camera.ResetPhysicsInterpolation();
    }

    private void SnapCameraToPlayerNow()
    {
        if (player == null || camera == null)
        {
            return;
        }

        camera.Enabled = true;
        camera.MakeCurrent();
        if (!SnapPhantomCameraToPlayer())
        {
            camera.GlobalPosition = player.GlobalPosition;
        }

        camera.ResetPhysicsInterpolation();
    }

    private bool SnapPhantomCameraToPlayer()
    {
        if (player == null || camera == null)
        {
            return false;
        }

        var phantomCamera = FindPhantomCamera2D();
        if (phantomCamera == null)
        {
            return false;
        }

        phantomCamera.Set("snap_to_pixel", true);
        if (phantomCamera.HasMethod("set_priority"))
        {
            phantomCamera.Call("set_priority", 10);
        }
        if (phantomCamera.HasMethod("set_follow_target"))
        {
            phantomCamera.Call("set_follow_target", player);
        }

        if (phantomCamera.HasMethod("teleport_position"))
        {
            phantomCamera.Call("teleport_position");
        }

        var host = camera.GetNodeOrNull<Node>("PhantomCameraHost");
        if (host == null || !host.HasMethod("force_snap_to_active_pcam"))
        {
            return false;
        }

        if (host.HasMethod("_check_pcam_priority"))
        {
            host.Call("_check_pcam_priority", phantomCamera);
        }
        host.Call("force_snap_to_active_pcam");
        return true;
    }

    public virtual void exit()
    {
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
        QueueFree();
    }

    public void lode_progress()
    {
        if (player != null)
        {
            player.GlobalPosition = GdAccess.GetPlayerSavedPosition();
        }
    }

    public Vector2 get_spawn_position(StringName doorId)
    {
        var door = get_door(doorId);
        if (door == null)
        {
            GD.PushWarning($"BaseStage: door_id '{doorId}' not found in {SceneFilePath}");
            return GdAccess.GetPlayerSavedPosition();
        }

        return door.HasMethod("get_spawn_position")
            ? door.Call("get_spawn_position").AsVector2()
            : GdAccess.GetPlayerSavedPosition();
    }

    public Node? get_door(StringName doorId)
    {
        foreach (var door in doors)
        {
            if (door != null && door.HasMethod("get_door_id") && door.Call("get_door_id").AsStringName() == doorId)
            {
                return door;
            }
        }

        return null;
    }

    private void PlacePlayerForEntry(StringName spawnDoorId, bool restoreSavedPosition)
    {
        if (restoreSavedPosition)
        {
            lode_progress();
            return;
        }

        if (spawnDoorId.IsEmpty)
        {
            GD.PushWarning("BaseStage: entered without a door id; falling back to saved player position.");
            lode_progress();
            return;
        }

        if (player == null)
        {
            return;
        }

        player.GlobalPosition = get_spawn_position(spawnDoorId);
        PlaySpawnDoorCloseAnimation(spawnDoorId);
    }

    private void PlaySpawnDoorCloseAnimation(StringName spawnDoorId)
    {
        var spawnDoor = get_door(spawnDoorId);
        if (spawnDoor != null && spawnDoor.HasMethod("play_close_animation"))
        {
            spawnDoor.Call("play_close_animation");
        }
    }

    private Node? FindPhantomCamera2D()
    {
        return FindChild("PhantomCamera2D", true, false) as Node;
    }

    private void _connect_doors()
    {
        foreach (var door in doors)
        {
            if (door == null || !door.HasSignal("door_activated"))
            {
                continue;
            }

            var callable = Callable.From<StringName, int, StringName>(_on_door_activated);
            if (!door.IsConnected("door_activated", callable))
            {
                door.Connect("door_activated", callable);
            }
        }
    }

    private void _on_door_activated(StringName sourceDoorId, int nextStageId, StringName targetDoorId)
    {
        EmitSignal(SignalName.door_travel_requested, nextStageId, targetDoorId);
    }
}
