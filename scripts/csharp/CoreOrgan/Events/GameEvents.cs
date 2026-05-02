using System;
using Godot;

[GlobalClass]
public sealed partial class GameEvents : Node
{
    public static GameEvents? Instance { get; private set; }

    public event Action<int>? StageChanged;
    public event Action<StringName, Window>? WindowRegistered;
    public event Action<StringName>? WindowCloseRequested;
    public event Action? FinalBossDefeated;
    public event Action<bool>? SaveCompleted;

    public override void _EnterTree()
    {
        Instance = this;
    }

    public override void _ExitTree()
    {
        if (Instance == this)
        {
            Instance = null;
        }
    }

    public static void EmitStageChanged(int stageId) => Instance?.StageChanged?.Invoke(stageId);
    public static void EmitWindowRegistered(StringName windowId, Window window) => Instance?.WindowRegistered?.Invoke(windowId, window);
    public static void EmitWindowCloseRequested(StringName windowId) => Instance?.WindowCloseRequested?.Invoke(windowId);
    public static void EmitFinalBossDefeated() => Instance?.FinalBossDefeated?.Invoke();
    public static void EmitSaveCompleted(bool ok) => Instance?.SaveCompleted?.Invoke(ok);
}
