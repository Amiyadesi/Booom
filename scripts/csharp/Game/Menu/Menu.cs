using Godot;
using Godot.Collections;

[GlobalClass]
public partial class Menu : Control
{
    [Export]
    public PackedScene? game_packed;

    [Export]
    public PackedScene? window_manager_packed;

    private Node? _startButton;
    private Node? _settingButton;
    private Node? _exitButton;
    private Node? _settingScreen;
    private Node? _thankScreen;

    public override void _Ready()
    {
        _startButton = GetNode<Node>("ButtonLayer/StartButton");
        _settingButton = GetNode<Node>("ButtonLayer/SettingButton");
        _exitButton = GetNode<Node>("ButtonLayer/ExitButton");
        _settingScreen = GetNode<Node>("SettingScreen");
        _thankScreen = GetNode<Node>("ThankScreen");

        _settingScreen.Set("is_in_menu_flag", true);
        ConnectIfNeeded(_startButton, "pressed", Callable.From(_on_start_pressed));
        ConnectIfNeeded(_settingButton, "pressed", Callable.From(() => _settingScreen.Call("open_modal")));
        ConnectIfNeeded(_settingScreen, "thanks_requested", Callable.From(_on_setting_thanks_requested));
        ConnectIfNeeded(_thankScreen, "return_requested", Callable.From(_on_thank_return_requested));
        ConnectIfNeeded(_exitButton, "pressed", Callable.From(() => GetTree().Quit()));
    }

    private void _on_start_pressed()
    {
        GdAccess.StatsModule?.Set("is_in_game_flag", true);
        var sceneManager = GdAccess.SceneManager(GetTree());
        var transition = GD.Load<Resource>("uid://bvmp0x7rklevr");
        var tween = sceneManager?.Call("transition_start", transition).AsGodotObject() as Tween;
        if (tween != null)
        {
            tween.Finished += ChangeToWindowManager;
        }
        else
        {
            ChangeToWindowManager();
        }
    }

    private void ChangeToWindowManager()
    {
        if (window_manager_packed == null)
        {
            return;
        }

        var properties = new Dictionary();
        if (game_packed != null)
        {
            properties["game_packed"] = game_packed;
        }

        GdAccess.SceneManager(GetTree())?.Call("change_scene_to_packed", window_manager_packed, properties);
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
