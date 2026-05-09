using System;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class Stage3 : BaseStage
{
    private const int StageLevelId = 3;
    private const string T01Arrival = "stage3_t01_arrival";
    private const string T03SqueezeFirst = "stage3_t03_squeeze_first";
    private const string T04StandAgain = "stage3_t04_stand_again";
    private const string T05WindowAlign = "stage3_t05_window_align";
    private const string T06Calculator = "stage3_t06_window_calculator";
    private const string D01Die2 = "stage3_d01_die2";
    private const string D01Die3 = "stage3_d01_die3";
    private const string D02Die5Snark = "stage3_d02_die5_snark";
    private const string StageDeathCountFlag = "stage3_death_count";
    private const string FinalCompressionLoopKey = "stage3_final_compression";
    private const string FinalCompressionPath = "Mechanism/FinalCompression";
    private const string DialogueTriggersPath = "Mechanism/DialogueTriggers";
    private const string Puzzle3WindowAlignPath = "Mechanism/Puzzle3_WindowAlign";
    private const string Puzzle4WindowCalculatorPath = "Mechanism/Puzzle4_WindowCalculator";
    private static readonly StringName CalculatorAlignmentZoneId = new("stage3_calculator_align");
    private const float DeathSnarkChance = 0.4f;

    [ExportGroup("Final Compression")]
    [Export(PropertyHint.Range, "0.1,12.0,0.1,suffix:s")] public double final_compression_duration_seconds = 2.4;
    [Export(PropertyHint.Range, "1,64,1")] public int final_compression_steps = 16;
    [Export] public int final_compression_left = -220;
    [Export] public int final_compression_top = -100;
    [Export] public int final_compression_right = -220;
    [Export] public int final_compression_bottom = -90;

    private bool _dialogueTriggersConnected;
    private bool _mechanismSignalsConnected;
    private bool _playerDeathConnected;
    private bool _deathDialogueCheckRunning;
    private bool _finalCompressionActive;
    private int _finalCompressionWindowToken;
    private int _finalCompressionVersion;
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
        SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", false);
        SetNodeEnabled($"{FinalCompressionPath}/SidePath", false);
        ConnectPlayerDeathSignal();
        CallDeferred(nameof(request_stage3_arrival_dialogue));
    }

    public override void exit()
    {
        EndFinalCompressionTemporaryWindowEffect();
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

        ConnectDialogueArea($"{DialogueTriggersPath}/T03_SqueezeFirst", T03SqueezeFirst);
        ConnectDialogueArea($"{DialogueTriggersPath}/T04_StandAgain", T04StandAgain);
        ConnectDialogueArea($"{DialogueTriggersPath}/T05_WindowAlign", T05WindowAlign);
        ConnectDialogueArea($"{DialogueTriggersPath}/T06_Calculator", T06Calculator);
        _dialogueTriggersConnected = true;
    }

    private void ConnectMechanismSignals()
    {
        if (_mechanismSignalsConnected)
        {
            return;
        }

        ConnectMechanismTrigger($"{FinalCompressionPath}/CompressionStartTrigger", OnFinalCompressionStarted);
        ConnectMechanismTrigger($"{FinalCompressionPath}/CompressionReleaseSwitch", OnFinalCompressionReleased);
        ConnectWindowAlignTarget($"{Puzzle3WindowAlignPath}/WindowAlignmentGate/WindowAlignTarget", OnPuzzle3Aligned);
        ConnectWindowAlignTarget($"{Puzzle4WindowCalculatorPath}/WindowAlignTarget2", OnPuzzle4Aligned);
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
        var calculator = GetNodeOrNull<WindowCalculator>($"{Puzzle4WindowCalculatorPath}/WindowCalculator");
        if (calculator == null)
        {
            return;
        }

        foreach (var buttonId in new[] { "A", "B", "C", "D", "E" })
        {
            var button = GetNodeOrNull<MechanismButton2D>($"{Puzzle4WindowCalculatorPath}/Buttons/Button{buttonId}");
            if (button == null)
            {
                continue;
            }

            var capturedButtonId = new StringName(buttonId);
            button.TriggeredEvent += (_, _) => calculator.press_button(capturedButtonId);
        }

        calculator.Connect(new StringName("calculation_applied"), Callable.From<Dictionary>(OnCalculatorApplied));
        calculator.Connect(new StringName("calculation_failed"), Callable.From(OnCalculatorFailed));
        calculator.Connect(new StringName("calculation_reset"), Callable.From(OnCalculatorReset));
    }

    private void OnFinalCompressionStarted()
    {
        if (_finalCompressionActive)
        {
            return;
        }

        _finalCompressionActive = true;
        _finalCompressionWindowToken = (int)GetInstanceId();
        _ = RunFinalCompressionAsync(++_finalCompressionVersion);

        AudioCues.StartLoop(AudioCue.SqueezePressureLoop, FinalCompressionLoopKey, "", 0.12f);
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.54, 0.18, 0.28);
        SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", true);
        SetNodeEnabled($"{FinalCompressionPath}/SidePath", true);
    }

    private void OnFinalCompressionReleased()
    {
        EndFinalCompressionTemporaryWindowEffect();
    }

    private void OnPuzzle3Aligned()
    {
        GetNodeOrNull<Node>($"{Puzzle3WindowAlignPath}/WindowAlignmentGate")?.Call("open");
        SetNodeEnabled($"{Puzzle3WindowAlignPath}/AlignCompleteGlow", true);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.36, 0.10, 0.22);
    }

    private void OnPuzzle4Aligned()
    {
        var calculator = GetNodeOrNull<WindowCalculator>($"{Puzzle4WindowCalculatorPath}/WindowCalculator");
        if (calculator != null)
        {
            calculator.commit_current_edges_permanent();
        }
        HideAlignmentZone(CalculatorAlignmentZoneId);
        SetNodeEnabled($"{Puzzle4WindowCalculatorPath}/CalculatorGate", false);
        SetNodeEnabled($"{Puzzle4WindowCalculatorPath}/CalculatorCompleteGlow", true);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.36, 0.10, 0.22);
    }

    private void OnCalculatorApplied(Dictionary edges)
    {
        var manager = ResolveWindowBoundsManager();
        if (manager != null)
        {
            ShowAlignmentZone(CalculatorAlignmentZoneId, manager.get_target_rect());
        }
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.46, 0.14, 0.26);
    }

    private void OnCalculatorFailed()
    {
        HideAlignmentZone(CalculatorAlignmentZoneId);
        AudioCues.Play(AudioCue.BossPreAttack);
        PulseStageWindowVignette(0.58, 0.16, 0.22);
    }

    private void OnCalculatorReset()
    {
        HideAlignmentZone(CalculatorAlignmentZoneId);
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

        EndFinalCompressionTemporaryWindowEffect();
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

    private WindowBoundsManager? ResolveWindowBoundsManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
    }

    private void EndFinalCompressionTemporaryWindowEffect()
    {
        _finalCompressionActive = false;
        _finalCompressionVersion++;
        var manager = ResolveWindowBoundsManager();
        if (manager != null && _finalCompressionWindowToken != 0)
        {
            manager.end_temporary_edges(_finalCompressionWindowToken);
        }

        _finalCompressionWindowToken = 0;
        AudioCues.StopLoop(FinalCompressionLoopKey, 0.12f);
        SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", false);
        SetNodeEnabled($"{FinalCompressionPath}/SidePath", false);
    }

    private async Task RunFinalCompressionAsync(int version)
    {
        var manager = ResolveWindowBoundsManager();
        if (manager == null)
        {
            return;
        }

        var steps = Mathf.Max(final_compression_steps, 1);
        var waitSeconds = Math.Max(final_compression_duration_seconds, 0.0) / steps;
        var finalEdges = FinalCompressionSqueezeEdges();
        for (var step = 1; step <= steps; step++)
        {
            if (!_finalCompressionActive || version != _finalCompressionVersion)
            {
                return;
            }

            var ratio = (float)step / steps;
            manager.begin_temporary_edges(ScaleEdges(finalEdges, ratio), _finalCompressionWindowToken);
            if (waitSeconds > 0.0)
            {
                await ToSignal(GetTree().CreateTimer(waitSeconds), SceneTreeTimer.SignalName.Timeout);
            }
            else
            {
                await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            }
        }
    }

    private void PulseStageWindowVignette(double strength, double attackSeconds, double releaseSeconds)
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("PulseWindowVignette"))
        {
            game.Call("PulseWindowVignette", strength, attackSeconds, releaseSeconds);
        }
    }

    private Dictionary FinalCompressionSqueezeEdges()
    {
        return new Dictionary
        {
            ["left"] = final_compression_left,
            ["top"] = final_compression_top,
            ["right"] = final_compression_right,
            ["bottom"] = final_compression_bottom,
        };
    }

    private static Dictionary ScaleEdges(Dictionary edges, float ratio)
    {
        return new Dictionary
        {
            ["left"] = Mathf.RoundToInt(edges["left"].AsInt32() * ratio),
            ["top"] = Mathf.RoundToInt(edges["top"].AsInt32() * ratio),
            ["right"] = Mathf.RoundToInt(edges["right"].AsInt32() * ratio),
            ["bottom"] = Mathf.RoundToInt(edges["bottom"].AsInt32() * ratio),
        };
    }

    private WindowManager? ResolveWindowManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
    }

    private void ShowAlignmentZone(StringName zoneId, Rect2I rect)
    {
        ResolveWindowManager()?.show_alignment_zone(zoneId, rect);
    }

    private void HideAlignmentZone(StringName zoneId)
    {
        ResolveWindowManager()?.hide_alignment_zone(zoneId);
    }

    private void SetNodeEnabled(string nodePath, bool enabled)
    {
        var node = GetNodeOrNull<Node>(nodePath);
        if (node == null)
        {
            return;
        }

        if (node.HasMethod("set_enabled"))
        {
            node.Call("set_enabled", enabled);
            return;
        }

        if (node is CanvasItem canvasItem)
        {
            canvasItem.Visible = enabled;
        }

        if (node is Area2D area)
        {
            area.SetDeferred(Area2D.PropertyName.Monitoring, enabled);
            area.SetDeferred(Area2D.PropertyName.Monitorable, enabled);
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
