using System;
using Godot;

[GlobalClass]
public partial class ManagedWindowController : Node
{
    [Signal]
    public delegate void rect_changedEventHandler(Rect2I rect);

    public event Action<Rect2I>? RectChanged;

    public StringName window_id = new("");
    public Window? managed_window;

    private Rect2I _baseRect = new(Vector2I.Zero, new Vector2I(1280, 720));
    private Tween? _activeTween;
    private Tween? _shakeTween;

    public void Configure(StringName nextWindowId, Window nextWindow)
    {
        configure(nextWindowId, nextWindow);
    }

    public void configure(StringName nextWindowId, Window nextWindow)
    {
        window_id = nextWindowId;
        managed_window = nextWindow;
        capture_base_rect();
    }

    public void capture_base_rect() => capture_base_rect(Variant.CreateFrom(managed_window?.Position ?? Vector2I.Zero), Variant.CreateFrom(managed_window?.Size ?? new Vector2I(1280, 720)));

    public void capture_base_rect(Variant positionOverride, Variant sizeOverride)
    {
        if (managed_window == null)
        {
            return;
        }

        var nextPosition = positionOverride.VariantType == Variant.Type.Vector2I ? positionOverride.AsVector2I() : managed_window.Position;
        var nextSize = sizeOverride.VariantType == Variant.Type.Vector2I ? sizeOverride.AsVector2I() : managed_window.Size;
        _baseRect = new Rect2I(nextPosition, nextSize);
    }

    public Rect2I get_base_rect() => _baseRect;

    public Tween? animate_rect(Rect2I rect, double duration = 0.22, Tween.TransitionType trans = Tween.TransitionType.Cubic, Tween.EaseType ease = Tween.EaseType.Out)
    {
        if (managed_window == null)
        {
            return null;
        }

        if (_activeTween != null && _activeTween.IsRunning())
        {
            _activeTween.Kill();
        }

        if (duration <= 0.0)
        {
            managed_window.Position = rect.Position;
            managed_window.Size = rect.Size;
            NotifyRectChanged(rect);
            return null;
        }

        _activeTween = CreateTween().SetParallel(true).SetTrans(trans).SetEase(ease);
        _activeTween.TweenProperty(managed_window, "position", rect.Position, duration);
        _activeTween.TweenProperty(managed_window, "size", rect.Size, duration);
        _activeTween.Finished += () =>
        {
            if (managed_window != null)
            {
                NotifyRectChanged(new Rect2I(managed_window.Position, managed_window.Size));
            }
        };
        return _activeTween;
    }

    public Tween? animate_position(Vector2I position, double duration = 0.22, Tween.TransitionType trans = Tween.TransitionType.Cubic, Tween.EaseType ease = Tween.EaseType.Out)
    {
        return managed_window == null ? null : animate_rect(new Rect2I(position, managed_window.Size), duration, trans, ease);
    }

    public Tween? animate_size(Vector2I size, double duration = 0.22, Tween.TransitionType trans = Tween.TransitionType.Cubic, Tween.EaseType ease = Tween.EaseType.Out)
    {
        return managed_window == null ? null : animate_rect(new Rect2I(managed_window.Position, size), duration, trans, ease);
    }

    public Tween? shake(Vector2I? amplitude = null, double duration = 0.28, int cycles = 4)
    {
        if (managed_window == null)
        {
            return null;
        }

        if (_shakeTween != null && _shakeTween.IsRunning())
        {
            _shakeTween.Kill();
        }

        var resolvedAmplitude = amplitude ?? new Vector2I(18, 0);
        var startPosition = managed_window.Position;
        var steps = Math.Max(cycles, 1);
        var stepDuration = Math.Max(duration / (steps * 2 + 1), 0.01);
        _shakeTween = CreateTween();

        for (var index = 0; index < steps; index++)
        {
            var direction = index % 2 == 0 ? 1 : -1;
            _shakeTween.TweenProperty(managed_window, "position", startPosition + resolvedAmplitude * direction, stepDuration);
            _shakeTween.TweenProperty(managed_window, "position", startPosition - resolvedAmplitude * direction, stepDuration);
        }

        _shakeTween.TweenProperty(managed_window, "position", startPosition, stepDuration);
        return _shakeTween;
    }

    public Tween? restore_base_rect(double duration = 0.22) => animate_rect(_baseRect, duration);

    public void request_attention() => shake(new Vector2I(8, 0), 0.18, 2);

    private void NotifyRectChanged(Rect2I rect)
    {
        RectChanged?.Invoke(rect);
        EmitSignal(SignalName.rect_changed, rect);
    }
}
