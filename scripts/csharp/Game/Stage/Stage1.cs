using System.Threading.Tasks;
using Godot;

[GlobalClass]
public partial class Stage1 : BaseStage
{
    private static readonly StringName WalkEdgeCheckpointId = new("walk_edge");
    private const int StageLevelId = 1;
    private const string StartDialogueTitle = "start";
    private const string WalkEdgeDialogueTitle = "walk_edge";
    private const int IntroAnimationPriority = 80;

    private Node? _phantomCamera2D;
    private Area2D? _walkEdgeArea;
    private Marker2D? _aniMarkPoint;
    private bool _walkEdgeDialogueActive;
    private bool _firstEntryDialogueActive;

    public override void _Ready()
    {
        _phantomCamera2D = GetNodeOrNull<Node>("CameraZone/PhantomCamera2D");
        _walkEdgeArea = GetNodeOrNull<Area2D>("Mechanism/WalkEdgeArea");
        _aniMarkPoint = GetNodeOrNull<Marker2D>("AniMarkPoint");

        if (_walkEdgeArea != null)
        {
            _walkEdgeArea.BodyEntered += OnWalkEdgeEntered;
        }

        Connect(SignalName.dialogue_finished, Callable.From<string>(OnDialogueFinished));
    }

    public override void enter(StringName spawnDoorId, bool restoreSavedPosition)
    {
        base.enter(spawnDoorId, restoreSavedPosition);
        if (player != null)
        {
            _phantomCamera2D?.Set("follow_target", player);
        }
        if (GdAccess.LevelModule?.Call("has_seen_stage_intro", StageLevelId).AsBool() != true)
        {
            _ = RunFirstEntrySequenceAsync();
        }
    }

    public void start_ani()
    {
        PlayPlayerAnimation(new StringName("start"), IntroAnimationPriority, true);
    }

    private async Task RunFirstEntrySequenceAsync()
    {
        _firstEntryDialogueActive = true;
        SetPlayerCanPause(false);
        SetPlayerInputEnabled(false);
        SetPlayerGravityEnabled(false);
        if (player != null && _aniMarkPoint != null)
        {
            player.GlobalPosition = _aniMarkPoint.GlobalPosition;
            player.Set("velocity", Vector2.Zero);
        }

        if (PlayPlayerAnimation(new StringName("start"), IntroAnimationPriority, true))
        {
            var animationComponent = GetPlayerAnimationComponent();
            if (animationComponent != null)
            {
                await ToSignal(animationComponent, "animation_finished");
            }
        }

        SetPlayerGravityEnabled(true);
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, StartDialogueTitle);
        }
    }

    private void OnWalkEdgeEntered(Node2D body)
    {
        if (body != player)
        {
            return;
        }

        CallDeferred(MethodName.try_request_walk_edge_dialogue);
    }

    public void try_request_walk_edge_dialogue()
    {
        if (_walkEdgeDialogueActive)
        {
            return;
        }

        if (GdAccess.LevelModule?.Call("get_checkpoint_trigger_count", StageLevelId, WalkEdgeCheckpointId).AsInt32() != 1)
        {
            return;
        }

        _walkEdgeDialogueActive = true;
        player?.Call("freeze");
        SetPlayerCanPause(false);
        if (dialogue_resource != null)
        {
            EmitSignal(SignalName.dialogue_requested, dialogue_resource, WalkEdgeDialogueTitle);
        }
    }

    private void OnDialogueFinished(string title)
    {
        switch (title)
        {
            case StartDialogueTitle:
                FinishFirstEntryDialogue();
                break;
            case WalkEdgeDialogueTitle:
                FinishWalkEdgeDialogue();
                break;
        }
    }

    private void FinishFirstEntryDialogue()
    {
        if (!_firstEntryDialogueActive)
        {
            return;
        }

        _firstEntryDialogueActive = false;
        GdAccess.LevelModule?.Call("mark_stage_intro_seen", StageLevelId);
        SetPlayerCanPause(true);
        SetPlayerInputEnabled(true);
    }

    private void FinishWalkEdgeDialogue()
    {
        _walkEdgeDialogueActive = false;
        SetPlayerCanPause(true);
        player?.Call("set_paused", false);
    }

    private bool PlayPlayerAnimation(StringName animationName, int priority, bool force)
    {
        return GetPlayerAnimationComponent()?.Call("play", animationName, priority, force).AsBool() == true;
    }

    private GodotObject? GetPlayerAnimationComponent()
    {
        return player?.Get("animation_component").AsGodotObject();
    }

    private void SetPlayerCanPause(bool enabled)
    {
        player?.Set("can_pause", enabled);
    }

    private void SetPlayerInputEnabled(bool enabled)
    {
        SetPlayerComponentEnabled("res://scenes/ComponentOrgan/Movement/input_component.gd", enabled);
    }

    private void SetPlayerGravityEnabled(bool enabled)
    {
        SetPlayerComponentEnabled("res://scenes/ComponentOrgan/Movement/gravity_component.gd", enabled);
    }

    private void SetPlayerComponentEnabled(string scriptPath, bool enabled)
    {
        if (player == null)
        {
            return;
        }

        var script = GD.Load<Script>(scriptPath);
        var component = player.Call("get_component", script).AsGodotObject();
        component?.Set("enabled", enabled);
    }
}
