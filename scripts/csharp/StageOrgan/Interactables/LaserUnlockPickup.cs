using Godot;
using Godot.Collections;
using System;

[GlobalClass]
public partial class LaserUnlockPickup : Area2D
{
    [Signal]
    public delegate void laser_unlockedEventHandler(Node player);

    private const string LaserUnlockedCustomKey = "laser_unlocked";

    [Export]
    public string dialogue_title = "";

    [Export]
    public float float_amplitude = 7.0f;

    [Export]
    public float float_seconds = 1.8f;

    [Export]
    public float collect_shrink_seconds = 0.18f;

    private Node? _playerInRange;
    private bool _collected;
    private float _baseVisualY;
    private Node2D? _visualRoot;
    private Node2D? _coreVisual;
    private CanvasItem? _prompt;
    private CollisionShape2D? _collisionShape;
    public event Action<PlayerComponent?>? LaserUnlocked;

    public override void _Ready()
    {
        _visualRoot = GetNodeOrNull<Node2D>("VisualRoot");
        _coreVisual = GetNodeOrNull<Node2D>("VisualRoot/Core");
        _prompt = GetNodeOrNull<CanvasItem>("Prompt");
        _collisionShape = GetNodeOrNull<CollisionShape2D>("CollisionShape2D");

        if (IsLaserAlreadyUnlocked())
        {
            HideCollectedPickup();
            return;
        }

        BodyEntered += _on_body_entered;
        BodyExited += _on_body_exited;
        _baseVisualY = _visualRoot?.Position.Y ?? 0.0f;
        _prompt?.Hide();
        Monitoring = true;
        Monitorable = true;
    }

    public override void _Process(double delta)
    {
        if (_collected || _visualRoot == null)
        {
            return;
        }

        var period = Mathf.Max(float_seconds, 0.01f);
        var pulse = Mathf.Sin(Time.GetTicksMsec() / 1000.0f * Mathf.Tau / period);
        _visualRoot.Position = _visualRoot.Position with { Y = _baseVisualY + pulse * float_amplitude };
        _visualRoot.Rotation += (float)delta * 0.35f;
        if (_coreVisual != null)
        {
            _coreVisual.Rotation -= (float)delta * 1.15f;
        }
    }

    public void _on_body_entered(Node2D body)
    {
        if (_collected || !IsPlayer(body))
        {
            return;
        }

        _playerInRange = body;
        _prompt?.Hide();
        _collect();
    }

    public void _on_body_exited(Node2D body)
    {
        if (body != _playerInRange)
        {
            return;
        }

        _playerInRange = null;
        _prompt?.Hide();
    }

    public void _collect()
    {
        if (_collected)
        {
            return;
        }

        _collected = true;
        _prompt?.Hide();
        SetDeferred(Area2D.PropertyName.Monitoring, false);
        SetDeferred(Area2D.PropertyName.Monitorable, false);
        _collisionShape?.SetDeferred(CollisionShape2D.PropertyName.Disabled, true);

        var player = ResolvePlayer(_playerInRange) ?? ResolvePlayer(GetTree()?.GetFirstNodeInGroup("player"));
        if (player != null)
        {
            player.unlock_laser();
        }
        else
        {
            PersistLaserUnlockFlag();
        }

        AudioCues.Play(AudioCue.LaserUnlock);
        LaserUnlocked?.Invoke(player);
        Node signalPlayer = player != null ? player : this;
        EmitSignal(SignalName.laser_unlocked, signalPlayer);
        ForceCameraPauseOff();
        RequestStageDialogue(dialogue_title);
        if (_visualRoot != null)
        {
            _visualRoot.Scale = Vector2.Zero;
        }
        Modulate = Modulate with { A = 0.0f };
        QueueFree();
    }

    private static bool IsPlayer(Node body)
    {
        return ResolvePlayer(body) != null;
    }

    private static PlayerComponent? ResolvePlayer(Node? body)
    {
        return body as PlayerComponent
            ?? (body?.IsInGroup("player") == true ? body as PlayerComponent : null);
    }

    private static bool IsLaserAlreadyUnlocked()
    {
        var custom = GetPlayerCustomData();
        return custom.ContainsKey(LaserUnlockedCustomKey) && custom[LaserUnlockedCustomKey].AsBool();
    }

    private static void PersistLaserUnlockFlag()
    {
        var custom = GetPlayerCustomData();
        custom[LaserUnlockedCustomKey] = true;
        GdAccess.PlayerModule?.Set("custom", custom);
    }

    private static Dictionary GetPlayerCustomData()
    {
        var playerModule = GdAccess.PlayerModule;
        if (playerModule == null)
        {
            return new Dictionary();
        }

        var customVariant = playerModule.Get("custom");
        if (customVariant.VariantType == Variant.Type.Dictionary)
        {
            return customVariant.AsGodotDictionary();
        }

        var custom = new Dictionary();
        playerModule.Set("custom", custom);
        return custom;
    }

    private void ForceCameraPauseOff()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("force_camera_pause"))
        {
            game.Call("force_camera_pause", false);
        }
    }

    private void RequestStageDialogue(string title)
    {
        if (string.IsNullOrEmpty(title))
        {
            return;
        }

        for (Node? node = this; node != null; node = node.GetParent())
        {
            if (node.HasSignal("dialogue_requested"))
            {
                node.EmitSignal("dialogue_requested", node.Get("dialogue_resource"), title);
                return;
            }
        }
    }

    private void HideCollectedPickup()
    {
        _collected = true;
        _playerInRange = null;
        _prompt?.Hide();
        Monitoring = false;
        Monitorable = false;
        QueueFree();
    }
}
