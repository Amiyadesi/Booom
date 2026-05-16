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

    public override void _Ready()
    {
        GdAccess.SaveSystem(GetTree())?.Call("quick_load");
        CallDeferred(nameof(on_intro_finished));
    }

    public void on_intro_finished()
    {
        var inGame = GdAccess.StatsModule?.Get("is_in_game_flag").AsBool() == true;
        RouteToWindowManager(!inGame);
    }

    public void RouteToWindowManager(bool startWithMenu)
    {
        if (window_manager_packed != null)
        {
            var properties = new Dictionary();
            if (game_packed != null)
            {
                properties["game_packed"] = game_packed;
            }
            properties["start_with_menu"] = startWithMenu;
            properties["play_boot_intro"] = true;

            GdAccess.SceneManager(GetTree())?.Call("change_scene_to_packed", window_manager_packed, properties);
        }
    }
}
