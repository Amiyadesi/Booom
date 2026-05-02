using System;
using System.Runtime.InteropServices;
using Godot;

public static class GlobalClickThroughApi
{
    private const int GWL_EXSTYLE = -20;
    private const uint WS_EX_LAYERED = 0x00080000;
    private const uint WS_EX_TRANSPARENT = 0x00000020;

    [DllImport("user32.dll")]
    private static extern nint GetActiveWindow();

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern nint GetWindowLongPtr64(nint hWnd, int nIndex);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
    private static extern int GetWindowLong32(nint hWnd, int nIndex);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    private static extern nint SetWindowLongPtr64(nint hWnd, int nIndex, nint dwNewLong);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongW")]
    private static extern int SetWindowLong32(nint hWnd, int nIndex, int dwNewLong);

    public static bool IsSupported => OperatingSystem.IsWindows();

    public static nint GetGodotWindowHandle(Window window)
    {
        if (!IsSupported || window == null)
        {
            return nint.Zero;
        }

        var handle = DisplayServer.WindowGetNativeHandle(DisplayServer.HandleType.WindowHandle, window.GetWindowId());
        return handle != 0 ? new nint(handle) : GetGodotActiveWindowHandle();
    }

    public static nint GetGodotActiveWindowHandle()
    {
        if (!IsSupported)
        {
            return nint.Zero;
        }

        return GetActiveWindow();
    }

    public static bool SetClickThrough(nint hwnd, bool enabled)
    {
        if (!IsSupported || hwnd == nint.Zero)
        {
            return false;
        }

        var style = GetWindowLong(hwnd, GWL_EXSTYLE);
        if (style == 0)
        {
            GD.PushWarning("GlobalClickThroughApi: failed to read window style.");
        }

        var nextStyle = enabled
            ? style | WS_EX_LAYERED | WS_EX_TRANSPARENT
            : (style | WS_EX_LAYERED) & ~WS_EX_TRANSPARENT;
        SetWindowLong(hwnd, GWL_EXSTYLE, nextStyle);
        return true;
    }

    private static uint GetWindowLong(nint hwnd, int index)
    {
        return nint.Size == 8
            ? unchecked((uint)GetWindowLongPtr64(hwnd, index).ToInt64())
            : unchecked((uint)GetWindowLong32(hwnd, index));
    }

    private static void SetWindowLong(nint hwnd, int index, uint value)
    {
        if (nint.Size == 8)
        {
            SetWindowLongPtr64(hwnd, index, new nint(unchecked((long)value)));
        }
        else
        {
            SetWindowLong32(hwnd, index, unchecked((int)value));
        }
    }
}
