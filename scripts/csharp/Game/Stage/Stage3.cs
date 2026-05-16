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
    private const string Puzzle3GateUnlockedFlag = "stage3_puzzle3_gate_unlocked";
    private const string CalculatorGateUnlockedFlag = "stage3_calculator_gate_unlocked";
    private const string FinalCompressionReleasedFlag = "stage3_final_compression_released";
    private const string FinalCompressionLoopKey = "stage3_final_compression";
    private const string FinalCompressionPath = "Mechanism/FinalCompression";
    private const string DialogueTriggersPath = "Mechanism/DialogueTriggers";
    private const string Puzzle3WindowAlignPath = "Mechanism/Puzzle3_WindowAlign";
    private const string Puzzle4WindowCalculatorPath = "Mechanism/Puzzle4_WindowCalculator";
    private const string CompressionRespawnPointPath = $"{FinalCompressionPath}/CompressionRespawnPoint";
    private const string Puzzle3ResizeButtonPath = $"{Puzzle3WindowAlignPath}/Puzzle3ResizeButton";
    private const string Puzzle3FrameTriggerPath = $"{Puzzle3WindowAlignPath}/FrameSpawnTrigger";
    private const string Puzzle3WindowAlignTargetPath = $"{Puzzle3WindowAlignPath}/WindowAlignmentGate/WindowAlignTarget";
    private const string CalculatorFrameTriggerPath = $"{Puzzle4WindowCalculatorPath}/CalculatorGateFrameTrigger";
    private const string CalculatorWindowAlignTargetPath = $"{Puzzle4WindowCalculatorPath}/WindowAlignTarget2";
    private const string Stage3CameraPath = "CameraZone/PhantomCamera2D";
    private const string CameraPausePointPath = "CameraPausePoint";
    private const int Puzzle3ResizeToken = -30031;
    private static readonly StringName CalculatorAlignmentZoneId = new("stage3_calculator_align");
    private static readonly StringName Puzzle3AlignmentZoneId = new("stage3_window_align");
    private const float DeathSnarkChance = 0.4f;

    [ExportGroup("Puzzle3 Window Align")]
    [Export] public int puzzle3_resize_left = 80;
    [Export] public int puzzle3_resize_top = 0;
    [Export] public int puzzle3_resize_right = 80;
    [Export] public int puzzle3_resize_bottom = 0;
    [Export(PropertyHint.Range, "0,256,1,suffix:px")] public int puzzle3_alignment_frame_safe_margin = 64;

    [ExportGroup("Final Compression")]
    [Export(PropertyHint.Range, "0.1,30.0,0.1,suffix:s")] public double final_compression_duration_seconds = 24.0;
    [Export(PropertyHint.Range, "1,128,1")] public int final_compression_steps = 48;
    [Export] public Vector2I final_compression_preview_size = new(1920, 1080);
    [Export(PropertyHint.Range, "0.0,3.0,0.05,suffix:s")] public double final_compression_preview_hold_seconds = 0.6;
    [Export] public Vector2 final_compression_camera_follow_offset = new(260.0f, -120.0f);
    [Export(PropertyHint.Range, "0.0,3.0,0.05,suffix:s")] public double final_compression_camera_lock_seconds = 0.45;
    [Export] public int final_compression_left = -480;
    [Export] public int final_compression_top = -390;
    [Export] public int final_compression_right = -480;
    [Export] public int final_compression_bottom = -390;

    private bool _dialogueTriggersConnected;
    private bool _mechanismSignalsConnected;
    private bool _playerDeathConnected;
    private bool _deathDialogueCheckRunning;
    private bool _compressionRespawnOverrideActive;
    private bool _puzzle3ResizeApplied;
    private bool _puzzle3AlignmentFrameVisible;
    private bool _puzzle3Solved;
    private bool _calculatorFrameGenerated;
    private bool _calculatorFrameVisible;
    private bool _calculatorSuccessPending;
    private bool _calculatorSolved;
    private bool _finalCompressionCameraBiasActive;
    private int _finalCompressionWindowToken;
    private int _finalCompressionVersion;
    private Vector2 _stage3CameraRestFollowOffset = Vector2.Zero;
    private Tween? _finalCompressionCameraTween;
    private readonly RandomNumberGenerator _rng = new();
    private bool IsFinalCompressionActive => _finalCompressionWindowToken != 0;

    public override void _Ready()
    {
        _rng.Randomize();
        ConnectDialogueTriggers();
        ConnectMechanismSignals();
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", false);
        SetNodeEnabled($"{FinalCompressionPath}/PressureIndicators", false);
        ClearPuzzle3AlignmentFrame(restoreWindow: true);
        ClearCalculatorAlignmentFrame(restoreWindow: true);
        SetButtonLatched($"{FinalCompressionPath}/CompressionStartTrigger", false);
        SetButtonLatched($"{FinalCompressionPath}/CompressionReleaseSwitch", false);
        SetButtonLatched(Puzzle3ResizeButtonPath, false);
        SetCalculatorButtonsLatched(false);
        UpdateCalculatorReadout(NewEdges());
        ApplySavedStage3PuzzleState();
        RegisterCompressionRespawnProvider();
        ConnectPlayerDeathSignal();
        CallDeferred(nameof(request_stage3_arrival_dialogue));
    }

    public override void exit()
    {
        ClearPuzzle3AlignmentFrame(restoreWindow: true);
        ClearCalculatorAlignmentFrame(restoreWindow: true);
        EndFinalCompressionTemporaryWindowEffect();
        ClearCompressionRespawnProvider();
        base.exit();
    }

    public override void _ExitTree()
    {
        ClearPuzzle3AlignmentFrame(restoreWindow: true);
        ClearCalculatorAlignmentFrame(restoreWindow: true);
        EndFinalCompressionTemporaryWindowEffect();
        ClearCompressionRespawnProvider();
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
        ConnectMechanismTrigger(Puzzle3ResizeButtonPath, OnPuzzle3ResizeButtonPressed);
        ConnectMechanismActivationEnded(Puzzle3ResizeButtonPath, OnPuzzle3ResizeButtonEnded);
        ConnectPuzzle3FrameTrigger();
        ConnectCalculatorFrameTrigger();
        ConnectWindowAlignTarget(Puzzle3WindowAlignTargetPath, OnPuzzle3Aligned);
        ConnectWindowAlignTarget(CalculatorWindowAlignTargetPath, OnPuzzle4Aligned);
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

    private void ConnectMechanismTrigger(string nodePath, Action action)
    {
        var button = GetNodeOrNull<MechanismButton2D>(nodePath);
        if (button == null)
        {
            return;
        }

        button.TriggeredEvent += (_, _) => action();
    }

    private void ConnectMechanismActivationEnded(string nodePath, Action action)
    {
        var button = GetNodeOrNull<MechanismButton2D>(nodePath);
        if (button == null)
        {
            return;
        }

        button.ActivationEndedEvent += _ => action();
    }

    private void ConnectPuzzle3FrameTrigger()
    {
        var area = GetNodeOrNull<Area2D>(Puzzle3FrameTriggerPath);
        if (area == null)
        {
            return;
        }

        area.BodyEntered += OnPuzzle3FrameTriggerEntered;
    }

    private void ConnectCalculatorFrameTrigger()
    {
        var area = GetNodeOrNull<Area2D>(CalculatorFrameTriggerPath);
        if (area == null)
        {
            return;
        }

        area.BodyEntered += OnCalculatorFrameTriggerEntered;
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
            button.TriggeredEvent += (mechanismButton, _) =>
            {
                if (calculator.press_button(capturedButtonId))
                {
                    mechanismButton.set_latched(true);
                }
            };
        }

        calculator.Connect(new StringName("calculation_applied"), Callable.From<Dictionary>(OnCalculatorApplied));
        calculator.Connect(new StringName("calculation_failed"), Callable.From(OnCalculatorFailed));
        calculator.Connect(new StringName("calculation_reset"), Callable.From(OnCalculatorReset));
        calculator.Connect(new StringName("input_changed"), Callable.From<Dictionary, Array<StringName>>(OnCalculatorInputChanged));
        calculator.Connect(new StringName("countdown_changed"), Callable.From<Dictionary, Array<StringName>, double>(OnCalculatorCountdownChanged));
    }

    private void OnFinalCompressionStarted()
    {
        if (IsFinalCompressionActive || GetStageFlag(new StringName(FinalCompressionReleasedFlag), false).AsBool())
        {
            return;
        }

        _finalCompressionWindowToken = (int)GetInstanceId();
        _compressionRespawnOverrideActive = true;
        BeginFinalCompressionCameraBias();
        BeginFinalCompressionCameraLock();
        _ = RunFinalCompressionAsync(++_finalCompressionVersion);

        AudioCues.StartLoop(AudioCue.SqueezePressureLoop, FinalCompressionLoopKey, "", 0.12f);
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.54, 0.18, 0.28);
        SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", true);
        SetNodeEnabled($"{FinalCompressionPath}/PressureIndicators", true);
        SetButtonLatched($"{FinalCompressionPath}/CompressionStartTrigger", true);
        SetButtonLatched($"{FinalCompressionPath}/CompressionReleaseSwitch", false);
        PulseNodeVisual($"{FinalCompressionPath}/CompressionCorridor", new Vector2(1.02f, 0.96f), 0.08, 0.20);
        PulseNodeVisual($"{FinalCompressionPath}/CompressionUnderframe", new Vector2(1.0f, 1.035f), 0.08, 0.24);
    }

    private void OnFinalCompressionReleased()
    {
        SetStageFlag(new StringName(FinalCompressionReleasedFlag), true);
        QuickSaveStage3Progress();
        EndFinalCompressionTemporaryWindowEffect(markReleased: true);
        SetFinalCompressionControlsAvailable(false);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.34, 0.10, 0.22);
        PulseNodeVisual($"{FinalCompressionPath}/CompressionUnderframe", new Vector2(1.015f, 0.98f), 0.06, 0.18);
    }

    private void OnPuzzle3Aligned()
    {
        if (_puzzle3Solved)
        {
            return;
        }

        _puzzle3Solved = true;
        SetStageFlag(new StringName(Puzzle3GateUnlockedFlag), true);
        QuickSaveStage3Progress();
        GetNodeOrNull<Node>($"{Puzzle3WindowAlignPath}/WindowAlignmentGate")?.Call("open");
        SetNodeEnabled($"{Puzzle3WindowAlignPath}/AlignCompleteGlow", true);
        HideAlignmentZone(Puzzle3AlignmentZoneId);
        _puzzle3AlignmentFrameVisible = false;
        CallDeferred(nameof(FinishPuzzle3AlignmentAfterGateSnap));
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.36, 0.10, 0.22);
    }

    public void FinishPuzzle3AlignmentAfterGateSnap()
    {
        ClearPuzzle3AlignmentFrame(restoreWindow: true);
    }

    private void OnPuzzle4Aligned()
    {
        if (_calculatorSolved || !_calculatorSuccessPending)
        {
            return;
        }

        SetStageFlag(new StringName(CalculatorGateUnlockedFlag), true);
        QuickSaveStage3Progress();
        HideAlignmentZone(CalculatorAlignmentZoneId);
        _calculatorFrameVisible = false;
        _calculatorSuccessPending = false;
        _calculatorSolved = true;
        SetNodeEnabled($"{Puzzle4WindowCalculatorPath}/CalculatorGate", false);
        SetNodeEnabled($"{Puzzle4WindowCalculatorPath}/CalculatorCompleteGlow", true);
        SetCalculatorButtonsLatched(true);
        AudioCues.Play(AudioCue.WindowAlignSuccess);
        PulseStageWindowVignette(0.36, 0.10, 0.22);
    }

    private void OnCalculatorApplied(Dictionary edges)
    {
        UpdateCalculatorReadout(edges);
        _calculatorSuccessPending = true;
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.46, 0.14, 0.26);
    }

    private void OnCalculatorInputChanged(Dictionary edges, Array<StringName> pressedButtons)
    {
        UpdateCalculatorReadout(edges, pressedButtons, null);
    }

    private void OnCalculatorCountdownChanged(Dictionary edges, Array<StringName> pressedButtons, double remainingSeconds)
    {
        UpdateCalculatorReadout(edges, pressedButtons, remainingSeconds);
    }

    private Rect2I ResolveCalculatorAlignmentRect()
    {
        var target = GetNodeOrNull<WindowAlignTarget>(CalculatorWindowAlignTargetPath);
        if (target != null)
        {
            return target.target_rect;
        }

        return ResolveWindowBoundsManager()?.get_target_rect() ?? new Rect2I();
    }

    private void OnCalculatorFailed()
    {
        _calculatorSuccessPending = false;
        FlashCalculatorButtonsError();
        SetCalculatorButtonsLatched(false);
        AudioCues.Play(AudioCue.BossPreAttack);
        PulseStageWindowVignette(0.58, 0.16, 0.22);
        PulseNodeVisual($"{Puzzle4WindowCalculatorPath}/CalculatorPanel", new Vector2(1.012f, 0.965f), 0.05, 0.14);
    }

    private void OnCalculatorReset()
    {
        _calculatorSuccessPending = false;
        if (_calculatorFrameGenerated)
        {
            ShowAlignmentZone(CalculatorAlignmentZoneId, ResolveCalculatorAlignmentRect());
            _calculatorFrameVisible = true;
        }
        SetCalculatorButtonsLatched(false);
        UpdateCalculatorReadout(NewEdges());
    }

    private void OnPuzzle3ResizeButtonPressed()
    {
        if (_puzzle3Solved || _puzzle3ResizeApplied)
        {
            return;
        }

        var manager = ResolveWindowBoundsManager();
        if (manager == null)
        {
            return;
        }

        manager.begin_temporary_edges(Puzzle3ResizeEdges(), Puzzle3ResizeToken);
        _puzzle3ResizeApplied = true;
        AudioCues.Play(AudioCue.WindowResize);
        PulseStageWindowVignette(0.34, 0.09, 0.20);
    }

    private void OnPuzzle3ResizeButtonEnded()
    {
        if (!_puzzle3ResizeApplied)
        {
            return;
        }

        ResolveWindowBoundsManager()?.end_temporary_edges(Puzzle3ResizeToken);
        _puzzle3ResizeApplied = false;
    }

    private void OnPuzzle3FrameTriggerEntered(Node2D body)
    {
        if (!BodyIsPlayer(body) || _puzzle3Solved)
        {
            return;
        }

        ShowPuzzle3RandomAlignmentFrame();
    }

    private void ShowPuzzle3RandomAlignmentFrame()
    {
        if (_puzzle3AlignmentFrameVisible)
        {
            return;
        }

        var currentRect = ResolveWindowBoundsManager()?.get_target_rect();
        if (currentRect == null)
        {
            return;
        }

        var frameSize = _puzzle3ResizeApplied
            ? currentRect.Value.Size
            : SizeWithEdges(currentRect.Value.Size, Puzzle3ResizeEdges());
        var frameRect = RandomAlignmentRectWithSize(frameSize);
        var target = GetNodeOrNull<WindowAlignTarget>(Puzzle3WindowAlignTargetPath);
        if (target != null)
        {
            target.target_rect = frameRect;
        }

        ShowAlignmentZone(Puzzle3AlignmentZoneId, frameRect);
        _puzzle3AlignmentFrameVisible = true;
    }

    private void OnCalculatorFrameTriggerEntered(Node2D body)
    {
        if (!BodyIsPlayer(body) || _calculatorSolved)
        {
            return;
        }

        EnsureCalculatorAlignmentFrameVisible();
    }

    private void EnsureCalculatorAlignmentFrameVisible()
    {
        if (_calculatorSolved)
        {
            return;
        }

        if (!_calculatorFrameGenerated)
        {
            var currentRect = ResolveWindowBoundsManager()?.get_target_rect();
            if (currentRect == null)
            {
                return;
            }

            var frameSize = SizeWithEdges(currentRect.Value.Size, ResolveCalculatorSuccessEdges());
            var frameRect = RandomAlignmentRectWithSize(frameSize);
            var target = GetNodeOrNull<WindowAlignTarget>(CalculatorWindowAlignTargetPath);
            if (target != null)
            {
                target.target_rect = frameRect;
            }

            _calculatorFrameGenerated = true;
        }

        ShowAlignmentZone(CalculatorAlignmentZoneId, ResolveCalculatorAlignmentRect());
        _calculatorFrameVisible = true;
    }

    private void ClearCalculatorAlignmentFrame(bool restoreWindow)
    {
        HideAlignmentZone(CalculatorAlignmentZoneId);
        _calculatorFrameGenerated = false;
        _calculatorFrameVisible = false;
        _calculatorSuccessPending = false;
        _calculatorSolved = false;
        if (restoreWindow)
        {
            GetNodeOrNull<WindowCalculator>($"{Puzzle4WindowCalculatorPath}/WindowCalculator")?.restore_current_edges();
        }
    }

    private Rect2I RandomAlignmentRectWithSize(Vector2I size)
    {
        var screen = DisplayServer.ScreenGetUsableRect();
        if (screen.Size == Vector2I.Zero)
        {
            screen = new Rect2I(Vector2I.Zero, new Vector2I(2560, 1440));
        }

        var margin = Mathf.Max(puzzle3_alignment_frame_safe_margin, 0);
        var minX = screen.Position.X + margin;
        var minY = screen.Position.Y + margin;
        var maxX = screen.End.X - size.X - margin;
        var maxY = screen.End.Y - size.Y - margin;
        if (maxX < minX)
        {
            minX = screen.Position.X;
            maxX = screen.Position.X;
        }
        if (maxY < minY)
        {
            minY = screen.Position.Y;
            maxY = screen.Position.Y;
        }

        return new Rect2I(
            new Vector2I(_rng.RandiRange(minX, maxX), _rng.RandiRange(minY, maxY)),
            size);
    }

    private void ClearPuzzle3AlignmentFrame(bool restoreWindow)
    {
        HideAlignmentZone(Puzzle3AlignmentZoneId);
        _puzzle3AlignmentFrameVisible = false;
        if (!restoreWindow || !_puzzle3ResizeApplied)
        {
            return;
        }

        ResolveWindowBoundsManager()?.end_temporary_edges(Puzzle3ResizeToken);
        _puzzle3ResizeApplied = false;
        SetButtonLatched(Puzzle3ResizeButtonPath, false);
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

        RestoreCalculatorPreviewIfPending();
        var shouldKeepCompressionRespawn = IsFinalCompressionActive;
        EndFinalCompressionTemporaryWindowEffect(keepRespawnOverride: shouldKeepCompressionRespawn);
        _deathDialogueCheckRunning = true;
        var stageDeathCount = IncrementStageFlagCounter(StageDeathCountFlag);
        while (player != null && player.Get("is_dead").AsBool())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }

        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        _compressionRespawnOverrideActive = false;
        TryRequestDeathDialogue(stageDeathCount);
        _deathDialogueCheckRunning = false;
    }

    private void TryRequestDeathDialogue(int stageDeathCount)
    {
        // Stage3 death encouragement titles are currently not authored in the dialogue file.
        // Keep this hook quiet until those lines exist, otherwise DialogueManager throws a hard key error.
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

    private void EndFinalCompressionTemporaryWindowEffect(bool markReleased = false, bool keepRespawnOverride = false)
    {
        var wasActive = IsFinalCompressionActive;
        if (!keepRespawnOverride)
        {
            _compressionRespawnOverrideActive = false;
        }
        _finalCompressionVersion++;
        var manager = ResolveWindowBoundsManager();
        if (manager != null && _finalCompressionWindowToken != 0)
        {
            manager.end_temporary_edges(_finalCompressionWindowToken);
        }

        _finalCompressionWindowToken = 0;
        EndFinalCompressionCameraLock();
        EndFinalCompressionCameraBias();
        AudioCues.StopLoop(FinalCompressionLoopKey, 0.12f);
        SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", false);
        SetNodeEnabled($"{FinalCompressionPath}/PressureIndicators", false);
        ResetButton($"{FinalCompressionPath}/CompressionStartTrigger");
        ResetButton($"{FinalCompressionPath}/CompressionReleaseSwitch");
        if (markReleased && wasActive)
        {
            SetFinalCompressionControlsAvailable(false);
        }
    }

    public void reset_final_compression_for_retry()
    {
        EndFinalCompressionTemporaryWindowEffect();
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
        var anchorRect = manager.get_target_rect();
        var previewEdges = FinalCompressionPreviewEdges(anchorRect);
        var finalEdges = FinalCompressionUpperRightSqueezeEdges(anchorRect);
        manager.begin_temporary_edges(previewEdges, _finalCompressionWindowToken);
        var holdSeconds = Math.Max(final_compression_preview_hold_seconds, 0.0);
        if (holdSeconds > 0.0)
        {
            await ToSignal(GetTree().CreateTimer(holdSeconds), SceneTreeTimer.SignalName.Timeout);
        }
        else
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }

        for (var step = 1; step <= steps; step++)
        {
            if (!IsFinalCompressionActive || version != _finalCompressionVersion)
            {
                return;
            }

            var ratio = (float)step / steps;
            manager.begin_temporary_edges(InterpolateEdges(previewEdges, finalEdges, ratio), _finalCompressionWindowToken);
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
        if (GetTree()?.GetFirstNodeInGroup("game") is Game game)
        {
            game.PulseWindowVignette(strength, attackSeconds, releaseSeconds);
        }
    }

    private void PulseNodeVisual(string nodePath, Vector2 targetScale, double attackSeconds, double releaseSeconds)
    {
        if (GetNodeOrNull<Node2D>(nodePath) is not { } node || !IsInsideTree())
        {
            return;
        }

        var restScale = node.Scale;
        var tween = CreateTween();
        tween.TweenProperty(node, Node2D.PropertyName.Scale.ToString(), targetScale, attackSeconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        tween.TweenProperty(node, Node2D.PropertyName.Scale.ToString(), restScale, releaseSeconds)
            .SetTrans(Tween.TransitionType.Back)
            .SetEase(Tween.EaseType.Out);
    }

    private void ForceGameCameraPause(bool paused)
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("force_camera_pause"))
        {
            game.Call("force_camera_pause", paused);
        }
    }

    private void BeginFinalCompressionCameraBias()
    {
        if (_finalCompressionCameraBiasActive)
        {
            return;
        }

        var camera = GetNodeOrNull<Node>(Stage3CameraPath);
        if (camera == null)
        {
            return;
        }

        _stage3CameraRestFollowOffset = camera.Get("follow_offset").AsVector2();
        camera.Set("follow_offset", final_compression_camera_follow_offset);
        _finalCompressionCameraBiasActive = true;
    }

    private void BeginFinalCompressionCameraLock()
    {
        ForceGameCameraPause(true);

        var camera = ResolveGameCamera();
        var pausePoint = GetNodeOrNull<Node2D>(CameraPausePointPath);
        if (camera == null || pausePoint == null)
        {
            return;
        }

        _finalCompressionCameraTween?.Kill();
        _finalCompressionCameraTween = null;
        var duration = Math.Max(final_compression_camera_lock_seconds, 0.0);
        if (!IsInsideTree() || duration <= 0.0)
        {
            camera.GlobalPosition = pausePoint.GlobalPosition;
            return;
        }

        _finalCompressionCameraTween = CreateTween();
        _finalCompressionCameraTween.TweenProperty(camera, "global_position", pausePoint.GlobalPosition, duration)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
    }

    private void EndFinalCompressionCameraLock()
    {
        _finalCompressionCameraTween?.Kill();
        _finalCompressionCameraTween = null;
        ForceGameCameraPause(false);
    }

    private Camera2D? ResolveGameCamera()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game == null || !game.HasMethod("get_game_camera_node"))
        {
            return null;
        }

        return game.Call("get_game_camera_node").AsGodotObject() as Camera2D;
    }

    private void EndFinalCompressionCameraBias()
    {
        if (!_finalCompressionCameraBiasActive)
        {
            return;
        }

        GetNodeOrNull<Node>(Stage3CameraPath)?.Set("follow_offset", _stage3CameraRestFollowOffset);
        _finalCompressionCameraBiasActive = false;
    }

    private Dictionary Puzzle3ResizeEdges()
    {
        return new Dictionary
        {
            ["left"] = puzzle3_resize_left,
            ["top"] = puzzle3_resize_top,
            ["right"] = puzzle3_resize_right,
            ["bottom"] = puzzle3_resize_bottom,
        };
    }

    private Dictionary ResolveCalculatorSuccessEdges()
    {
        var calculator = GetNodeOrNull<WindowCalculator>($"{Puzzle4WindowCalculatorPath}/WindowCalculator");
        return calculator?.get_success_edges() ?? NewEdges();
    }

    private static Vector2I SizeWithEdges(Vector2I baseSize, Dictionary edges)
    {
        return new Vector2I(
            Mathf.Max(1, baseSize.X + EdgeValue(edges, "left") + EdgeValue(edges, "right")),
            Mathf.Max(1, baseSize.Y + EdgeValue(edges, "top") + EdgeValue(edges, "bottom")));
    }

    private Dictionary FinalCompressionPreviewEdges(Rect2I currentRect)
    {
        var widthDelta = final_compression_preview_size.X - currentRect.Size.X;
        var heightDelta = final_compression_preview_size.Y - currentRect.Size.Y;
        var left = Mathf.FloorToInt(widthDelta * 0.5f);
        var top = Mathf.FloorToInt(heightDelta * 0.5f);
        return new Dictionary
        {
            ["left"] = left,
            ["top"] = top,
            ["right"] = widthDelta - left,
            ["bottom"] = heightDelta - top,
        };
    }

    private Dictionary FinalCompressionSqueezeEdges()
    {
        var manager = ResolveWindowBoundsManager();
        return manager != null ? FinalCompressionUpperRightSqueezeEdges(manager.get_target_rect()) : NewEdges();
    }

    private Dictionary FinalCompressionUpperRightSqueezeEdges(Rect2I anchorRect)
    {
        var finalSize = SizeWithEdges(anchorRect.Size, new Dictionary
        {
            ["left"] = final_compression_left,
            ["top"] = final_compression_top,
            ["right"] = final_compression_right,
            ["bottom"] = final_compression_bottom,
        });
        var lost = anchorRect.Size - finalSize;
        var screenTop = ResolveScreenTop();
        var targetRect = new Rect2I(
            new Vector2I(anchorRect.Position.X + lost.X, Math.Max(screenTop, anchorRect.Position.Y - lost.Y)),
            finalSize);
        return EdgesForTargetRect(anchorRect, targetRect);
    }

    private static Dictionary EdgesForTargetRect(Rect2I anchorRect, Rect2I targetRect)
    {
        var left = anchorRect.Position.X - targetRect.Position.X;
        var top = anchorRect.Position.Y - targetRect.Position.Y;
        return new Dictionary
        {
            ["left"] = left,
            ["top"] = top,
            ["right"] = targetRect.Size.X - anchorRect.Size.X - left,
            ["bottom"] = targetRect.Size.Y - anchorRect.Size.Y - top,
        };
    }

    private static int ResolveScreenTop()
    {
        var screenIndex = DisplayServer.WindowGetCurrentScreen();
        return DisplayServer.ScreenGetPosition(screenIndex).Y;
    }

    private static Dictionary InterpolateEdges(Dictionary from, Dictionary to, float ratio)
    {
        ratio = Mathf.Clamp(ratio, 0.0f, 1.0f);
        return new Dictionary
        {
            ["left"] = Mathf.RoundToInt(Mathf.Lerp(EdgeValue(from, "left"), EdgeValue(to, "left"), ratio)),
            ["top"] = Mathf.RoundToInt(Mathf.Lerp(EdgeValue(from, "top"), EdgeValue(to, "top"), ratio)),
            ["right"] = Mathf.RoundToInt(Mathf.Lerp(EdgeValue(from, "right"), EdgeValue(to, "right"), ratio)),
            ["bottom"] = Mathf.RoundToInt(Mathf.Lerp(EdgeValue(from, "bottom"), EdgeValue(to, "bottom"), ratio)),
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

    private static Dictionary NewEdges()
    {
        return new Dictionary
        {
            ["left"] = 0,
            ["top"] = 0,
            ["right"] = 0,
            ["bottom"] = 0,
        };
    }

    private static int EdgeValue(Dictionary edges, string key)
    {
        return edges.TryGetValue(key, out var value) ? value.AsInt32() : 0;
    }

    private void UpdateCalculatorReadout(Dictionary edges)
    {
        UpdateCalculatorReadout(edges, new Array<StringName>(), null);
    }

    private void UpdateCalculatorReadout(Dictionary edges, Array<StringName> pressedButtons, double? remainingSeconds)
    {
        var left = EdgeValue(edges, "left");
        var top = EdgeValue(edges, "top");
        var right = EdgeValue(edges, "right");
        var bottom = EdgeValue(edges, "bottom");
        var width = left + right;
        var height = top + bottom;
        SetLabelText($"{Puzzle4WindowCalculatorPath}/CalculatorPanel/Readout/Hotrizontal", $"横向 {FormatSignedDelta(width)}");
        SetLabelText($"{Puzzle4WindowCalculatorPath}/CalculatorPanel/Readout/Vertical", $"纵向 {FormatSignedDelta(height)}");
    }

    private static string FormatSignedDelta(int value)
    {
        return value >= 0 ? $"+{value}" : value.ToString();
    }

    private void SetLabelText(string nodePath, string text)
    {
        if (GetNodeOrNull<Label>(nodePath) is { } label)
        {
            label.Text = text;
        }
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

    public Vector2 get_phase3_respawn_position(Node2D body)
    {
        if (!IsFinalCompressionActive && !_compressionRespawnOverrideActive)
        {
            return Vector2.Zero;
        }

        return GetNodeOrNull<Node2D>(CompressionRespawnPointPath)?.GlobalPosition ?? Vector2.Zero;
    }

    private void RegisterCompressionRespawnProvider()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("register_phase3_respawn_provider"))
        {
            game.Call("register_phase3_respawn_provider", this);
        }
    }

    private void ClearCompressionRespawnProvider()
    {
        var game = GetTree()?.GetFirstNodeInGroup("game");
        if (game != null && game.HasMethod("clear_phase3_respawn_provider"))
        {
            game.Call("clear_phase3_respawn_provider", this);
        }
    }

    private void RestoreCalculatorPreviewIfPending()
    {
        var calculator = GetNodeOrNull<WindowCalculator>($"{Puzzle4WindowCalculatorPath}/WindowCalculator");
        if (calculator != null && calculator.has_uncommitted_preview())
        {
            calculator.restore_current_edges();
        }
    }

    private void ApplySavedStage3PuzzleState()
    {
        if (GetStageFlag(new StringName(Puzzle3GateUnlockedFlag), false).AsBool())
        {
            _puzzle3Solved = true;
            GetNodeOrNull<Node>($"{Puzzle3WindowAlignPath}/WindowAlignmentGate")?.Call("open");
            SetNodeEnabled($"{Puzzle3WindowAlignPath}/AlignCompleteGlow", true);
            HideAlignmentZone(Puzzle3AlignmentZoneId);
            _puzzle3AlignmentFrameVisible = false;
        }

        if (GetStageFlag(new StringName(CalculatorGateUnlockedFlag), false).AsBool())
        {
            _calculatorSolved = true;
            _calculatorSuccessPending = false;
            _calculatorFrameGenerated = false;
            _calculatorFrameVisible = false;
            SetNodeEnabled($"{Puzzle4WindowCalculatorPath}/CalculatorGate", false);
            SetNodeEnabled($"{Puzzle4WindowCalculatorPath}/CalculatorCompleteGlow", true);
            SetCalculatorButtonsLatched(true);
            HideAlignmentZone(CalculatorAlignmentZoneId);
        }

        if (GetStageFlag(new StringName(FinalCompressionReleasedFlag), false).AsBool())
        {
            EndFinalCompressionTemporaryWindowEffect();
            SetNodeEnabled($"{FinalCompressionPath}/PressureHazards", false);
            SetNodeEnabled($"{FinalCompressionPath}/PressureIndicators", false);
            SetFinalCompressionControlsAvailable(false);
        }
    }

    private void QuickSaveStage3Progress()
    {
        GdAccess.SaveSystem(GetTree())?.Call("quick_save");
    }

    private void SetButtonLatched(string nodePath, bool latched)
    {
        GetNodeOrNull<MechanismButton2D>(nodePath)?.set_latched(latched);
    }

    private void ResetButton(string nodePath)
    {
        GetNodeOrNull<MechanismButton2D>(nodePath)?.reset_button();
    }

    private void SetFinalCompressionControlsAvailable(bool available)
    {
        SetNodeEnabled($"{FinalCompressionPath}/CompressionStartTrigger", available);
        SetNodeEnabled($"{FinalCompressionPath}/CompressionReleaseSwitch", available);
    }

    private void SetCalculatorButtonsLatched(bool latched)
    {
        foreach (var buttonId in new[] { "A", "B", "C", "D", "E" })
        {
            SetButtonLatched($"{Puzzle4WindowCalculatorPath}/Buttons/Button{buttonId}", latched);
        }
    }

    private void FlashCalculatorButtonsError()
    {
        foreach (var buttonId in new[] { "A", "B", "C", "D", "E" })
        {
            GetNodeOrNull<MechanismButton2D>($"{Puzzle4WindowCalculatorPath}/Buttons/Button{buttonId}")?.flash_error();
        }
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
