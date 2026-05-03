using Godot;
using System.Threading.Tasks;

[GlobalClass]
public partial class Menu : Control
{
    [Signal]
    public delegate void start_requestedEventHandler();

    [Export(PropertyHint.Range, "0.05,2.0,0.05,suffix:s")]
    public float start_fade_seconds = 0.45f;

    [Export(PropertyHint.Range, "0.05,2.0,0.05,suffix:s")]
    public float boot_flash_seconds = 0.22f;

    private Node? _startButton;
    private Node? _settingButton;
    private Node? _exitButton;
    private Node? _settingScreen;
    private Node? _thankScreen;
    private CanvasItem? _buttonLayer;
    private CanvasItem? _bootFlash;
    private Control? _warningDrop;
    private Label? _warningLabel;
    private Node? _warningConfirmButton;
    private CanvasItem? _warningSettingsButton;

    private const string ControlsHelpSeenKey = "controls_help_seen";

    public override void _Ready()
    {
        _buttonLayer = GetNodeOrNull<CanvasItem>("ButtonLayer");
        _bootFlash = GetNodeOrNull<CanvasItem>("ButtonLayer/MonitorOverlay/BootFlash");
        _startButton = GetNode<Node>("ButtonLayer/StartButton");
        _settingButton = GetNode<Node>("ButtonLayer/SettingButton");
        _exitButton = GetNode<Node>("ButtonLayer/ExitButton");
        _settingScreen = GetNode<Node>("SettingScreen");
        _thankScreen = GetNode<Node>("ThankScreen");
        _warningDrop = GetNodeOrNull<Control>("WarningDrop");
        _warningLabel = GetNodeOrNull<Label>("WarningDrop/PanelContainer/MarginContainer/VBoxContainer/WarningText");
        _warningConfirmButton = GetNodeOrNull<Node>("WarningDrop/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/WarningConfirmButton");
        _warningSettingsButton = GetNodeOrNull<CanvasItem>("WarningDrop/PanelContainer/MarginContainer/VBoxContainer/ButtonRow/WarningSettingsButton");

        Visible = true;
        Modulate = Colors.White;
        _settingScreen.Set("is_in_menu_flag", true);
        ConnectIfNeeded(_startButton, "pressed", Callable.From(_on_start_pressed));
        ConnectIfNeeded(_settingButton, "pressed", Callable.From(() => _settingScreen.Call("open_modal")));
        ConnectIfNeeded(_warningConfirmButton, "pressed", Callable.From(_on_warning_confirm_pressed));
        ConnectIfNeeded(_warningSettingsButton as Node, "pressed", Callable.From(_on_warning_settings_pressed));
        ConnectIfNeeded(_settingScreen, "thanks_requested", Callable.From(_on_setting_thanks_requested));
        ConnectIfNeeded(_thankScreen, "return_requested", Callable.From(_on_thank_return_requested));
        ConnectIfNeeded(_exitButton, "pressed", Callable.From(() => GetTree().Quit()));
        PlayBootFlash();
    }

    private void _on_start_pressed()
    {
        ShowStartWarning();
    }

    private void ShowStartWarning()
    {
        var hasSeenControls = GdAccess.SettingsModule?.Call("get_value", ControlsHelpSeenKey, false).AsBool() == true;
        if (_warningLabel != null)
        {
            _warningLabel.Text = hasSeenControls
                ? "开始后将无法返回这个监控界面。"
                : "可在设置界面查看与修改按键。\n开始后将无法返回这个监控界面。";
        }
        if (_warningSettingsButton != null)
        {
            _warningSettingsButton.Visible = !hasSeenControls;
        }
        if (_warningDrop != null)
        {
            _warningDrop.Visible = true;
            _warningDrop.Modulate = Colors.White;
            _warningDrop.MouseFilter = MouseFilterEnum.Stop;
        }
    }

    private void _on_warning_confirm_pressed()
    {
        if (_warningDrop != null)
        {
            _warningDrop.Visible = false;
            _warningDrop.MouseFilter = MouseFilterEnum.Ignore;
        }
        EmitSignal(SignalName.start_requested);
    }

    private void _on_warning_settings_pressed()
    {
        if (_warningDrop != null)
        {
            _warningDrop.Visible = false;
            _warningDrop.MouseFilter = MouseFilterEnum.Ignore;
        }
        if (_settingScreen?.HasMethod("open_controls_tab") == true)
        {
            _settingScreen.Call("open_controls_tab");
        }
        else
        {
            _settingScreen?.Call("open_modal");
        }
    }

    public async Task play_start_fade()
    {
        MouseFilter = MouseFilterEnum.Ignore;
        if (_warningDrop != null)
        {
            _warningDrop.Visible = false;
            _warningDrop.MouseFilter = MouseFilterEnum.Ignore;
        }
        var tween = CreateTween();
        tween.SetParallel(true);
        tween.TweenProperty(this, "modulate:a", 0.0f, start_fade_seconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.In);
        if (_buttonLayer != null)
        {
            tween.TweenProperty(_buttonLayer, "modulate:a", 0.0f, start_fade_seconds * 0.75f);
        }

        await ToSignal(tween, Tween.SignalName.Finished);
        Visible = false;
    }

    private async void PlayBootFlash()
    {
        if (_bootFlash == null)
        {
            return;
        }

        _bootFlash.Visible = true;
        _bootFlash.Modulate = new Color(1, 1, 1, 0.95f);
        var tween = CreateTween();
        tween.TweenProperty(_bootFlash, "modulate:a", 0.0f, boot_flash_seconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        await ToSignal(tween, Tween.SignalName.Finished);
        _bootFlash.Visible = false;
    }

    private async void _on_thank_return_requested()
    {
        var tween = _thankScreen?.Call("close_modal").AsGodotObject() as Tween;
        if (tween != null)
        {
            await ToSignal(tween, Tween.SignalName.Finished);
        }

        _settingScreen?.Call("open_modal");
    }

    private async void _on_setting_thanks_requested()
    {
        var tween = _settingScreen?.Call("close_modal").AsGodotObject() as Tween;
        if (tween != null)
        {
            await ToSignal(tween, Tween.SignalName.Finished);
        }

        _thankScreen?.Call("open_modal");
    }

    private static void ConnectIfNeeded(Node? node, StringName signal, Callable callable)
    {
        if (node != null && !node.IsConnected(signal, callable))
        {
            node.Connect(signal, callable);
        }
    }
}
