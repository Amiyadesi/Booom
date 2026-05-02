using Godot;

[GlobalClass]
public partial class Stage2 : BaseStage
{
    private Node? _phantomCamera2D;
    private Node? _bossArena;
    private bool _triggerConnected;

    public override void _Ready()
    {
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D");
        _bossArena = GetNodeOrNull<Node>("Stage2BossArena");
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
}
