using System;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class Stage3 : BaseStage
{
    private const int StageLevelId = 3;
    private const string T01Arrival = "stage3_t01_arrival";
    private const string T02WindowExpandUnlock = "stage3_t02_window_expand_unlock";
    private const string T03SqueezeFirst = "stage3_t03_squeeze_first";
    private const string T04StandAgain = "stage3_t04_stand_again";
    private const string T05WindowAlign = "stage3_t05_window_align";
    private const string T06Calculator = "stage3_t06_window_calculator";
    private const string D01Die2 = "stage3_d01_die2";
    private const string D01Die3 = "stage3_d01_die3";
    private const string D02Die5Snark = "stage3_d02_die5_snark";
    private const string WindowExpandUnlockedFlag = "window_expand_unlocked";
    private const string StageDeathCountFlag = "stage3_death_count";
    private const string Stage3SqueezeLoopKey = "stage3_puzzle1_squeeze";
    private const float DeathSnarkChance = 0.4f;

    private bool _dialogueTriggersConnected;
    private bool _mechanismSignalsConnected;
    private bool _playerDeathConnected;
    private bool _deathDialogueCheckRunning;
    private bool _puzzle1WindowSqueezeActive;
    private int _puzzle1WindowToken;
    private readonly RandomNumberGenerator _rng = new();

    public override void _Ready()
    {
        _rng.Randomize();
        ConnectDialogueTriggers();
        ConnectMechanismSignals();
        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        if (IsWindowExpandUnlocked())
        {
            UnlockWindowExpandOnPlayer();
        }

        UpdateAbilityUnlockVisibility();
        ConnectPlayerDeathSignal();
        CallDeferred(nameof(request_stage3_arrival_dialogue));
    }

    public override void exit()
    {
        EndPuzzle1TemporaryWindowEffect();
        base.exit();
    }

    public void request_stage3_arrival_dialogue()
    {
        RequestStage3DialogueOnce(T01Arrival);
    }

    private void ConnectDialogueTriggers()
    {
        if (_dialogueTriggersConnected)
        {
            return;
        }

        ConnectDialogueArea("DialogueTriggers/T03_SqueezeFirst", T03SqueezeFirst);
        ConnectDialogueArea("DialogueTriggers/T04_StandAgain", T04StandAgain);
        ConnectDialogueArea("DialogueTriggers/T05_WindowAlign", T05WindowAlign);
        ConnectDialogueArea("DialogueTriggers/T06_Calculator", T06Calculator);
        _dialogueTriggersConnected = true;
    }

    private void ConnectMechanismSignals()
    {
        if (_mechanismSignalsConnected)
        {
            return;
        }

        var abilityUnlockZone = GetNodeOrNull<Area2D>("AbilityUnlockZone");
        if (abilityUnlockZone != null)
        {
            abilityUnlockZone.BodyEntered += OnAbilityUnlockBodyEntered;
        }

        ConnectMechanismTrigger("Puzzle1_WindowExpand/TriggerButton", OnPuzzle1Triggered);
        ConnectMechanismTrigger("Puzzle1_WindowExpand/ReleaseButton", OnPuzzle1Released);
        ConnectWindowAlignTarget("Puzzle3_WindowAlign/WindowAlignTarget", OnPuzzle3Aligned);
        ConnectWindowAlignTarget("Puzzle4_WindowCalculator/WindowAlignTarget2", OnPuzzle4Aligned);
        ConnectCalculatorButtons();
        _mechanismSignalsConnected = true;
    }

    private void ConnectDialogueArea(string nodePath, string title)
    {
        var area = GetNodeOrNull<Area2D>(nodePath);
        if (area == null)
        {
            return;
        }

        area.BodyEntered += body => OnDialogueAreaEntered(body, title);
    }

    private void OnDialogueAreaEntered(Node2D body, string title)
    {
        if (!BodyIsPlayer(body))
        {
            return;
        }

        RequestStage3DialogueOnce(title);
    }

    private void OnDialogueFinished(string title)
    {
    }

    private void OnAbilityUnlockBodyEntered(Node2D body)
    {
        if (!BodyIsPlayer(body) || IsWindowExpandUnlocked())
        {
            return;
        }

        SetStageFlag(new StringName(WindowExpandUnlockedFlag), true);
        UnlockWindowExpandOnPlayer();
        UpdateAbilityUnlockVisibility();
        AudioCues.Play(AudioCue.Checkpoint);
        PulseStageWindowVignette(0.42, 0.12, 0.25);
        RequestStage3DialogueOnce(T02WindowExpandUnlock);
    }

    private void ConnectMechanismTrigger(string nodePath, Action action)
    {
        var button = GetNodeOrNull<MechanismButton2D>(nodePath);
        if (button == null)
        {
            return;
        }

        button.TriggeredEvent += (_, _) => action();
    }

    private void ConnectWindowAlignTarget(string nodePath, Action action)
    {
        var target = GetNodeOrNull<WindowAlignTarget>(nodePath);
        if (target == null)
        {
            return;
        }

        target.aligned += () => action();
    }

    private void ConnectCalculatorButtons()
    {
        var calculator = GetNodeOrNull<WindowCalculator>("Puzzle4_WindowCalculator/WindowCalculator");
        if (calculator == null)
        {
            return;
        }

        foreach (var buttonId in new[] { "A", "B", "C", "D", "E" })
        {
            var button = GetNodeOrNull<MechanismButton2D>($"Puzzle4_WindowCalculator/Buttons/Button{buttonId}");
            if (button == null)
            {
                continue;
            }

            var capturedButtonId = new StringName(buttonId);
            button.TriggeredEvent += (_, _) => calculator.press_button(capturedButtonId);
        }

        calculator.Connect(new StringName("calculation_applied"), Callable.From<Dictionary>(OnCalculatorApplied));
        calculator.Connect(new StringName("calculation_failed"), Callable.From(OnCalculatorFailed));
    }

    private void OnPuzzle1Triggered()
    {
        if (_puzzle1WindowSqueezeActive)
        {
            return;
        }

        _puzzle1WindowSqueezeActive = true;
        var manager = ResolveWindowBoundsManager();
        if (manager != null)
        {
            _puzzle1WindowToken = manager.begin_temporary_edges(Puzzle1SqueezeEdges(), (int)GetInstanceId());
        }

        AudioCues.StartLoop(AudioCue.SqueezePressureLoop, Stage3SqueezeLoopKey, "", 0.12f);
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.54, 0.18, 0.28);
        SetNodeEnabled("Puzzle1_WindowExpand/FrontSpikes", true);
        SetNodeEnabled("Puzzle1_WindowExpand/SidePath", true);
    }

    private void OnPuzzle1Released()
    {
        EndPuzzle1TemporaryWindowEffect();
    }

    private void OnPuzzle3Aligned()
    {
        SetNodeEnabled("Puzzle3_WindowAlign/AlignGate", false);
        SetNodeEnabled("Puzzle3_WindowAlign/AlignCompleteGlow", true);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.36, 0.10, 0.22);
    }

    private void OnPuzzle4Aligned()
    {
        SetNodeEnabled("Puzzle4_WindowCalculator/CalculatorGate", false);
        SetNodeEnabled("Puzzle4_WindowCalculator/CalculatorCompleteGlow", true);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.36, 0.10, 0.22);
    }

    private void OnCalculatorApplied(Dictionary edges)
    {
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.46, 0.14, 0.26);
    }

    private void OnCalculatorFailed()
    {
        AudioCues.Play(AudioCue.BossPreAttack);
        PulseStageWindowVignette(0.58, 0.16, 0.22);
    }

    private void ConnectPlayerDeathSignal()
    {
        if (player == null || _playerDeathConnected || !player.HasSignal("died"))
        {
            return;
        }

        var callable = Callable.From(OnPlayerDied);
        if (!player.IsConnected("died", callable))
        {
            player.Connect("died", callable);
        }
        _playerDeathConnected = true;
    }

    private async void OnPlayerDied()
    {
        if (_deathDialogueCheckRunning)
        {
            return;
        }

        EndPuzzle1TemporaryWindowEffect();
        _deathDialogueCheckRunning = true;
        var stageDeathCount = IncrementStageFlagCounter(StageDeathCountFlag);
        while (player != null && player.Get("is_dead").AsBool())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }

        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        TryRequestDeathDialogue(stageDeathCount);
        _deathDialogueCheckRunning = false;
    }

    private void TryRequestDeathDialogue(int stageDeathCount)
    {
        if (stageDeathCount == 2)
        {
            RequestStage3DialogueOnce(D01Die2);
            return;
        }

        if (stageDeathCount == 3)
        {
            RequestStage3DialogueOnce(D01Die3);
            return;
        }

        if (stageDeathCount > 5 && _rng.Randf() <= DeathSnarkChance)
        {
            RequestStage3Dialogue(D02Die5Snark, rememberOnce: false);
        }
    }

    private bool RequestStage3DialogueOnce(string title)
    {
        return RequestStage3Dialogue(title, rememberOnce: true);
    }

    private bool RequestStage3Dialogue(string title, bool rememberOnce)
    {
        if (rememberOnce && HasDialogueSeen(title))
        {
            return false;
        }

        if (dialogue_resource == null)
        {
            GD.PushWarning("Stage3: dialogue_resource is not assigned.");
            return false;
        }

        if (rememberOnce)
        {
            SetStageFlag(DialogueSeenFlag(title), true);
        }
        EmitSignal(SignalName.dialogue_requested, dialogue_resource, title);
        return true;
    }

    private bool HasDialogueSeen(string title)
    {
        return GetStageFlag(DialogueSeenFlag(title), false).AsBool();
    }

    private static StringName DialogueSeenFlag(string title)
    {
        return new StringName($"dialogue_seen_{title}");
    }

    private Variant GetStageFlag(StringName flag, Variant defaultValue)
    {
        var levelModule = GdAccess.LevelModule;
        return levelModule != null
            ? levelModule.Call("get_stage_flag", StageLevelId, flag, defaultValue)
            : defaultValue;
    }

    private void SetStageFlag(StringName flag, Variant value)
    {
        GdAccess.LevelModule?.Call("set_stage_flag", StageLevelId, flag, value);
    }

    private int IncrementStageFlagCounter(string flag)
    {
        var nextValue = GetStageFlag(new StringName(flag), 0).AsInt32() + 1;
        SetStageFlag(new StringName(flag), nextValue);
        return nextValue;
    }

    private bool IsWindowExpandUnlocked()
    {
        if (GetStageFlag(new StringName(WindowExpandUnlockedFlag), false).AsBool())
        {
            return true;
        }

        var playerModule = GdAccess.PlayerModule;
        if (playerModule == null)
        {
            return false;
        }

        var customVariant = playerModule.Get("custom");
        if (customVariant.VariantType != Variant.Type.Dictionary)
        {
            return false;
        }

        var custom = customVariant.AsGodotDictionary();
        return custom.TryGetValue(WindowExpandUnlockedFlag, out var value) && value.AsBool();
    }

    private void UnlockWindowExpandOnPlayer()
    {
        player?.unlock_window_expand();
        if (player != null)
        {
            return;
        }

        var playerModule = GdAccess.PlayerModule;
        var custom = playerModule?.Get("custom").AsGodotDictionary() ?? new Dictionary();
        custom[WindowExpandUnlockedFlag] = true;
        playerModule?.Set("custom", custom);
    }

    private void UpdateAbilityUnlockVisibility()
    {
        SetNodeEnabled("AbilityUnlockZone", !IsWindowExpandUnlocked());
    }

    private WindowBoundsManager? ResolveWindowBoundsManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
    }

    private void EndPuzzle1TemporaryWindowEffect()
    {
        _puzzle1WindowSqueezeActive = false;
        var manager = ResolveWindowBoundsManager();
        if (manager != null && _puzzle1WindowToken != 0)
        {
            manager.end_temporary_edges(_puzzle1WindowToken);
        }

        _puzzle1WindowToken = 0;
        AudioCues.StopLoop(Stage3SqueezeLoopKey, 0.12f);
        SetNodeEnabled("Puzzle1_WindowExpand/FrontSpikes", false);
    }

    private void PulseStageWindowVignette(double strength, double attackSeconds, double releaseSeconds)
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("PulseWindowVignette"))
        {
            game.Call("PulseWindowVignette", strength, attackSeconds, releaseSeconds);
        }
    }

    private static Dictionary Puzzle1SqueezeEdges()
    {
        return new Dictionary
        {
            ["left"] = -220,
            ["top"] = -100,
            ["right"] = -220,
            ["bottom"] = -90,
        };
    }

    private void SetNodeEnabled(string nodePath, bool enabled)
    {
        var node = GetNodeOrNull<Node>(nodePath);
        if (node == null)
        {
            return;
        }

        if (node is CanvasItem canvasItem)
        {
            canvasItem.Visible = enabled;
        }

        if (node is Area2D area)
        {
            area.Monitoring = enabled;
            area.Monitorable = enabled;
        }

        node.ProcessMode = enabled ? ProcessModeEnum.Inherit : ProcessModeEnum.Disabled;
        SetCollisionEnabledRecursive(node, enabled);
    }

    private static void SetCollisionEnabledRecursive(Node node, bool enabled)
    {
        foreach (var child in node.GetChildren())
        {
            if (child is CollisionShape2D shape)
            {
                shape.SetDeferred(CollisionShape2D.PropertyName.Disabled, !enabled);
            }

            SetCollisionEnabledRecursive(child, enabled);
        }
    }

    private bool BodyIsPlayer(Node body)
    {
        return body == player || body.IsInGroup("player") || body.Name == "PlayerComponent";
    }
}
