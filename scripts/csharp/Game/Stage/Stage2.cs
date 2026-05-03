using Godot;

[GlobalClass]
public partial class Stage2 : BaseStage
{
    private Node? _phantomCamera2D;
    private Node? _bossArena;
    private Node? _laserUnlockPickup;
    private bool _triggerConnected;
    private bool _laserUnlockConnected;

    public override void _Ready()
    {
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D");
        _bossArena = GetNodeOrNull<Node>("Stage2BossArena");
        _laserUnlockPickup = GetNodeOrNull<Node>("Mechanism/LaserUnlockPickup");
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        if (player != null)
        {
            _phantomCamera2D?.Set("follow_target", player);
        }

        if (player != null && _phantomCamera2D != null)
        {
            _bossArena?.Call("setup", player, _phantomCamera2D);
        }

        RegisterPhase3RespawnProvider();
        ConnectLaserUnlockPickup();

        var trigger = GetNodeOrNull<Area2D>("BossArenaTrigger");
        if (trigger != null && !_triggerConnected)
        {
            trigger.BodyEntered += OnBossTriggerEntered;
            _triggerConnected = true;
        }
    }

    private void OnBossTriggerEntered(Node body)
    {
        if (!body.IsInGroup("player"))
        {
            return;
        }

        _bossArena?.Call("activate");
        GetNodeOrNull<Area2D>("BossArenaTrigger")?.QueueFree();
    }

    public override void exit()
    {
        var game = GetTree().GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("clear_phase3_respawn_provider") && _bossArena != null)
        {
            game.Call("clear_phase3_respawn_provider", _bossArena);
        }
        base.exit();
    }

    private void RegisterPhase3RespawnProvider()
    {
        var game = GetTree().GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("register_phase3_respawn_provider") && _bossArena != null)
        {
            game.Call("register_phase3_respawn_provider", _bossArena);
        }
    }

    private void ConnectLaserUnlockPickup()
    {
        if (_laserUnlockPickup == null || _laserUnlockConnected || !_laserUnlockPickup.HasSignal("laser_unlocked"))
        {
            return;
        }

        _laserUnlockPickup.Connect("laser_unlocked", Callable.From<Node>(OnLaserUnlocked));
        _laserUnlockConnected = true;
    }

    private void OnLaserUnlocked(Node playerNode)
    {
        if (playerNode != null && playerNode.HasMethod("unlock_laser"))
        {
            playerNode.Call("unlock_laser");
        }
    }
}
