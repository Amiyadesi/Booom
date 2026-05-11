using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class EyeObservedState : Node2D
{
    private static readonly Color LaserTeleportGoldColor = new(1.0f, 0.72f, 0.08f, 0.88f);

    [Signal] public delegate void observed_state_changedEventHandler(bool isObserved);
    [Signal] public delegate void teleportedEventHandler(EyeTeleportPoint targetPoint);
    [Signal] public delegate void teleport_pending_startedEventHandler();
    [Signal] public delegate void laser_hit_visual_requestedEventHandler(bool isActive, Color laserColor);
    [Signal] public delegate void visual_update_requestedEventHandler(bool eyeOpen);

    private const int VisibilityNone = 0;

    [Export] public NodePath target_path = new("..");
    [Export] public NodePath visibility_path = new("MainViewportVisibility2D");
    [Export] public NodePath teleport_points_root_path = new("");
    [Export] public StringName teleport_point_id = new("");
    [Export] public bool teleport_when_unobserved = true;
    [Export] public bool teleport_once_per_unobserved = true;
    [Export] public bool require_observed_before_teleport = true;
    [Export] public Rect2 teleport_footprint_rect = new();
    [Export] public int random_seed = 0;

    [ExportGroup("Carried Nodes")]
    [Export] public Array<Node2D> carried_node_paths = new();

    [ExportGroup("Laser Interaction")]
    [Export(PropertyHint.Range, "0,3,0.01,suffix:s")] public float laser_teleport_cooldown_seconds = 0.25f;
    [Export(PropertyHint.Range, "0,1,0.01,suffix:s")] public float laser_hit_visual_seconds = 0.18f;

    [ExportGroup("Scripted Teleport")]
    [Export] public Array<EyeTeleportPoint> scripted_teleport_points = new();

    private Node2D? _target;
    private Node? _visibility;
    private bool _viewportObserved = true;
    private bool _isObserved = true;
    private bool _isArmed;
    private bool _pendingTeleport;
    private bool _teleportedThisUnobserved;
    private bool _laserTeleportRequiresObservationCycle;
    private bool _laserTeleportSawUnobservedAfterLanding;
    private readonly HashSet<long> _projectedObservationSources = new();
    private readonly HashSet<long> _blindObservationSources = new();
    private readonly RandomNumberGenerator _rng = new();
    private readonly List<EyeTeleportPoint> _pointPool = new();
    private float _laserHitVisualTimer;
    private bool _laserHitVisualActive;
    private bool _teleportInFlight;
    private Color _lastLaserColor = new(0.2f, 0.95f, 1.0f, 0.92f);
    private int _scriptedTeleportIndex;
    private int _laserTeleportIndex;
    private float _laserTeleportCooldownTimer;

    public override void _Ready()
    {
        _target = ResolveNodePath<Node2D>(target_path);
        _visibility = ResolveNodePath<Node>(visibility_path);
        if (random_seed == 0)
        {
            _rng.Randomize();
        }
        else
        {
            _rng.Seed = (ulong)random_seed;
        }

        if (_visibility != null)
        {
            var callable = Callable.From<int, int>(_on_visibility_state_changed);
            if (!_visibility.IsConnected("visibility_state_changed", callable))
            {
                _visibility.Connect("visibility_state_changed", callable);
            }

            if (_visibility.HasMethod("get_visibility_state"))
            {
                var state = _visibility.Call("get_visibility_state").AsInt32();
                _on_visibility_state_changed(state, state);
            }
        }

        _update_visuals();
    }

    public override void _Process(double delta)
    {
        if (_laserTeleportCooldownTimer > 0.0f)
        {
            _laserTeleportCooldownTimer = Mathf.Max(0.0f, _laserTeleportCooldownTimer - (float)delta);
        }

        if (_laserHitVisualTimer > 0.0f)
        {
            _laserHitVisualTimer -= (float)delta;
            if (_laserHitVisualTimer <= 0.0f)
            {
                _laserHitVisualTimer = 0.0f;
                SetLaserHitVisual(false);
            }
        }

        if (_pendingTeleport && !_isObserved)
        {
            _try_teleport_unobserved();
        }
    }

    public bool receive_hit(Area2D laser)
    {
        _ = ResolveLaserColor(laser);
        return TryTeleportFromLaserHit();
    }

    public bool is_observed() => _isObserved;
    public bool is_armed() => _isArmed;
    public bool is_pending_teleport() => _pendingTeleport;
    public bool is_projected_observed() => _projectedObservationSources.Count > 0;
    public bool is_environment_blinded() => _blindObservationSources.Count > 0;
    public int get_projected_observation_source_count() => _projectedObservationSources.Count;
    public int get_blind_observation_source_count() => _blindObservationSources.Count;

    public void set_projected_observation_source(long sourceId, bool active)
    {
        if (active)
        {
            _projectedObservationSources.Add(sourceId);
        }
        else
        {
            _projectedObservationSources.Remove(sourceId);
        }

        RecomputeObservedState();
    }

    public void clear_projected_observation_sources()
    {
        if (_projectedObservationSources.Count == 0)
        {
            return;
        }

        _projectedObservationSources.Clear();
        RecomputeObservedState();
    }

    public void set_blind_observation_source(long sourceId, bool active)
    {
        if (active)
        {
            _blindObservationSources.Add(sourceId);
        }
        else
        {
            _blindObservationSources.Remove(sourceId);
        }

        RecomputeObservedState();
    }

    public void clear_blind_observation_sources()
    {
        if (_blindObservationSources.Count == 0)
        {
            return;
        }

        _blindObservationSources.Clear();
        RecomputeObservedState();
    }

    public void set_scripted_teleport_points(Array<EyeTeleportPoint> points)
    {
        scripted_teleport_points = points;
        _scriptedTeleportIndex = 0;
        _laserTeleportIndex = 0;
        _pendingTeleport = false;
        _pointPool.Clear();
    }

    public void clear_scripted_teleport_sequence()
    {
        scripted_teleport_points.Clear();
        _scriptedTeleportIndex = 0;
        _laserTeleportIndex = 0;
        _pendingTeleport = false;
        _pointPool.Clear();
    }

    public void _on_visibility_state_changed(int state, int previousState)
    {
        _viewportObserved = state != VisibilityNone;
        if (!_viewportObserved && _laserTeleportRequiresObservationCycle)
        {
            _laserTeleportSawUnobservedAfterLanding = true;
        }
        if (_viewportObserved)
        {
            _isArmed = true;
        }

        RecomputeObservedState();
    }

    private void RecomputeObservedState()
    {
        var nextObserved = CalculateEffectiveObserved();
        if (nextObserved)
        {
            _isArmed = true;
        }

        if (nextObserved != _isObserved)
        {
            _isObserved = nextObserved;
            EmitSignal(SignalName.observed_state_changed, _isObserved);
            if (_isObserved)
            {
                _pendingTeleport = false;
                if (!_laserTeleportRequiresObservationCycle || _laserTeleportSawUnobservedAfterLanding)
                {
                    _teleportedThisUnobserved = false;
                    _laserTeleportRequiresObservationCycle = false;
                    _laserTeleportSawUnobservedAfterLanding = false;
                }
            }
            else
            {
                _laserHitVisualTimer = 0.0f;
                SetLaserHitVisual(false);
            }
        }

        _update_visuals();

        if (!_isObserved && teleport_when_unobserved)
        {
            _try_teleport_unobserved();
        }
    }

    private bool CalculateEffectiveObserved()
    {
        if (_projectedObservationSources.Count > 0)
        {
            return true;
        }

        return _viewportObserved && _blindObservationSources.Count == 0;
    }

    public async void _try_teleport_unobserved()
    {
        if (_teleportInFlight || _target == null)
        {
            return;
        }
        if (require_observed_before_teleport && !_isArmed)
        {
            return;
        }
        if (teleport_once_per_unobserved && _teleportedThisUnobserved)
        {
            return;
        }
        if (_laserTeleportRequiresObservationCycle)
        {
            return;
        }

        var point = _find_teleport_point_from_pool();
        if (point == null)
        {
            if (!_pendingTeleport)
            {
                _pendingTeleport = true;
                EmitSignal(SignalName.teleport_pending_started);
            }
            return;
        }

        _teleportInFlight = true;
        await PlayTargetTeleportAnimation(false);
        _perform_teleport(_target.GlobalPosition, point.GlobalPosition);
        await PlayTargetTeleportAnimation(true);
        _teleportedThisUnobserved = true;
        _pendingTeleport = false;
        _teleportInFlight = false;
        if (!RearmAfterVisibleOrdinaryTeleport(point))
        {
            RefreshVisibilityAfterTeleport();
        }
        EmitSignal(SignalName.teleported, point);
    }

    public EyeTeleportPoint? _find_unobserved_teleport_point_from_pool()
    {
        return _find_teleport_point_from_pool();
    }

    public EyeTeleportPoint? _find_teleport_point_from_pool()
    {
        var scriptedPoint = TakeScriptedTeleportPoint();
        if (scriptedPoint != null)
        {
            return scriptedPoint;
        }

        if (_pointPool.Count == 0)
        {
            var allPoints = _find_teleport_points();
            if (allPoints.Count == 0)
            {
                return null;
            }

            _pointPool.AddRange(allPoints);
            ShufflePointPool();
        }

        if (_pointPool.Count > 0)
        {
            for (var index = _pointPool.Count - 1; index >= 0; index--)
            {
                var candidate = _pointPool[index];
                if (_pointPool.Count > 1 && IsCurrentTargetPoint(candidate))
                {
                    continue;
                }

                _pointPool.RemoveAt(index);
                return candidate;
            }

            var fallback = _pointPool[^1];
            _pointPool.RemoveAt(_pointPool.Count - 1);
            return fallback;
        }

        return null;
    }

    public bool try_laser_teleport()
    {
        return TryTeleportFromLaserHit();
    }

    private bool TryTeleportFromLaserHit()
    {
        if (_laserTeleportCooldownTimer > 0.0f
            || _teleportInFlight
            || _target == null)
        {
            return false;
        }

        var point = FindNextLaserTeleportPoint();
        if (point == null)
        {
            return false;
        }

        _laserTeleportCooldownTimer = Mathf.Max(laser_teleport_cooldown_seconds, 0.0f);
        _ = RunLaserTeleportAsync(point);
        return true;
    }

    private async Task RunLaserTeleportAsync(EyeTeleportPoint point)
    {
        if (_target == null || !GodotObject.IsInstanceValid(_target))
        {
            return;
        }

        _teleportInFlight = true;
        _laserHitVisualTimer = 0.0f;
        _lastLaserColor = LaserTeleportGoldColor;
        SetLaserHitVisual(true);

        await PlayTargetTeleportAnimation(false);
        if (_target == null || !GodotObject.IsInstanceValid(_target) || !IsTeleportPointUsable(point))
        {
            _teleportInFlight = false;
            SetLaserHitVisual(false);
            return;
        }

        _perform_teleport(_target.GlobalPosition, point.GlobalPosition);
        await PlayTargetTeleportAnimation(true);

        _teleportedThisUnobserved = true;
        _laserTeleportRequiresObservationCycle = true;
        _laserTeleportSawUnobservedAfterLanding = false;
        _pendingTeleport = false;
        _teleportInFlight = false;
        SetLaserHitVisual(false);
        RefreshVisibilityAfterTeleport();
        EmitSignal(SignalName.teleported, point);
    }

    private EyeTeleportPoint? FindNextLaserTeleportPoint()
    {
        var points = FindLaserTeleportPointsInOrder();
        if (points.Count == 0)
        {
            return null;
        }

        var attempts = 0;
        while (attempts < points.Count)
        {
            var point = points[_laserTeleportIndex % points.Count];
            _laserTeleportIndex = (_laserTeleportIndex + 1) % points.Count;
            attempts++;
            if (points.Count <= 1 || !IsCurrentTargetPoint(point))
            {
                return point;
            }
        }

        return points[0];
    }

    private Array<EyeTeleportPoint> FindLaserTeleportPointsInOrder()
    {
        var points = new Array<EyeTeleportPoint>();
        if (scripted_teleport_points.Count > 0)
        {
            foreach (var point in scripted_teleport_points)
            {
                if (IsTeleportPointUsable(point))
                {
                    points.Add(point);
                }
            }

            return points;
        }

        return _find_teleport_points();
    }

    private EyeTeleportPoint? TakeScriptedTeleportPoint()
    {
        while (_scriptedTeleportIndex < scripted_teleport_points.Count)
        {
            var point = scripted_teleport_points[_scriptedTeleportIndex];
            _scriptedTeleportIndex++;
            if (IsTeleportPointUsable(point))
            {
                return point;
            }
        }

        return null;
    }

    private bool IsTeleportPointUsable(EyeTeleportPoint? point)
    {
        return point != null
            && GodotObject.IsInstanceValid(point)
            && (teleport_point_id.IsEmpty || point.point_id == teleport_point_id);
    }

    private bool IsCurrentTargetPoint(EyeTeleportPoint? point)
    {
        return point != null
            && _target != null
            && point.GlobalPosition.DistanceSquaredTo(_target.GlobalPosition) <= 1.0f;
    }

    public EyeTeleportPoint? _find_teleport_point()
    {
        var searchRoot = _get_teleport_search_root();
        return searchRoot == null ? null : _find_teleport_point_recursive(searchRoot);
    }

    public EyeTeleportPoint? _find_unobserved_teleport_point()
    {
        var points = _find_teleport_points();
        return points.Count == 0 ? null : points[_rng.RandiRange(0, points.Count - 1)];
    }

    public Array<EyeTeleportPoint> _find_teleport_points()
    {
        var points = new Array<EyeTeleportPoint>();
        var searchRoot = _get_teleport_search_root();
        if (searchRoot != null)
        {
            _collect_teleport_points(searchRoot, points);
        }

        return points;
    }

    public Node? _get_teleport_search_root()
    {
        if (!teleport_points_root_path.IsEmpty)
        {
            return ResolveNodePath<Node>(teleport_points_root_path);
        }

        var tree = GetTree();
        if (tree == null)
        {
            return null;
        }

        return tree.CurrentScene ?? tree.Root;
    }

    public EyeTeleportPoint? _find_teleport_point_recursive(Node node)
    {
        if (node is EyeTeleportPoint point && (teleport_point_id.IsEmpty || point.point_id == teleport_point_id))
        {
            return point;
        }

        foreach (var child in node.GetChildren())
        {
            var found = _find_teleport_point_recursive(child);
            if (found != null)
            {
                return found;
            }
        }

        return null;
    }

    public void _collect_teleport_points(Node node, Array<EyeTeleportPoint> points)
    {
        if (node is EyeTeleportPoint point && (teleport_point_id.IsEmpty || point.point_id == teleport_point_id))
        {
            points.Add(point);
        }

        foreach (var child in node.GetChildren())
        {
            _collect_teleport_points(child, points);
        }
    }

    public bool _is_point_fully_outside_main_viewport(EyeTeleportPoint? point)
    {
        if (point == null)
        {
            return false;
        }

        var viewport = GetViewport();
        if (viewport == null)
        {
            return false;
        }

        var viewportRect = viewport.GetVisibleRect();
        if ((viewportRect.Size.X <= 0.0f || viewportRect.Size.Y <= 0.0f) && viewport is Window window && window.Size.X > 0 && window.Size.Y > 0)
        {
            viewportRect = new Rect2(Vector2.Zero, window.Size);
        }
        if ((viewportRect.Size.X <= 0.0f || viewportRect.Size.Y <= 0.0f) && GetTree()?.Root != null)
        {
            viewportRect = GetTree().Root.GetVisibleRect();
        }
        if (DisplayServer.GetName() == "headless" && GetTree()?.Root != null)
        {
            var projectSize = new Vector2(
                ProjectSettings.GetSetting("display/window/size/viewport_width", 1280).AsSingle(),
                ProjectSettings.GetSetting("display/window/size/viewport_height", 720).AsSingle());
            if (viewportRect.Size.X <= 64.0f && viewportRect.Size.Y <= 64.0f)
            {
                viewportRect = new Rect2(Vector2.Zero, projectSize);
            }
        }

        if (_visibility != null)
        {
            var marginValue = _visibility.Get("viewport_margin");
            if (marginValue.VariantType != Variant.Type.Nil)
            {
                viewportRect = viewportRect.Grow(marginValue.AsSingle());
            }
        }

        var footprint = _get_teleport_footprint_rect();
        var pointAabb = _get_simulated_viewport_aabb(point.GlobalPosition, footprint);
        return !pointAabb.Intersects(viewportRect);
    }

    public Rect2 _get_teleport_footprint_rect()
    {
        if (teleport_footprint_rect.Size != Vector2.Zero)
        {
            return teleport_footprint_rect;
        }

        if (_visibility != null)
        {
            var rectValue = _visibility.Get("rect");
            if (rectValue.VariantType != Variant.Type.Nil)
            {
                var rect = rectValue.AsRect2();
                if (rect.Size != Vector2.Zero)
                {
                    return rect;
                }
            }
        }

        return new Rect2(-16.0f, -16.0f, 32.0f, 32.0f);
    }

    public Rect2 _get_simulated_viewport_aabb(Vector2 targetGlobalPosition, Rect2 footprint)
    {
        var targetTransform = Transform2D.Identity;
        var visibilityLocalTransform = Transform2D.Identity;

        if (_target != null)
        {
            targetTransform = _target.GlobalTransform;
            targetTransform.Origin = targetGlobalPosition;
        }
        if (_visibility is Node2D visibilityNode && _target != null)
        {
            visibilityLocalTransform = _target.GlobalTransform.AffineInverse() * visibilityNode.GlobalTransform;
        }

        var viewportTransform = GetViewport().CanvasTransform * targetTransform * visibilityLocalTransform;
        var points = new[]
        {
            footprint.Position,
            footprint.Position + new Vector2(footprint.Size.X, 0.0f),
            footprint.Position + footprint.Size,
            footprint.Position + new Vector2(0.0f, footprint.Size.Y),
        };
        var first = viewportTransform * points[0];
        var aabb = new Rect2(first, Vector2.Zero);
        for (var index = 1; index < points.Length; index++)
        {
            aabb = aabb.Expand(viewportTransform * points[index]);
        }

        return aabb;
    }

    public void _perform_teleport(Vector2 oldPos, Vector2 newPos)
    {
        if (_target == null)
        {
            return;
        }

        var delta = newPos - oldPos;
        _target.GlobalPosition = newPos;
        foreach (var node2d in carried_node_paths)
        {
            if (node2d != null)
            {
                node2d.GlobalPosition += delta;
            }
        }

    }

    private async Task PlayTargetTeleportAnimation(bool isAppearing)
    {
        if (_target is EyeTeleportPlatform platform)
        {
            await platform.play_teleport_animation_async(isAppearing);
            return;
        }

        if (_target != null && _target.HasMethod("play_teleport_animation"))
        {
            _target.Call("play_teleport_animation", isAppearing);
        }
    }

    private void ShufflePointPool()
    {
        for (var index = _pointPool.Count - 1; index > 0; index--)
        {
            var swapIndex = _rng.RandiRange(0, index);
            (_pointPool[index], _pointPool[swapIndex]) = (_pointPool[swapIndex], _pointPool[index]);
        }
    }

    private void SetLaserHitVisual(bool value)
    {
        if (_laserHitVisualActive == value)
        {
            return;
        }

        _laserHitVisualActive = value;
        EmitSignal(SignalName.laser_hit_visual_requested, _laserHitVisualActive, _lastLaserColor);
        _update_visuals();
    }

    private void RefreshVisibilityAfterTeleport()
    {
        if (_visibility?.HasMethod("force_refresh") == true)
        {
            _visibility.Call("force_refresh");
        }

        _update_visuals();
    }

    private bool RearmAfterVisibleOrdinaryTeleport(EyeTeleportPoint point)
    {
        if (_is_point_fully_outside_main_viewport(point))
        {
            return false;
        }

        _viewportObserved = true;
        _isArmed = true;
        _teleportedThisUnobserved = false;
        _laserTeleportRequiresObservationCycle = false;
        _laserTeleportSawUnobservedAfterLanding = false;
        if (!_isObserved)
        {
            _isObserved = true;
            EmitSignal(SignalName.observed_state_changed, _isObserved);
        }
        _update_visuals();
        return true;
    }

    private static Color ResolveLaserColor(Area2D laser)
    {
        var beamColor = laser.Get("beam_color");
        if (beamColor.VariantType == Variant.Type.Color)
        {
            return beamColor.AsColor();
        }

        var laserColor = laser.Get("laser_color");
        if (laserColor.VariantType == Variant.Type.Color)
        {
            return laserColor.AsColor();
        }

        return new Color(0.2f, 0.95f, 1.0f, 0.92f);
    }

    private void _update_visuals()
    {
        var shouldEyeOpen = _laserHitVisualActive || !_isObserved;
        EmitSignal(SignalName.visual_update_requested, shouldEyeOpen);
    }

    private T? ResolveNodePath<T>(NodePath path) where T : Node
    {
        if (path.IsEmpty)
        {
            return null;
        }

        if (path.ToString().StartsWith("/") && !IsInsideTree())
        {
            return null;
        }

        return GetNodeOrNull<T>(path);
    }
}
