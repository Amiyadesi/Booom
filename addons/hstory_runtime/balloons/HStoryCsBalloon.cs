using Godot;
using Godot.Collections;
using DialogueManagerRuntime;
using System.Threading.Tasks;

[GlobalClass]
public partial class HStoryCsBalloon : CanvasLayer
{
    [Export] public Resource? DialogueResource { get; set; }
    [Export] public string StartFromTitle { get; set; } = "";
    [Export] public bool AutoStart { get; set; } = false;
    [Export] public bool WillBlockOtherInput { get; set; } = true;
    [Export] public string NextAction { get; set; } = "ui_accept";
    [Export] public string SkipAction { get; set; } = "ui_cancel";

    private Control _frame = null!;
    private Control _balloon = null!;
    private RichTextLabel _characterLabel = null!;
    private RichTextLabel _dialogueLabel = null!;
    private Control _responsesMenu = null!;
    private Button _continueButton = null!;
    private Timer _mutationCooldown = null!;
    private Array<Variant> _temporaryStates = new();
    private DialogueLine? _currentLine;
    private bool _isWaitingForInput;
    private bool _willHideBalloon;

    public override void _Ready()
    {
        _frame = GetNode<Control>("HStoryBalloonFrame");
        _balloon = GetNode<Control>("HStoryBalloonFrame/Balloon");
        _characterLabel = GetNode<RichTextLabel>("HStoryBalloonFrame/Balloon/Margin/VBox/CharacterLabel");
        _dialogueLabel = GetNode<RichTextLabel>("HStoryBalloonFrame/Balloon/Margin/VBox/DialogueLabel");
        _responsesMenu = GetNode<Control>("HStoryBalloonFrame/Balloon/Margin/VBox/ResponsesMenu");
        _continueButton = GetNode<Button>("HStoryBalloonFrame/Balloon/Margin/VBox/ContinueButton");
        _mutationCooldown = new Timer { OneShot = true };

        _balloon.GuiInput += OnBalloonGuiInput;
        _continueButton.Pressed += Continue;
        _mutationCooldown.Timeout += OnMutationCooldownTimeout;
        AddChild(_mutationCooldown);
        _responsesMenu.Set("next_action", NextAction);
        _responsesMenu.Connect("response_selected", Callable.From((DialogueResponse response) =>
        {
            _ = NextAsync(response.NextId);
        }));
        DialogueManager.Mutated += OnMutated;

        HideBalloon();

        if (AutoStart && DialogueResource != null)
        {
            Start();
        }
    }

    public override void _ExitTree()
    {
        DialogueManager.Mutated -= OnMutated;
    }

    public override void _UnhandledInput(InputEvent @event)
    {
        if (WillBlockOtherInput && _currentLine != null)
        {
            GetViewport().SetInputAsHandled();
        }
    }

    public override async void _Notification(int what)
    {
        if (what != NotificationTranslationChanged || _currentLine == null || DialogueResource == null)
        {
            return;
        }

        var visibleRatio = _dialogueLabel.VisibleRatio;
        _currentLine = await DialogueManager.GetNextDialogueLine(DialogueResource, _currentLine.Id, _temporaryStates);
        ApplyLine(_currentLine);
        if (visibleRatio < 1.0f)
        {
            _dialogueLabel.Call("skip_typing");
        }
    }

    public void Start(Resource? dialogueResource = null, string title = "", Array<Variant>? extraGameStates = null)
    {
        _ = StartAsync(dialogueResource, title, extraGameStates);
    }

    public void start_demo()
    {
        _ = StartAsync(DialogueResource, StartFromTitle, null);
    }

    private async Task StartAsync(Resource? dialogueResource = null, string title = "", Array<Variant>? extraGameStates = null)
    {
        if (dialogueResource != null)
        {
            DialogueResource = dialogueResource;
        }

        if (!string.IsNullOrEmpty(title))
        {
            StartFromTitle = title;
        }

        if (DialogueResource == null)
        {
            GD.PushError("HStoryCsBalloon: DialogueResource is required.");
            return;
        }

        BindRuntimeHost();
        _temporaryStates = new Array<Variant> { this };
        if (extraGameStates != null)
        {
            foreach (Variant state in extraGameStates)
            {
                _temporaryStates.Add(state);
            }
        }

        _currentLine = await DialogueManager.GetNextDialogueLine(DialogueResource, StartFromTitle, _temporaryStates);
        ApplyLine(_currentLine);
    }

    public void Next(string nextId = "")
    {
        _ = NextAsync(nextId);
    }

