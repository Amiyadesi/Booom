using System.Threading.Tasks;
using Godot;

[GlobalClass]
public partial class KeyPromptHud : Control
{
    private const string HStoryRuntimePath = "/root/HStoryRuntime";
    private const string IntroToastLayout = "top_left+0,0@520x108";
    private const string CameraToastLayout = "top_right+0,104@420x96";
    private const string LaserToastLayout = "top_right+0,104@420x96";
    private const float IntroToastSeconds = 5.0f;
    private static readonly StringName HStorySetHostMethod = new("set_dialogue_host");
    private static readonly StringName HStoryToastMethod = new("toast");

    [Export]
    public Vector2 pause_hint_screen_offset = new(18.0f, -76.0f);

    [Export]
    public Vector2 laser_hint_screen_offset = new(18.0f, -108.0f);

    [Export(PropertyHint.Range, "0.0,1.0,0.01,suffix:s")]
    public float fade_seconds = 0.16f;

    [Export(PropertyHint.Range, "0.0,10.0,0.1,suffix:s")]
    public float pause_hint_visible_seconds = 3.0f;

    [Export(PropertyHint.Range, "0.0,10.0,0.1,suffix:s")]
    public float laser_hint_visible_seconds = 4.0f;

    [Export(PropertyHint.Range, "0.0,80.0,1.0,suffix:px")]
    public float laser_hint_rise_pixels = 22.0f;

    private Control? _introBasics;
    private Control? _leftPrompt;
    private Control? _rightPrompt;
    private Control? _pausePrompt;
    private Control? _laserPrompt;
    private Vector2 _pauseWorldAnchor;
    private Vector2 _laserWorldAnchor;
    private bool _pausePromptAnchored;
    private bool _laserPromptAnchored;
    private int _pauseHintVersion;
    private int _laserHintVersion;

    public override void _Ready()
    {
        AddToGroup("key_prompt_hud");
        MouseFilter = MouseFilterEnum.Ignore;
        _introBasics = GetNodeOrNull<Control>("IntroBasics");
        _leftPrompt = GetNodeOrNull<Control>("IntroBasics/LeftPrompt");
        _rightPrompt = GetNodeOrNull<Control>("IntroBasics/RightPrompt");
        _pausePrompt = GetNodeOrNull<Control>("PausePrompt");
        _laserPrompt = GetNodeOrNull<Control>("LaserPrompt");
        refresh_all_icons();
        hide_all_prompts();
    }

    public override void _Process(double delta)
    {
        if (_pausePromptAnchored && _pausePrompt?.Visible == true)
        {
            PositionPausePrompt();
        }
        if (_laserPromptAnchored && _laserPrompt?.Visible == true)
        {
            PositionLaserPrompt();
        }
    }

    public void show_intro_basics()
    {
        refresh_all_icons();
        var hstoryShown = ShowHStoryToast(
            IntroToastSeconds,
            "基础操作",
            $"{FormatAction("up", "上")} / {FormatAction("left", "左")} / {FormatAction("down", "下")} / {FormatAction("right", "右")}  移动\n{FormatAction("jump", "跳跃")}  {FormatAction("dash", "冲刺")}",
            IntroToastLayout);

        if (hstoryShown)
        {
            HideLegacyPromptImmediately(_leftPrompt);
            HideLegacyPromptImmediately(_rightPrompt);
            if (_introBasics != null)
            {
                _introBasics.Visible = false;
            }
            return;
        }

        if (_introBasics != null)
        {
            _introBasics.Visible = false;
        }
        HideLegacyPromptImmediately(_leftPrompt);
        HideLegacyPromptImmediately(_rightPrompt);
    }

    public void hide_intro_basics()
    {
        FadePrompt(_leftPrompt, false);
        FadePrompt(_rightPrompt, false);
    }

    public void show_pause_hint(Vector2 worldPosition)
    {
        show_pause_hint_for_seconds(worldPosition, -1.0f);
    }

