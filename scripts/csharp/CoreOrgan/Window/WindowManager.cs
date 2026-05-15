using System;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class WindowManager : Node
{
    [Signal]
    public delegate void managed_window_close_requestedEventHandler(StringName windowId);

    [Signal]
    public delegate void managed_window_registeredEventHandler(StringName windowId, Window window);

    public const string GROUP_NAME = "window_manager";
    public static readonly StringName GAME_WINDOW_ID = new("game");
    public static readonly Vector2I DEFAULT_GAME_WINDOW_SIZE = new(1280, 720);
    private const int NearestCanvasItemTextureFilter = 0;

    [Export]
    public PackedScene? game_packed;

    [Export]
    public PackedScene? boot_intro_packed;

    [Export]
    public bool start_with_menu = false;

    [Export]
    public bool play_boot_intro = false;

    [Export]
    public string game_window_title = "Boundary Window";

    [Export]
    public Vector2I game_window_size = DEFAULT_GAME_WINDOW_SIZE;

    [Export]
    public Vector2I min_game_window_size = new(640, 360);

    [Export]
    public PackedScene? alignment_zone_scene;

    private readonly System.Collections.Generic.Dictionary<string, Window> _windowsById = new();
    private readonly System.Collections.Generic.Dictionary<string, ManagedWindowController> _controllersById = new();
    private readonly System.Collections.Generic.Dictionary<string, Control> _alignmentZonesById = new();
    private readonly System.Collections.Generic.Dictionary<string, Rect2I> _alignmentZoneRectsById = new();
    private MainOverlayClickThrough? _overlayClickThrough;
    private Node? _gameInstance;
    private Rect2I _lastLegalGameWindowRect;

    public override void _Ready()
    {
        AddToGroup(GROUP_NAME);
        GetTree().AutoAcceptQuit = false;
        _configure_root_overlay();
        if (game_packed != null)
        {
            CallDeferred(MethodName.instantiate_game_window);
        }
    }

    public override void _Process(double delta)
    {
        EnforceGameWindowNotMinimized();
    }

    public override void _ExitTree()
    {
        if (_overlayClickThrough != null)
        {
            _overlayClickThrough.DisableOverlayClickThrough(GetWindow());
        }

        foreach (var zone in _alignmentZonesById.Values)
        {
            zone.QueueFree();
        }
        _alignmentZonesById.Clear();
        _alignmentZoneRectsById.Clear();
    }

    public Window instantiate_game_window()
    {
        var initialSize = game_window_size;
        var initialPosition = _center_position_for_size(initialSize);
        var gameWindow = new Window
        {
            Name = "GameWindow",
            Title = game_window_title,
            Size = initialSize,
            MinSize = min_game_window_size,
            Position = initialPosition,
            Mode = Window.ModeEnum.Windowed,
            Borderless = false,
            AlwaysOnTop = true,
            Unresizable = true,
            MaximizeDisabled = true,
            MinimizeDisabled = true,
            TransparentBg = false,
            Visible = false,
        };
        ConfigureManagedWindowViewport(gameWindow);
        AddChild(gameWindow);
        register_window(GAME_WINDOW_ID, gameWindow);

        gameWindow.Visible = true;
        _ = PlayBootIntroAsync(gameWindow);
        return gameWindow;
    }

    public void set_root_overlay_click_through(bool enabled)
    {
        if (_overlayClickThrough == null)
        {
            return;
        }

        if (enabled)
        {
            _overlayClickThrough.EnableOverlayClickThrough(GetWindow());
        }
        else
        {
            _overlayClickThrough.EnableInteractiveTransparentOverlay(GetWindow());
        }
    }

    private async Task PlayBootIntroAsync(Window gameWindow)
    {
        if (play_boot_intro && boot_intro_packed != null)
        {
            var bootIntro = boot_intro_packed.Instantiate();
            gameWindow.AddChild(bootIntro);
            if (bootIntro.HasSignal("boot_intro_finished"))
            {
                await ToSignal(bootIntro, "boot_intro_finished");
            }
            bootIntro.QueueFree();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }

        InstantiateGameInsideWindow(gameWindow);
    }

    private void InstantiateGameInsideWindow(Window gameWindow)
    {
        if (game_packed == null || _gameInstance != null)
        {
            return;
        }

        _gameInstance = game_packed.Instantiate();
        _gameInstance.Set("start_with_menu", start_with_menu);
        gameWindow.AddChild(_gameInstance);
    }

    public ManagedWindowController? register_window(StringName windowId, Window window)
    {
        if (window == null || windowId.IsEmpty)
        {
            return null;
        }

        var key = windowId.ToString();
        _windowsById[key] = window;

        var controller = window.GetNodeOrNull<ManagedWindowController>("ManagedWindowController");
        if (controller == null)
        {
            controller = new ManagedWindowController { Name = "ManagedWindowController" };
            window.AddChild(controller);
        }

        controller.configure(windowId, window);
        _controllersById[key] = controller;

        window.CloseRequested += () => _on_managed_window_close_requested(windowId);

        GameEvents.EmitWindowRegistered(windowId, window);
        EmitSignal(SignalName.managed_window_registered, windowId, window);
        return controller;
    }

    public Window? get_window_by_id(StringName windowId)
    {
        return _windowsById.TryGetValue(windowId.ToString(), out var window) ? window : null;
    }

    public ManagedWindowController? get_controller_by_id(StringName windowId)
    {
        return _controllersById.TryGetValue(windowId.ToString(), out var controller) ? controller : null;
    }

    public Node? get_game_instance() => _gameInstance;

    public Control? show_alignment_zone(StringName zoneId, Rect2I rect)
    {
        return show_alignment_zone_with_options(zoneId, rect, new Dictionary());
    }

    public Control? show_alignment_zone_with_options(StringName zoneId, Rect2I rect, Dictionary options)
    {
        if (zoneId.IsEmpty || rect.Size == Vector2I.Zero)
        {
            return null;
        }

        var key = zoneId.ToString();
        var zone = ResolveOrCreateAlignmentZone(key);
        if (zone == null)
        {
            return null;
        }

        _alignmentZoneRectsById[key] = rect;
        zone.Position = rect.Position - GetWindow().Position;
        zone.Size = rect.Size;
        zone.Visible = true;
        zone.ProcessMode = ProcessModeEnum.Inherit;
        zone.MouseFilter = Control.MouseFilterEnum.Ignore;
        if (zone.HasMethod("configure"))
        {
            zone.Call("configure", rect, options);
        }
        else
        {
            zone.QueueRedraw();
        }
        if (zone.HasMethod("play_spawn_flash"))
        {
            zone.Call("play_spawn_flash");
        }

        return zone;
    }

    public void hide_alignment_zone(StringName zoneId)
    {
        if (zoneId.IsEmpty)
        {
            return;
        }

        var key = zoneId.ToString();
        _alignmentZoneRectsById.Remove(key);
        if (!_alignmentZonesById.TryGetValue(key, out var zone))
        {
            return;
        }

        zone.Visible = false;
        zone.ProcessMode = ProcessModeEnum.Disabled;
    }

    public Rect2I get_alignment_zone_rect(StringName zoneId)
    {
        if (zoneId.IsEmpty)
        {
            return new Rect2I();
        }

        return _alignmentZoneRectsById.TryGetValue(zoneId.ToString(), out var rect) ? rect : new Rect2I();
    }

    public Window? CreateObservationWindow(StringName windowId, Vector2? cameraPosition = null, float zoom = 1.0f, Vector2I? size = null, Vector2I? position = null)
    {
        var gameWindow = get_window_by_id(GAME_WINDOW_ID);
        if (gameWindow == null)
        {
            return null;
        }

        var resolvedSize = size ?? new Vector2I(320, 180);
        var observationWindow = new Window
        {
            Name = $"ObservationWindow_{windowId}",
            Title = windowId.ToString().ToUpperInvariant(),
            Size = resolvedSize,
            MinSize = new Vector2I(180, 120),
            Position = position ?? _default_observation_position(resolvedSize, _windowsById.Count),
            Borderless = false,
            AlwaysOnTop = true,
            Unresizable = false,
            Unfocusable = true,
            TransparentBg = false,
            World2D = gameWindow.World2D,
        };
        ConfigureManagedWindowViewport(observationWindow);

        var camera = new Camera2D
        {
            Name = "ObservationCamera2D",
            Position = cameraPosition ?? ResolveGameCameraPosition(),
            Zoom = new Vector2(zoom, zoom),
            Enabled = true,
        };
        observationWindow.AddChild(camera);

        var label = new Label
        {
            Name = "ObservationLabel",
            Text = "OBS",
            MouseFilter = Control.MouseFilterEnum.Ignore,
            Position = new Vector2(8, 6),
        };
        observationWindow.AddChild(label);

        AddChild(observationWindow);
        register_window(windowId, observationWindow);
        observationWindow.Visible = true;
        return observationWindow;
    }

    public Array<Window> spawn_observation_teaser_windows(int count = 3, Vector2I? baseSize = null)
    {
        var spawned = new Array<Window>();
        var resolvedSize = baseSize ?? new Vector2I(260, 140);
        var gamePosition = ResolveGameCameraPosition();
        for (var index = 0; index < Math.Max(count, 0); index++)
        {
            var offset = new Vector2((index - 1) * 180.0f, -80.0f + index * 42.0f);
            var window = CreateObservationWindow(new StringName($"observer_{index + 1}"), gamePosition + offset, 1.35f, resolvedSize);
            if (window != null)
            {
                spawned.Add(window);
            }
        }

        return spawned;
    }

    public Vector2 ResolveGameCameraPosition()
    {
        var gameCamera = _gameInstance?.GetNodeOrNull<Camera2D>("GameCamera");
        if (gameCamera != null)
        {
            return gameCamera.GlobalPosition;
        }

        var player = _gameInstance?.GetNodeOrNull<Node2D>("PlayerComponent");
        return player?.GlobalPosition ?? Vector2.Zero;
    }

    private void _configure_root_overlay()
    {
        GetWindow().TransparentBg = true;
        _overlayClickThrough = new MainOverlayClickThrough { Name = "MainOverlayClickThrough" };
        AddChild(_overlayClickThrough);
        _overlayClickThrough.EnableOverlayClickThrough(GetWindow());
        GetWindow().CloseRequested += _on_root_close_requested;
    }

    private void _on_root_close_requested()
    {
        if (_gameInstance != null && _gameInstance.HasMethod("_on_close_requested"))
        {
            _gameInstance.Call("_on_close_requested");
            return;
        }

        GetTree().Quit();
    }

    private void _on_managed_window_close_requested(StringName windowId)
    {
        GameEvents.EmitWindowCloseRequested(windowId);
        EmitSignal(SignalName.managed_window_close_requested, windowId);
        if (windowId == GAME_WINDOW_ID && _gameInstance != null && _gameInstance.HasMethod("_on_close_requested"))
        {
            _gameInstance.Call("_on_close_requested");
            return;
        }

        var window = get_window_by_id(windowId);
        unregister_window(windowId);
        window?.QueueFree();
    }

    private void EnforceGameWindowNotMinimized()
    {
        var gameWindow = get_window_by_id(GAME_WINDOW_ID);
        if (gameWindow == null)
        {
            return;
        }

        gameWindow.MinimizeDisabled = true;
        if (gameWindow.Mode == Window.ModeEnum.Minimized)
        {
            gameWindow.Mode = Window.ModeEnum.Windowed;
            if (_lastLegalGameWindowRect.Size != Vector2I.Zero)
            {
                gameWindow.Position = _lastLegalGameWindowRect.Position;
                gameWindow.Size = _lastLegalGameWindowRect.Size;
            }
            return;
        }

        if (gameWindow.Visible && gameWindow.Size.X > 0 && gameWindow.Size.Y > 0)
        {
            _lastLegalGameWindowRect = new Rect2I(gameWindow.Position, gameWindow.Size);
        }
    }

    private void unregister_window(StringName windowId)
    {
        _windowsById.Remove(windowId.ToString());
        _controllersById.Remove(windowId.ToString());
    }

    private Vector2I _center_position_for_size(Vector2I size)
    {
        var screenRect = _resolve_screen_rect();
        return screenRect.Position + new Vector2I(
            (int)((screenRect.Size.X - size.X) * 0.5f),
            (int)((screenRect.Size.Y - size.Y) * 0.5f));
    }

    private Vector2I _default_observation_position(Vector2I size, int index)
    {
        var screenRect = _resolve_screen_rect();
        return screenRect.Position + new Vector2I(
            80 + index * 46,
            Math.Max(80, screenRect.Size.Y - size.Y - 96 - index * 18));
    }

    private static Rect2I _resolve_screen_rect()
    {
        var screenIndex = DisplayServer.WindowGetCurrentScreen();
        return new Rect2I(DisplayServer.ScreenGetPosition(screenIndex), DisplayServer.ScreenGetSize(screenIndex));
    }

    private static void ConfigureManagedWindowViewport(Window window)
    {
        window.Set("canvas_item_default_texture_filter", NearestCanvasItemTextureFilter);
    }

    private Control? ResolveOrCreateAlignmentZone(string key)
    {
        if (_alignmentZonesById.TryGetValue(key, out var existing) && GodotObject.IsInstanceValid(existing))
        {
            return existing;
        }

        var zone = alignment_zone_scene?.Instantiate<Control>() ?? new WindowAlignmentZone();
        zone.Name = $"AlignmentZone_{key}";
        zone.ZIndex = 1000;
        zone.TopLevel = true;
        zone.MouseFilter = Control.MouseFilterEnum.Ignore;
        AddChild(zone);
        _alignmentZonesById[key] = zone;
        return zone;
    }
}
