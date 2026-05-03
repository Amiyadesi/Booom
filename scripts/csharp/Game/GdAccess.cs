using Godot;

public static class GdAccess
{
    public static GodotObject? LoadScriptStaticInstance(string scriptPath)
    {
        var script = GD.Load<Script>(scriptPath);
        if (script == null)
        {
            return null;
        }

        var instance = script.Get("instance");
        return instance.AsGodotObject();
    }

    public static GodotObject? LevelModule => LoadScriptStaticInstance("res://addons/enhance_save_system/Modules/level_module.gd");
    public static GodotObject? PlayerModule => LoadScriptStaticInstance("res://addons/enhance_save_system/Modules/player_module.gd");
    public static GodotObject? StatsModule => LoadScriptStaticInstance("res://addons/enhance_save_system/Modules/stats_module.gd");
    public static GodotObject? SettingsModule => LoadScriptStaticInstance("res://addons/enhance_save_system/Modules/settings_module.gd");

    public static Node? SaveSystem(SceneTree? tree)
    {
        return tree?.Root.GetNodeOrNull<Node>("SaveSystem");
    }

    public static Node? SceneManager(SceneTree? tree)
    {
        return tree?.Root.GetNodeOrNull<Node>("SceneManager");
    }

    public static Vector2 GetPlayerSavedPosition()
    {
        return PlayerModule?.Get("position").AsVector2() ?? Vector2.Zero;
    }

    public static void SetPlayerSavedPosition(Vector2 position)
    {
        PlayerModule?.Set("position", position);
    }

    public static int GetCurrentLevelId()
    {
        return LevelModule?.Get("current_level_id").AsInt32() ?? 1;
    }

    public static void SetCurrentLevelId(int levelId)
    {
        LevelModule?.Set("current_level_id", levelId);
    }

    public static bool CallBool(GodotObject? target, StringName method, params Variant[] args)
    {
        if (target == null || !target.HasMethod(method))
        {
            return false;
        }

        var godotArgs = new Godot.Collections.Array();
        foreach (var arg in args)
        {
            godotArgs.Add(arg);
        }

        return target.Callv(method, godotArgs).AsBool();
    }
}