    public void show_pause_hint_for_seconds(Vector2 worldPosition, float visibleSeconds)
    {
        refresh_all_icons();
        _pauseHintVersion++;
        var seconds = visibleSeconds >= 0.0f ? visibleSeconds : pause_hint_visible_seconds;
        var hstoryShown = ShowHStoryToast(
            seconds > 0.0f ? seconds : pause_hint_visible_seconds,
            "相机暂停",
            $"{FormatAction("pause", "暂停相机")}：让观察窗口短暂停住。",
            CameraToastLayout);
        if (hstoryShown)
        {
            _pausePromptAnchored = false;
            HideLegacyPromptImmediately(_pausePrompt);
            if (seconds > 0.0f)
            {
                _ = HidePauseHintAfterAsync(_pauseHintVersion, seconds);
            }
            return;
        }

        _pausePromptAnchored = true;
        HideLegacyPromptImmediately(_pausePrompt);

        if (seconds > 0.0f)
        {
            _ = HidePauseHintAfterAsync(_pauseHintVersion, seconds);
        }
    }

    public void hide_pause_hint()
    {
        _pauseHintVersion++;
        _pausePromptAnchored = false;
        FadePrompt(_pausePrompt, false);
    }

    public void show_laser_hint(Vector2 worldPosition)
    {
        show_laser_hint_for_seconds(worldPosition, -1.0f);
    }

    public void show_laser_hint_for_seconds(Vector2 worldPosition, float visibleSeconds)
    {
        refresh_all_icons();
        _laserHintVersion++;
        var seconds = visibleSeconds >= 0.0f ? visibleSeconds : laser_hint_visible_seconds;
        var hstoryShown = ShowHStoryToast(
            seconds > 0.0f ? seconds : laser_hint_visible_seconds,
            "激光已解锁",
            $"{FormatAction("laser", "发射激光")}：按住发射观测光线。",
            LaserToastLayout);
        if (hstoryShown)
        {
            _laserPromptAnchored = false;
            HideLegacyPromptImmediately(_laserPrompt);
            if (seconds > 0.0f)
            {
                _ = HideLaserHintAfterAsync(_laserHintVersion, seconds);
            }
            return;
        }

        _laserPromptAnchored = false;
        HideLegacyPromptImmediately(_laserPrompt);

        if (seconds > 0.0f)
        {
            _ = HideLaserHintAfterAsync(_laserHintVersion, seconds);
        }
    }

    public void hide_laser_hint()
    {
        _laserHintVersion++;
        _laserPromptAnchored = false;
        FadePrompt(_laserPrompt, false);
    }

    public void hide_all_prompts()
    {
        _pausePromptAnchored = false;
        _laserPromptAnchored = false;
        if (_introBasics != null)
        {
            _introBasics.Visible = false;
        }
        HideLegacyPromptImmediately(_leftPrompt);
        HideLegacyPromptImmediately(_rightPrompt);
        HideLegacyPromptImmediately(_pausePrompt);
        HideLegacyPromptImmediately(_laserPrompt);
    }

    public void refresh_all_icons()
    {
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Up", "up", "上");
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Left", "left", "左");
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Down", "down", "下");
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Right", "right", "右");
        ConfigureActionPrompt("IntroBasics/RightPrompt/MarginContainer/VBoxContainer/Jump", "jump", "跳跃");
        ConfigureActionPrompt("IntroBasics/RightPrompt/MarginContainer/VBoxContainer/Dash", "dash", "冲刺");
        ConfigureActionPrompt("PausePrompt/MarginContainer/HBoxContainer/Pause", "pause", "暂停相机");
        ConfigureActionPrompt("LaserPrompt/MarginContainer/HBoxContainer/Laser", "laser", "发射激光");
    }

    private void ConfigureActionPrompt(string labelPath, string actionName, string actionText)
    {
        var label = GetNodeOrNull<RichTextLabel>(labelPath);
        if (label == null)
        {
            return;
        }

        var inputEvent = GetPrimaryEvent(actionName);
        label.BbcodeEnabled = true;
        label.Text = $"{FormatKey(GetLabelForEvent(inputEvent))}  {EscapeBbcode(actionText)}";
    }

    private bool ShowHStoryToast(float seconds, string title, string text, string layoutSpec)
    {
        var runtime = GetHStoryRuntime();
        if (runtime == null || !runtime.HasMethod(HStoryToastMethod))
        {
            return false;
        }

        runtime.Call(HStoryToastMethod, seconds, title, text, layoutSpec);
        return true;
    }

    private Node? GetHStoryRuntime()
    {
        var runtime = GetNodeOrNull<Node>(HStoryRuntimePath);
        if (runtime != null && runtime.HasMethod(HStorySetHostMethod))
        {
            runtime.Call(HStorySetHostMethod, this);
        }

        return runtime;
    }