    private async Task NextAsync(string nextId = "")
    {
        if (DialogueResource == null)
        {
            HideBalloon(true);
            return;
        }

        _currentLine = await DialogueManager.GetNextDialogueLine(DialogueResource, nextId, _temporaryStates);
        ApplyLine(_currentLine);
    }

    public void ForceEnd()
    {
        _currentLine = null;
        _temporaryStates.Clear();
        HideBalloon(true);
    }

    public void force_end()
    {
        ForceEnd();
    }

    public void force_end_demo()
    {
        ForceEnd();
    }

    private async void ApplyLine(DialogueLine? line)
    {
        _currentLine = line;
        _isWaitingForInput = false;
        _responsesMenu.Hide();
        _continueButton.Hide();

        if (line == null)
        {
            HideBalloon(true);
            return;
        }

        _mutationCooldown.Stop();
        _willHideBalloon = false;
        _characterLabel.Text = string.IsNullOrEmpty(line.Character) ? "" : Tr(line.Character, "dialogue");
        _characterLabel.Visible = !string.IsNullOrEmpty(_characterLabel.Text);
        _dialogueLabel.Hide();
        _dialogueLabel.Set("dialogue_line", line);
        _responsesMenu.Set("responses", line.Responses);

        Show();
        _frame.Show();
        _balloon.Show();
        _dialogueLabel.Show();

        if (!string.IsNullOrEmpty(line.Text))
        {
            _dialogueLabel.Call("type_out");
            await ToSignal(_dialogueLabel, "finished_typing");
        }

        if (line.Responses.Count > 0)
        {
            _responsesMenu.Show();
        }
        else if (!string.IsNullOrEmpty(line.Time))
        {
            if (!float.TryParse(line.Time, out var seconds) || seconds <= 0.0f)
            {
                seconds = line.Text.Length * 0.02f;
            }
            await ToSignal(GetTree().CreateTimer(seconds), SceneTreeTimer.SignalName.Timeout);
            _ = NextAsync(line.NextId);
        }
        else
        {
            _isWaitingForInput = true;
            _continueButton.Show();
            _balloon.GrabFocus();
        }
    }

    private void Continue()
    {
        if (_currentLine == null)
        {
            return;
        }

        if ((bool)_dialogueLabel.Get("is_typing"))
        {
            _dialogueLabel.Call("skip_typing");
        }
        else if (_isWaitingForInput)
        {
            _ = NextAsync(_currentLine.NextId);
        }
    }

    private void OnBalloonGuiInput(InputEvent @event)
    {
        if (_currentLine == null)
        {
            return;
        }

        if ((bool)_dialogueLabel.Get("is_typing"))
        {
            var mouseClicked = @event is InputEventMouseButton mouse
                && mouse.ButtonIndex == MouseButton.Left
                && mouse.IsPressed();
            if (mouseClicked || @event.IsActionPressed(SkipAction))
            {
                GetViewport().SetInputAsHandled();
                _dialogueLabel.Call("skip_typing");
                return;
            }
        }

        if (!_isWaitingForInput || _currentLine.Responses.Count > 0)
        {
            return;
        }

        var mouseNext = @event is InputEventMouseButton nextMouse
            && nextMouse.ButtonIndex == MouseButton.Left
            && nextMouse.IsPressed();
        if (mouseNext || @event.IsActionPressed(NextAction))
        {
            GetViewport().SetInputAsHandled();
            _ = NextAsync(_currentLine.NextId);
        }
    }

    private void HideBalloon(bool clearHints = false)
    {
        _balloon.Hide();
        _frame.Hide();
        Hide();
        if (clearHints)
        {
            ClearRuntimeHints();
        }
    }

    private void BindRuntimeHost()
    {
        GetNodeOrNull<Node>("/root/HStoryRuntime")?.Call("set_dialogue_host", this);
    }

    private void ClearRuntimeHints()
    {
        var runtime = GetNodeOrNull<Node>("/root/HStoryRuntime");
        if (runtime != null && runtime.HasMethod("clear_hints"))
        {
            runtime.Call("clear_hints");
        }
    }

    private void OnMutated(Dictionary mutation)
    {
        if (mutation.ContainsKey("is_inline") && mutation["is_inline"].AsBool())
        {
            return;
        }

        _isWaitingForInput = false;
        _willHideBalloon = true;
        _mutationCooldown.Start(0.1f);
    }

    private void OnMutationCooldownTimeout()
    {
        if (!_willHideBalloon)
        {
            return;
        }

        _willHideBalloon = false;
        if (GodotObject.IsInstanceValid(_balloon))
        {
            _balloon.Hide();
        }
    }
}
