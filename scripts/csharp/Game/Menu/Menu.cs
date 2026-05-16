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

    public override void _Ready()
    {
        _buttonLayer = GetNodeOrNull<CanvasItem>("ButtonLayer");
        _bootFlash = GetNodeOrNull<CanvasItem>("ButtonLayer/MonitorOverlay/BootFlash");
        _startButton = GetNode<Node>("ButtonLayer/StartButton");
        _settingButton = GetNode<Node>("ButtonLayer/SettingButton");
        _exitButton = GetNode<Node>("ButtonLayer/ExitButton");
        _settingScreen = GetNode<Node>("SettingScreen");
        _thankScreen = GetNode<Node>("ThankScreen");

        Visible = true;
        Modulate = Colors.White;
        _settingScreen.Set("is_in_menu_flag", true);
        ConnectIfNeeded(_startButton, "pressed", Callable.From(_on_start_pressed));
        ConnectIfNeeded(_settingButton, "pressed", Callable.From(() => _settingScreen.Call("open_modal")));
        ConnectIfNeeded(_settingScreen, "thanks_requested", Callable.From(_on_setting_thanks_requested));
        ConnectIfNeeded(_thankScreen, "return_requested", Callable.From(_on_thank_return_requested));
        ConnectIfNeeded(_exitButton, "pressed", Callable.From(() => GetTree().Quit()));
        PlayBootFlash();
    }

    private void _on_start_pressed()
    {
        EmitSignal(SignalName.start_requested);
    }

    public async Task play_start_fade()
    {
        MouseFilter = MouseFilterEnum.Ignore;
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
