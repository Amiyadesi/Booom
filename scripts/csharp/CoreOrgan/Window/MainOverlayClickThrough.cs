using Godot;

[GlobalClass]
public sealed partial class MainOverlayClickThrough : Node
{
    private nint _mainWindowHandle;
    private bool _isEnabled;

    public bool EnableOverlayClickThrough(Window rootWindow)
    {
        _mainWindowHandle = GlobalClickThroughApi.GetGodotWindowHandle(rootWindow);
        ConfigureRootOverlay(rootWindow);
        _isEnabled = GlobalClickThroughApi.SetClickThrough(_mainWindowHandle, true);
        return _isEnabled;
    }

    public void DisableOverlayClickThrough(Window rootWindow)
    {
        GlobalClickThroughApi.SetClickThrough(_mainWindowHandle, false);
        _isEnabled = false;
        rootWindow.MousePassthrough = false;
        rootWindow.Unfocusable = false;
        rootWindow.Transparent = false;
        rootWindow.TransparentBg = false;
    }

    public void EnableInteractiveTransparentOverlay(Window rootWindow)
    {
        _mainWindowHandle = GlobalClickThroughApi.GetGodotWindowHandle(rootWindow);
        ConfigureRootOverlay(rootWindow);
        GlobalClickThroughApi.SetClickThrough(_mainWindowHandle, false);
        _isEnabled = false;
        rootWindow.MousePassthrough = false;
        rootWindow.Unfocusable = false;
    }

    public bool IsEnabled() => _isEnabled;

    private static void ConfigureRootOverlay(Window rootWindow)
    {
        var screen = DisplayServer.WindowGetCurrentScreen();
        var screenRect = new Rect2I(DisplayServer.ScreenGetPosition(screen), DisplayServer.ScreenGetSize(screen));
        rootWindow.Mode = Window.ModeEnum.Windowed;
        rootWindow.Borderless = true;
        rootWindow.AlwaysOnTop = true;
        rootWindow.Unfocusable = true;
        rootWindow.Transparent = true;
        rootWindow.TransparentBg = true;
        rootWindow.MousePassthrough = true;
        rootWindow.Position = screenRect.Position;
        rootWindow.Size = screenRect.Size;
    }
}
