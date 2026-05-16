using System;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class WindowBoundsManager : Node
{
    [Signal]
    public delegate void target_rect_changedEventHandler(Rect2I targetRect);

    public const string GROUP_NAME = "window_bounds_manager";
    private static readonly string[] EdgeKeys = ["left", "top", "right", "bottom"];

    [Export(PropertyHint.Range, "0,2,0.01,suffix:s")]
    public double animation_duration = 0.22;

    [Export]
    public Tween.TransitionType tween_trans = Tween.TransitionType.Cubic;

    [Export]
    public Tween.EaseType tween_ease = Tween.EaseType.Out;

    [Export]
    public Vector2I min_window_size = new(320, 180);

    [Export]
    public int level_id;

    [Export]
    public StringName window_id = new("");

    private Window? _window;
    private Vector2I _basePosition = Vector2I.Zero;
    private Vector2I _baseSize = new(1280, 720);
    private Vector2I _effectAnchorPosition = Vector2I.Zero;
    private Vector2I _effectAnchorSize = new(1280, 720);
    private Rect2I _targetRect = new(Vector2I.Zero, new Vector2I(1280, 720));
    private bool _baseWindowCaptured;
    private bool _effectAnchorCaptured;
    private Dictionary _permanentEdges = new();
    private System.Collections.Generic.Dictionary<int, Dictionary> _temporaryEdges = new();
    private System.Collections.Generic.Dictionary<int, Dictionary> _timedEdges = new();
    private int _nextEffectId = 1;
    private Tween? _activeTween;
    private bool _animationActive;

    public override void _Ready()
    {
        SetProcess(_timedEdges.Count > 0);
        AddToGroup(GROUP_NAME);
        CallDeferred(MethodName._capture_base_if_needed);
    }

    public override void _Process(double delta)
    {
        _prune_expired_timed_edges();
    }

    public void capture_base_window()
    {
        capture_base_window(default, default);
    }

    public void capture_base_window(Variant positionOverride, Variant sizeOverride)
    {
        _window = _resolve_window();
        if (_window == null)
        {
            return;
        }

        var nextPosition = positionOverride.VariantType == Variant.Type.Vector2I ? positionOverride.AsVector2I() : _window.Position;
        var nextSize = sizeOverride.VariantType == Variant.Type.Vector2I ? sizeOverride.AsVector2I() : _window.Size;
        _set_base_window(nextPosition, nextSize);
    }

    public void animate_from_screen_cover_to_base_window(Vector2I? baseSize = null, Rect2I? screenRect = null)
    {
        _window = _resolve_window();
        if (_window == null)
        {
            return;
        }

        var resolvedBaseSize = baseSize ?? new Vector2I(1280, 720);
        var resolvedScreenRect = _resolve_screen_rect(screenRect ?? new Rect2I());
        var targetPosition = resolvedScreenRect.Position + new Vector2I(
            (int)((resolvedScreenRect.Size.X - resolvedBaseSize.X) * 0.5f),
            (int)((resolvedScreenRect.Size.Y - resolvedBaseSize.Y) * 0.5f));
        _window.Mode = Window.ModeEnum.Windowed;
        _window.Borderless = false;
        _window.Position = resolvedScreenRect.Position;
        _window.Size = resolvedScreenRect.Size;
        _set_base_window(targetPosition, resolvedBaseSize);
    }

    public void recenter_base_window(Vector2I? baseSize = null, Rect2I? screenRect = null)
    {
        _window = _resolve_window();
        if (_window == null)
        {
            return;
        }

        var resolvedBaseSize = baseSize ?? _baseSize;
        var resolvedScreenRect = _resolve_screen_rect(screenRect ?? new Rect2I());
        var targetPosition = resolvedScreenRect.Position + new Vector2I(
            (int)((resolvedScreenRect.Size.X - resolvedBaseSize.X) * 0.5f),
            (int)((resolvedScreenRect.Size.Y - resolvedBaseSize.Y) * 0.5f));
        _window.Mode = Window.ModeEnum.Windowed;
        _window.Borderless = false;
        _set_base_window(targetPosition, resolvedBaseSize);
    }

    public void recenter_base_window_immediate(Vector2I? baseSize = null, Rect2I? screenRect = null)
    {
        var previousDuration = animation_duration;
        animation_duration = 0.0;
        recenter_base_window(baseSize, screenRect);
        animation_duration = previousDuration;
    }

    public void set_level_id(int nextLevelId)
    {
        level_id = nextLevelId;
        _temporaryEdges.Clear();
        _timedEdges.Clear();
        SetProcess(false);
        _effectAnchorCaptured = false;
        _load_saved_permanent_edges();
        if (_has_any_edge_effects())
        {
            _capture_effect_anchor_from(new Rect2I(_basePosition, _baseSize));
        }

        _recompute_target_rect();
    }

    public Rect2I get_target_rect() => _targetRect;
    public Rect2I get_base_rect() => new(_basePosition, _baseSize);
    public bool is_animating() => _animationActive;
    public Rect2I clamp_rect_to_screen(Rect2I rect) => ClampRectToScreen(rect);

    public void shift_window(Vector2I offset, double duration = -1.0)
    {
        if (!_baseWindowCaptured)
        {
            capture_base_window();
        }

        _targetRect = ClampRectToScreen(new Rect2I(_targetRect.Position + offset, _targetRect.Size));
        _capture_effect_anchor_from(_targetRect);
        EmitSignal(SignalName.target_rect_changed, _targetRect);
        _apply_target_rect_with_duration(duration);
    }

    public void shift_window(Vector2I offset)
    {
        shift_window(offset, -1.0);
    }

    public void adjust_base_window_by_edges(Dictionary edges, double duration = -1.0)
    {
        if (!_baseWindowCaptured)
        {
            capture_base_window();
        }

        _window = _resolve_window();
        if (_window == null)
        {
            return;
        }

        var anchorRect = new Rect2I(_window.Position, _window.Size);
        var nextRect = _rect_from_edges(_normalize_edges(edges), anchorRect);
        _replace_base_window(nextRect, duration);
    }

    public void adjust_base_window_by_edges(Dictionary edges)
    {
        adjust_base_window_by_edges(edges, -1.0);
    }

    public void move_base_window_to_position(Vector2I position, double duration = -1.0)
    {
        if (!_baseWindowCaptured)
        {
            capture_base_window();
        }

        _window = _resolve_window();
        if (_window == null)
        {
            return;
        }

        _replace_base_window(new Rect2I(position, _window.Size), duration);
    }

    public void move_base_window_to_position(Vector2I position)
    {
        move_base_window_to_position(position, -1.0);
    }

    public void set_base_window_rect(Rect2I rect, double duration = -1.0)
    {
        if (rect.Size == Vector2I.Zero)
        {
            return;
        }

        _replace_base_window(rect, duration);
    }

    public void set_base_window_rect(Rect2I rect)
    {
        set_base_window_rect(rect, -1.0);
    }

    public void restore_base_window(double duration = -1.0)
    {
        if (!_baseWindowCaptured)
        {
            capture_base_window();
        }

        _temporaryEdges.Clear();
        _timedEdges.Clear();
        _effectAnchorCaptured = false;
        _recompute_target_rect_with_duration(duration);
    }

    public void restore_base_window()
    {
        restore_base_window(-1.0);
    }

    public int apply_permanent_edges(Dictionary edges, StringName effectId)
    {
        if (!effectId.IsEmpty && _is_permanent_effect_recorded(effectId))
        {
            return -1;
        }

        _capture_effect_anchor_if_needed();
        _permanentEdges = _add_edges(_permanentEdges, _normalize_edges(edges));
        _save_permanent_edges(effectId, edges);
        _recompute_target_rect();
        return 0;
    }

    public int apply_permanent_edges(Dictionary edges)
    {
        return apply_permanent_edges(edges, new StringName(""));
    }

    public int begin_temporary_edges(Dictionary edges, int token = 0)
    {
        _capture_effect_anchor_if_needed();
        var effectId = token != 0 ? token : _nextEffectId++;
        _temporaryEdges[effectId] = _normalize_edges(edges);
        _recompute_target_rect();
        return effectId;
    }

    public int begin_temporary_edges(Dictionary edges)
    {
        return begin_temporary_edges(edges, 0);
    }

    public void end_temporary_edges(int token)
    {
        if (_temporaryEdges.Remove(token))
        {
            if (!_has_any_edge_effects())
            {
                _effectAnchorCaptured = false;
            }

            _recompute_target_rect();
        }
    }

    public int apply_timed_edges(Dictionary edges, double seconds)
    {
        _capture_effect_anchor_if_needed();
        var effectId = _nextEffectId++;
        _timedEdges[effectId] = new Dictionary
        {
            ["edges"] = _normalize_edges(edges),
            ["expires_at_msec"] = (long)Time.GetTicksMsec() + (long)(Math.Max(seconds, 0.0) * 1000.0),
        };
        _recompute_target_rect();
        if (seconds <= 0.0)
        {
            _on_timed_effect_timeout(effectId);
        }
        else
        {
            var timer = GetTree()?.CreateTimer(seconds);
            if (timer != null)
            {
                timer.Timeout += () => _on_timed_effect_timeout(effectId);
            }

            SetProcess(true);
        }

        return effectId;
    }

    public void end_timed_edges(int token)
    {
        _on_timed_effect_timeout(token);
    }

    private void _capture_base_if_needed()
    {
        if (!_baseWindowCaptured)
        {
            capture_base_window();
        }
    }

    private void _set_base_window(Vector2I nextPosition, Vector2I nextSize)
    {
        var clampedRect = ClampRectToScreen(new Rect2I(nextPosition, nextSize));
        _basePosition = clampedRect.Position;
        _baseSize = clampedRect.Size;
        _effectAnchorPosition = _basePosition;
        _effectAnchorSize = _baseSize;
        _effectAnchorCaptured = false;
        _targetRect = new Rect2I(_basePosition, _baseSize);
        _baseWindowCaptured = true;
        _resolve_controller()?.capture_base_rect(Variant.CreateFrom(_basePosition), Variant.CreateFrom(_baseSize));
        _load_saved_permanent_edges();
        if (_has_any_edge_effects())
        {
            _capture_effect_anchor_from(new Rect2I(_basePosition, _baseSize));
        }

        _recompute_target_rect();
    }

    private void _replace_base_window(Rect2I nextRect, double duration)
    {
        nextRect = ClampRectToScreen(nextRect);
        _temporaryEdges.Clear();
        _timedEdges.Clear();
        SetProcess(false);
        _basePosition = nextRect.Position;
        _baseSize = nextRect.Size;
        _effectAnchorPosition = _basePosition;
        _effectAnchorSize = _baseSize;
        _effectAnchorCaptured = false;
        _targetRect = nextRect;
        _baseWindowCaptured = true;
        _resolve_controller()?.capture_base_rect(Variant.CreateFrom(_basePosition), Variant.CreateFrom(_baseSize));
        EmitSignal(SignalName.target_rect_changed, _targetRect);
        _apply_target_rect_with_duration(duration);
    }

    private void _on_timed_effect_timeout(int effectId)
    {
        if (_timedEdges.Remove(effectId))
        {
            if (!_has_any_edge_effects())
            {
                _effectAnchorCaptured = false;
            }

            _recompute_target_rect();
        }

        if (_timedEdges.Count == 0)
        {
            SetProcess(false);
        }
    }

    private void _prune_expired_timed_edges()
    {
        if (_timedEdges.Count == 0)
        {
            SetProcess(false);
            return;
        }

        var now = (long)Time.GetTicksMsec();
        var expiredIds = new System.Collections.Generic.List<int>();
        foreach (var pair in _timedEdges)
        {
            if (DictionaryValue(pair.Value, "expires_at_msec", 0L).AsInt64() <= now)
            {
                expiredIds.Add(pair.Key);
            }
        }

        foreach (var effectId in expiredIds)
        {
            _timedEdges.Remove(effectId);
        }

        if (expiredIds.Count > 0)
        {
            if (!_has_any_edge_effects())
            {
                _effectAnchorCaptured = false;
            }

            _recompute_target_rect();
        }

        if (_timedEdges.Count == 0)
        {
            SetProcess(false);
        }
    }

    private void _load_saved_permanent_edges()
    {
        var levelModule = GdAccess.LevelModule;
        if (levelModule == null)
        {
            return;
        }

        _permanentEdges = _normalize_edges(levelModule.Call("get_stage_window_edges", _resolve_level_id()).AsGodotDictionary());
    }

    private void _save_permanent_edges(StringName effectId, Dictionary rawEdges)
    {
        var levelModule = GdAccess.LevelModule;
        if (levelModule == null)
        {
            return;
        }

        var resolvedLevelId = _resolve_level_id();
        if (!effectId.IsEmpty)
        {
            if (levelModule.Call("record_stage_window_edge_effect", resolvedLevelId, effectId, _normalize_edges(rawEdges)).AsBool())
            {
                levelModule.Call("set_stage_window_edges", resolvedLevelId, _permanentEdges);
            }
        }
        else
        {
            levelModule.Call("set_stage_window_edges", resolvedLevelId, _permanentEdges);
        }
    }

    private bool _is_permanent_effect_recorded(StringName effectId)
    {
        return !effectId.IsEmpty && GdAccess.LevelModule?.Call("has_stage_window_edge_effect", _resolve_level_id(), effectId).AsBool() == true;
    }

    private int _resolve_level_id()
    {
        if (level_id != 0)
        {
            return level_id;
        }

        return GdAccess.GetCurrentLevelId();
    }

    private void _recompute_target_rect()
    {
        if (!_baseWindowCaptured)
        {
            return;
        }

        if (!_has_any_edge_effects())
        {
            _effectAnchorCaptured = false;
            _targetRect = ClampRectToScreen(new Rect2I(_basePosition, _baseSize));
            EmitSignal(SignalName.target_rect_changed, _targetRect);
            _apply_target_rect();
            return;
        }

        var combined = _normalize_edges(_permanentEdges);
        foreach (var edges in _temporaryEdges.Values)
        {
            combined = _add_edges(combined, edges);
        }

        foreach (var record in _timedEdges.Values)
        {
            combined = _add_edges(combined, DictionaryValue(record, "edges", new Dictionary()).AsGodotDictionary());
        }

        _targetRect = _rect_from_edges(combined, new Rect2I(_effectAnchorPosition, _effectAnchorSize));
        EmitSignal(SignalName.target_rect_changed, _targetRect);
        _apply_target_rect();
    }

    private void _recompute_target_rect_with_duration(double duration)
    {
        var previousDuration = animation_duration;
        if (duration >= 0.0)
        {
            animation_duration = duration;
        }

        _recompute_target_rect();
        animation_duration = previousDuration;
    }

    private void _apply_target_rect()
    {
        _window = _resolve_window();
        if (_window == null)
        {
            return;
        }

        if (_activeTween != null && _activeTween.IsRunning())
        {
            _activeTween.Kill();
        }

        _animationActive = false;
        if (animation_duration <= 0.0)
        {
            _window.Position = _targetRect.Position;
            _window.Size = _targetRect.Size;
            return;
        }

        _animationActive = true;
        var controller = _resolve_controller();
        _activeTween = controller != null
            ? controller.animate_rect(_targetRect, animation_duration, tween_trans, tween_ease)
            : CreateTween().SetParallel(true).SetTrans(tween_trans).SetEase(tween_ease);

        if (controller == null && _activeTween != null)
        {
            _activeTween.TweenProperty(_window, "position", _targetRect.Position, animation_duration);
            _activeTween.TweenProperty(_window, "size", _targetRect.Size, animation_duration);
        }

        if (_activeTween == null)
        {
            _animationActive = false;
            return;
        }

        _activeTween.Finished += _on_window_tween_finished;
    }

    private void _apply_target_rect_with_duration(double duration)
    {
        var previousDuration = animation_duration;
        if (duration >= 0.0)
        {
            animation_duration = duration;
        }

        _apply_target_rect();
        animation_duration = previousDuration;
    }

    private void _on_window_tween_finished()
    {
        _animationActive = false;
    }

    private Rect2I _rect_from_edges(Dictionary edges, Rect2I anchorRect)
    {
        var left = EdgeValue(edges, "left");
        var top = EdgeValue(edges, "top");
        var right = EdgeValue(edges, "right");
        var bottom = EdgeValue(edges, "bottom");
        var nextPosition = anchorRect.Position - new Vector2I(left, top);
        var nextSize = new Vector2I(
            Math.Max(min_window_size.X, anchorRect.Size.X + left + right),
            Math.Max(min_window_size.Y, anchorRect.Size.Y + top + bottom));
        var screenRect = _resolve_screen_rect(new Rect2I());
        if (top > 0 && nextPosition.Y < screenRect.Position.Y)
        {
            nextPosition.Y += top;
            if (nextPosition.Y < screenRect.Position.Y)
            {
                nextPosition.Y = screenRect.Position.Y;
            }
        }

        return ClampRectToScreen(new Rect2I(nextPosition, nextSize));
    }

    private Rect2I ClampRectToScreen(Rect2I rect)
    {
        if (rect.Size == Vector2I.Zero)
        {
            return rect;
        }

        var screenRect = _resolve_screen_rect(new Rect2I());
        if (screenRect.Size.X <= 0 || screenRect.Size.Y <= 0)
        {
            return rect;
        }

        var minSize = new Vector2I(
            Math.Min(Math.Max(min_window_size.X, 1), screenRect.Size.X),
            Math.Min(Math.Max(min_window_size.Y, 1), screenRect.Size.Y));
        var nextSize = new Vector2I(
            Mathf.Clamp(rect.Size.X, minSize.X, screenRect.Size.X),
            Mathf.Clamp(rect.Size.Y, minSize.Y, screenRect.Size.Y));
        var maxPosition = screenRect.End - nextSize;
        var nextPosition = new Vector2I(
            Mathf.Clamp(rect.Position.X, screenRect.Position.X, maxPosition.X),
            Mathf.Clamp(rect.Position.Y, screenRect.Position.Y, maxPosition.Y));
        return new Rect2I(nextPosition, nextSize);
    }

    private static Dictionary _add_edges(Dictionary leftEdges, Dictionary rightEdges)
    {
        var result = _normalize_edges(leftEdges);
        var normalizedRight = _normalize_edges(rightEdges);
        foreach (var key in EdgeKeys)
        {
            result[key] = EdgeValue(result, key) + EdgeValue(normalizedRight, key);
        }

        return result;
    }

    private static Dictionary _normalize_edges(Dictionary edges)
    {
        var normalized = new Dictionary
        {
            ["left"] = 0,
            ["top"] = 0,
            ["right"] = 0,
            ["bottom"] = 0,
        };
        foreach (var key in EdgeKeys)
        {
            normalized[key] = EdgeValue(edges, key);
        }

        return normalized;
    }

    private void _capture_effect_anchor_if_needed()
    {
        if (_effectAnchorCaptured)
        {
            return;
        }

        _window = _resolve_window();
        if (_window != null)
        {
            _capture_effect_anchor_from(new Rect2I(_window.Position, _window.Size));
        }
    }

    private void _capture_effect_anchor_from(Rect2I rect)
    {
        _effectAnchorPosition = rect.Position;
        _effectAnchorSize = rect.Size;
        _effectAnchorCaptured = true;
    }

    private bool _has_any_edge_effects()
    {
        if (_has_nonzero_edges(_permanentEdges))
        {
            return true;
        }

        foreach (var edges in _temporaryEdges.Values)
        {
            if (_has_nonzero_edges(edges))
            {
                return true;
            }
        }

        foreach (var record in _timedEdges.Values)
        {
            if (_has_nonzero_edges(DictionaryValue(record, "edges", new Dictionary()).AsGodotDictionary()))
            {
                return true;
            }
        }

        return false;
    }

    private static bool _has_nonzero_edges(Dictionary edges)
    {
        var normalized = _normalize_edges(edges);
        foreach (var key in EdgeKeys)
        {
            if (EdgeValue(normalized, key) != 0)
            {
                return true;
            }
        }

        return false;
    }

    private static int EdgeValue(Dictionary edges, string key)
    {
        return edges.TryGetValue(key, out var value) ? value.AsInt32() : 0;
    }

    private static Variant DictionaryValue(Dictionary dictionary, string key, Variant defaultValue)
    {
        return dictionary.TryGetValue(key, out var value) ? value : defaultValue;
    }

    private static Rect2I _resolve_screen_rect(Rect2I explicitRect)
    {
        if (explicitRect.Size != Vector2I.Zero)
        {
            return explicitRect;
        }

        var screenIndex = DisplayServer.WindowGetCurrentScreen();
        return new Rect2I(DisplayServer.ScreenGetPosition(screenIndex), DisplayServer.ScreenGetSize(screenIndex));
    }

    private Window? _resolve_window()
    {
        if (!window_id.IsEmpty)
        {
            var manager = _resolve_window_manager();
            var managedWindow = manager?.get_window_by_id(window_id);
            if (managedWindow != null)
            {
                return managedWindow;
            }
        }

        return GetWindow();
    }

    private ManagedWindowController? _resolve_controller()
    {
        if (window_id.IsEmpty)
        {
            return null;
        }

        return _resolve_window_manager()?.get_controller_by_id(window_id);
    }

    private WindowManager? _resolve_window_manager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowManager.GROUP_NAME) as WindowManager;
    }
}