    private static string FormatAction(string actionName, string actionText)
    {
        return $"{FormatKey(GetLabelForEvent(GetPrimaryEvent(actionName)))} {EscapeBbcode(actionText)}";
    }

    private static InputEvent? GetPrimaryEvent(string actionName)
    {
        var action = new StringName(actionName);
        if (!InputMap.HasAction(action))
        {
            return null;
        }

        var events = InputMap.ActionGetEvents(action);
        return events.Count > 0 ? events[0] : null;
    }

    private static string GetLabelForEvent(InputEvent? inputEvent)
    {
        if (inputEvent is InputEventKey key)
        {
            var keycode = ResolveKeycode(key);
            if (keycode == Key.Space)
            {
                return "SPACE";
            }

            var text = OS.GetKeycodeString(keycode);
            return string.IsNullOrEmpty(text) ? keycode.ToString().ToUpperInvariant() : text.ToUpperInvariant();
        }

        if (inputEvent is InputEventMouseButton mouse)
        {
            return mouse.ButtonIndex switch
            {
                MouseButton.Left => "LMB",
                MouseButton.Right => "RMB",
                MouseButton.Middle => "MMB",
                _ => $"M{(int)mouse.ButtonIndex}",
            };
        }

        if (inputEvent is InputEventJoypadButton joyButton)
        {
            return $"PAD {(int)joyButton.ButtonIndex}";
        }

        return "?";
    }

    private static Key ResolveKeycode(InputEventKey key)
    {
        if (key.PhysicalKeycode != Key.None)
        {
            return key.PhysicalKeycode;
        }
        if (key.Keycode != Key.None)
        {
            return key.Keycode;
        }
        return key.KeyLabel;
    }

    private static string FormatKey(string keyLabel)
    {
        return $"[b][color=#f2c94c]{EscapeBbcode(keyLabel)}[/color][/b]";
    }

    private static string EscapeBbcode(string value)
    {
        return value
            .Replace("[", "[lb]")
            .Replace("]", "[rb]");
    }

    private void PositionPausePrompt()
    {
        if (_pausePrompt == null)
        {
            return;
        }

        var camera = GetViewport()?.GetCamera2D();
        var viewportSize = GetViewportRect().Size;
        var screenPosition = viewportSize * 0.5f;
        if (camera != null)
        {
            screenPosition = (_pauseWorldAnchor - camera.GetScreenCenterPosition()) * camera.Zoom + viewportSize * 0.5f;
        }

        _pausePrompt.Position = screenPosition + pause_hint_screen_offset;
    }

    private void PositionLaserPrompt()
    {
        if (_laserPrompt == null)
        {
            return;
        }

        _laserPrompt.Position = GetPromptScreenPosition(_laserWorldAnchor, laser_hint_screen_offset);
    }

    private Vector2 GetPromptScreenPosition(Vector2 worldPosition, Vector2 offset)
    {
        var camera = GetViewport()?.GetCamera2D();
        var viewportSize = GetViewportRect().Size;
        var screenPosition = viewportSize * 0.5f;
        if (camera != null)
        {
            screenPosition = (worldPosition - camera.GetScreenCenterPosition()) * camera.Zoom + viewportSize * 0.5f;
        }

        return screenPosition + offset;
    }

    private void FadePrompt(Control? prompt, bool visible)
    {
        if (prompt == null)
        {
            return;
        }

        prompt.Visible = true;
        var tween = CreateTween();
        tween.TweenProperty(prompt, "modulate:a", visible ? 1.0f : 0.0f, fade_seconds);
        if (!visible)
        {
            tween.Finished += () => prompt.Visible = false;
        }
    }

    private static void HideLegacyPromptImmediately(Control? prompt)
    {
        if (prompt == null)
        {
            return;
        }

        prompt.Visible = false;
        prompt.Modulate = new Color(prompt.Modulate.R, prompt.Modulate.G, prompt.Modulate.B, 0.0f);
    }

    private async Task HidePauseHintAfterAsync(int version, float seconds)
    {
        var tree = GetTree();
        if (tree == null)
        {
            return;
        }

        await ToSignal(tree.CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
        if (version == _pauseHintVersion)
        {
            hide_pause_hint();
        }
    }

    private async Task HideLaserHintAfterAsync(int version, float seconds)
    {
        var tree = GetTree();
        if (tree == null)
        {
            return;
        }

        await ToSignal(tree.CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
        if (version == _laserHintVersion)
        {
            hide_laser_hint();
        }
    }
}
