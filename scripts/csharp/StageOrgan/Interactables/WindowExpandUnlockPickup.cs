using Godot;
using Godot.Collections;
using System;

[GlobalClass]
public partial class WindowExpandUnlockPickup : Area2D
{
    [Signal]
    public delegate void window_expand_unlockedEventHandler(Node player);

    private const string WindowExpandUnlockedCustomKey = "window_expand_unlocked";

    [Export] public float float_amplitude = 6.0f;
    [Export] public float float_seconds = 1.9f;

    private Node? _playerInRange;
    private bool _collected;
    private float _baseVisualY;
    private Node2D? _visualRoot;
    private Node2D? _coreVisual;
    private CanvasItem? _prompt;
    private CollisionShape2D? _collisionShape;

    public event Action<PlayerComponent?>? WindowExpandUnlocked;

    public override void _Ready()
    {
        _visualRoot = GetNodeOrNull<Node2D>("VisualRoot");
        _coreVisual = GetNodeOrNull<Node2D>("VisualRoot/CoreSprite");
        _prompt = GetNodeOrNull<CanvasItem>("Prompt");
        _collisionShape = GetNodeOrNull<CollisionShape2D>("CollisionShape2D");

        if (IsWindowExpandAlreadyUnlocked())
        {
            HideCollectedPickup();
            return;
        }

        BodyEntered += OnBodyEntered;
        BodyExited += OnBodyExited;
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
        _visualRoot.Rotation += (float)delta * 0.22f;
        if (_coreVisual != null)
        {
            _coreVisual.Rotation -= (float)delta * 0.45f;
        }
    }

    private void OnBodyEntered(Node2D body)
    {
        if (_collected || !IsPlayer(body))
        {
            return;
        }

        _playerInRange = body;
        Collect();
    }

    private void OnBodyExited(Node2D body)
    {
        if (body != _playerInRange)
        {
            return;
        }

        _playerInRange = null;
        _prompt?.Hide();
    }

    private void Collect()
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
            player.unlock_window_expand();
        }
        else
        {
            PersistWindowExpandUnlockFlag();
        }

        AudioCues.Play(AudioCue.LaserUnlock);
        WindowExpandUnlocked?.Invoke(player);
        EmitSignal(SignalName.window_expand_unlocked, player != null ? player : this);
        ForceCameraPauseOff();
        if (_visualRoot != null)
        {
            _visualRoot.Scale = Vector2.Zero;
        }
        Modulate = Modulate with { A = 0.0f };
        QueueFree();
    }

    private static bool IsPlayer(Node body) => ResolvePlayer(body) != null;

    private static PlayerComponent? ResolvePlayer(Node? body)
    {
        return body as PlayerComponent
            ?? (body?.IsInGroup("player") == true ? body as PlayerComponent : null);
    }

    private static bool IsWindowExpandAlreadyUnlocked()
    {
        var custom = GetPlayerCustomData();
        return custom.ContainsKey(WindowExpandUnlockedCustomKey) && custom[WindowExpandUnlockedCustomKey].AsBool();
    }

    private static void PersistWindowExpandUnlockFlag()
    {
        var custom = GetPlayerCustomData();
        custom[WindowExpandUnlockedCustomKey] = true;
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
