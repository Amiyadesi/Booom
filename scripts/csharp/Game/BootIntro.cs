using Godot;

[GlobalClass]
public partial class BootIntro : Control
{
    [Signal]
    public delegate void boot_intro_finishedEventHandler();

    [Export]
    public string intro_animation = "intro";

    private AnimationPlayer? _animationPlayer;

    public override void _Ready()
    {
        _animationPlayer = GetNodeOrNull<AnimationPlayer>("AnimationPlayer");
        if (_animationPlayer == null || !_animationPlayer.HasAnimation(intro_animation))
        {
            CallDeferred(MethodName.FinishIntro);
            return;
        }

        _animationPlayer.AnimationFinished += _ => FinishIntro();
        _animationPlayer.Play(intro_animation);
    }

    public void FinishIntro()
    {
        EmitSignal(SignalName.boot_intro_finished);
    }
}
