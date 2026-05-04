using System.Threading.Tasks;
using Godot;

[GlobalClass]
public partial class KeyPromptHud : Control
{
    [Export]
    public Texture2D? keyboard_atlas;

    [Export]
    public Vector2 pause_hint_screen_offset = new(18.0f, -76.0f);

    [Export(PropertyHint.Range, "0.0,1.0,0.01,suffix:s")]
    public float fade_seconds = 0.16f;

    [Export(PropertyHint.Range, "0.0,10.0,0.1,suffix:s")]
    public float pause_hint_visible_seconds = 3.0f;

    private static readonly Rect2 SmallKeyRegion = new(32.0f, 592.0f, 16.0f, 16.0f);
    private static readonly Rect2 WideKeyRegion = new(32.0f, 592.0f, 64.0f, 16.0f);
    private static readonly Rect2 MouseKeyRegion = new(112.0f, 592.0f, 16.0f, 16.0f);

    private Control? _introBasics;
    private Control? _leftPrompt;
    private Control? _rightPrompt;
    private Control? _pausePrompt;
    private Vector2 _pauseWorldAnchor;
    private bool _pausePromptAnchored;
    private int _pauseHintVersion;

    public override void _Ready()
    {
        AddToGroup("key_prompt_hud");
        MouseFilter = MouseFilterEnum.Ignore;
        _introBasics = GetNodeOrNull<Control>("IntroBasics");
        _leftPrompt = GetNodeOrNull<Control>("IntroBasics/LeftPrompt");
        _rightPrompt = GetNodeOrNull<Control>("IntroBasics/RightPrompt");
        _pausePrompt = GetNodeOrNull<Control>("PausePrompt");
        refresh_all_icons();
        hide_all_prompts();
    }

    public override void _Process(double delta)
    {
        if (_pausePromptAnchored && _pausePrompt?.Visible == true)
        {
            PositionPausePrompt();
        }
    }

    public void show_intro_basics()
    {
        refresh_all_icons();
        if (_introBasics != null)
        {
            _introBasics.Visible = true;
        }
        FadePrompt(_leftPrompt, true);
        FadePrompt(_rightPrompt, true);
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
        _pauseWorldAnchor = worldPosition;
        _pausePromptAnchored = true;
        PositionPausePrompt();
        FadePrompt(_pausePrompt, true);

        var seconds = visibleSeconds >= 0.0f ? visibleSeconds : pause_hint_visible_seconds;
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

    public void hide_all_prompts()
    {
        _pausePromptAnchored = false;
        if (_introBasics != null)
        {
            _introBasics.Visible = false;
        }
        HideImmediately(_leftPrompt);
        HideImmediately(_rightPrompt);
        HideImmediately(_pausePrompt);
    }

    public void refresh_all_icons()
    {
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Up", "up");
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Left", "left");
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Down", "down");
        ConfigureActionPrompt("IntroBasics/LeftPrompt/MarginContainer/VBoxContainer/Grid/Right", "right");
        ConfigureActionPrompt("IntroBasics/RightPrompt/MarginContainer/VBoxContainer/Jump", "jump");
        ConfigureActionPrompt("IntroBasics/RightPrompt/MarginContainer/VBoxContainer/Dash", "dash");
        ConfigureActionPrompt("PausePrompt/MarginContainer/HBoxContainer/Pause", "pause");
    }

    private void ConfigureActionPrompt(string rowPath, string actionName)
    {
        var row = GetNodeOrNull<Control>(rowPath);
        if (row == null)
        {
            return;
        }

        var icon = row.GetNodeOrNull<TextureRect>("KeyIcon");
        var label = row.GetNodeOrNull<Label>("KeyLabel");
        var inputEvent = GetPrimaryEvent(actionName);
        if (icon != null)
        {
            icon.Texture = MakeAtlas(GetRegionForEvent(inputEvent));
        }
        if (label != null)
        {
            label.Text = GetLabelForEvent(inputEvent);
        }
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

    private Texture2D? MakeAtlas(Rect2 region)
    {
        if (keyboard_atlas == null)
        {
            return null;
        }

        return new AtlasTexture
        {
            Atlas = keyboard_atlas,
            Region = region,
        };
    }

    private static Rect2 GetRegionForEvent(InputEvent? inputEvent)
    {
        if (inputEvent is InputEventMouseButton)
        {
            return MouseKeyRegion;
        }

        if (inputEvent is InputEventKey key)
        {
            var keycode = ResolveKeycode(key);
            return keycode == Key.Space ? WideKeyRegion : SmallKeyRegion;
        }

        return SmallKeyRegion;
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

    private static void HideImmediately(Control? prompt)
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
}
