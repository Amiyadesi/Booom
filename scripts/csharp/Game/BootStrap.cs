using Godot;
using Godot.Collections;

[GlobalClass]
public partial class BootStrap : Control
{
    [Export]
    public PackedScene? menu_packed;

    [Export]
    public PackedScene? game_packed;

    [Export]
    public PackedScene? window_manager_packed;

    private AnimationPlayer? _animationPlayer;

    public override void _Ready()
    {
        _animationPlayer = GetNode<AnimationPlayer>("AnimationPlayer");
        DisplayServer.WindowSetFlag(DisplayServer.WindowFlags.MaximizeDisabled, true);
        DisplayServer.WindowSetFlag(DisplayServer.WindowFlags.MinimizeDisabled, true);
        GetWindow().Mode = Window.ModeEnum.ExclusiveFullscreen;
        GdAccess.SaveSystem(GetTree())?.Call("quick_load");
        _animationPlayer.AnimationFinished += _ => on_intro_finished();
    }

    public void on_intro_finished()
    {
        var inGame = GdAccess.StatsModule?.Get("is_in_game_flag").AsBool() == true;
        if (!inGame)
        {
            if (menu_packed != null)
            {
                GdAccess.SceneManager(GetTree())?.Call("change_scene_to_packed", menu_packed);
            }

            return;
        }

        if (window_manager_packed != null)
        {
            var properties = new Dictionary();
            if (game_packed != null)
            {
                properties["game_packed"] = game_packed;
            }

            GdAccess.SceneManager(GetTree())?.Call("change_scene_to_packed", window_manager_packed, properties);
        }
    }
}
