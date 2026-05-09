using Godot;
using Godot.Collections;

[Tool]
[GlobalClass]
public partial class LaserBeam2D : Area2D, ISerializationListener
{
    [Signal] public delegate void beam_updatedEventHandler(Vector2 startGlobal, Vector2 endGlobal);
    [Signal] public delegate void beam_startedEventHandler(Vector2 sourceGlobal, Vector2 direction);
    [Signal] public delegate void beam_stoppedEventHandler();
    [Signal] public delegate void beam_impactEventHandler(Vector2 globalPosition, Vector2 normalDirection, bool isClash, float intensity);

    public static readonly StringName PLAYER_TEAM = new("player");
    public static readonly StringName BOSS_TEAM = new("boss");
    public static readonly StringName LASER_GROUP = new("laser_beams");

    private float _thickness = 8.0f;
    private float _collisionWidthMultiplier = 1.0f;
    private Color _beamColor = new(0.2f, 0.95f, 1.0f, 0.92f);
    private float _glowNearWidthMultiplier = 1.65f;
    private float _glowFarWidthMultiplier = 2.6f;
    private float _glowNearAlpha = 0.1f;
    private float _glowFarAlpha = 0.09f;
    private float _visualLengthRatio = 1.0f;
    private float _editorPreviewLength = 320.0f;
    private Vector2 _editorPreviewDirection = Vector2.Right;

    [Export] public StringName team = PLAYER_TEAM;

    [Export] public int damage = 1;

    [Export(PropertyHint.Range, "1.0,256.0,1.0")]
    public float thickness
    {
        get => _thickness;
        set
        {
            _thickness = value;
            RefreshShapeOrEditorPreview();
        }
    }

    [Export(PropertyHint.Range, "0.1,3.0,0.05")]
    public float collision_width_multiplier
    {
        get => _collisionWidthMultiplier;
        set
        {
            _collisionWidthMultiplier = value;
            RefreshShapeOrEditorPreview();
        }
    }

    [Export]
    public Color beam_color
    {
        get => _beamColor;
        set
        {
            _beamColor = value;
            ApplyVisualColors();
            RefreshEditorPreviewIfNeeded();
        }
    }

    [Export(PropertyHint.Range, "0.02,2.0,0.01,suffix:s")] public float hit_interval = 0.12f;
    [Export] public bool starts_active = false;

    [ExportGroup("Visual Feel")]
    [Export(PropertyHint.Range, "0.01,1.0,0.01,suffix:s")] public float laser_open_seconds = 0.09f;
    [Export(PropertyHint.Range, "0.01,1.0,0.01,suffix:s")] public float laser_close_seconds = 0.16f;
    [Export(PropertyHint.Range, "0.0,1.0,0.01")] public float pulse_width_factor = 0.10f;
    [Export(PropertyHint.Range, "0.04,2.0,0.01,suffix:s")] public float pulse_seconds = 0.18f;
    [Export] public bool fade_out_while_closing = true;

    [ExportGroup("Width And Glow")]
    [Export(PropertyHint.Range, "0.0,4.0,0.01")]
    public float glow_near_width_multiplier
    {
        get => _glowNearWidthMultiplier;
        set
        {
            _glowNearWidthMultiplier = value;
            RefreshShapeOrEditorPreview();
        }
    }

    [Export(PropertyHint.Range, "0.0,8.0,0.01")]
    public float glow_far_width_multiplier
    {
        get => _glowFarWidthMultiplier;
        set
        {
            _glowFarWidthMultiplier = value;
            RefreshShapeOrEditorPreview();
        }
    }

    [Export(PropertyHint.Range, "0.0,1.0,0.01")]
    public float glow_near_alpha
    {
        get => _glowNearAlpha;
        set
        {
            _glowNearAlpha = value;
            ApplyVisualColors();
            RefreshEditorPreviewIfNeeded();
        }
    }

    [Export(PropertyHint.Range, "0.0,1.0,0.01")]
    public float glow_far_alpha
    {
        get => _glowFarAlpha;
        set
        {
            _glowFarAlpha = value;
            ApplyVisualColors();
            RefreshEditorPreviewIfNeeded();
        }
    }

    [ExportGroup("Editor Preview")]
    [Export(PropertyHint.Range, "1.0,4096.0,1.0,suffix:px")]
    public float length
    {
        get => _editorPreviewLength;
        set
        {
            _editorPreviewLength = Mathf.Max(value, 1.0f);
            RefreshEditorPreviewIfNeeded();
        }
    }

    [Export]
    public Vector2 direction
    {
        get => _editorPreviewDirection;
        set
        {
            _editorPreviewDirection = value.IsZeroApprox() ? Vector2.Right : value.Normalized();
            RefreshEditorPreviewIfNeeded();
        }
    }

    [ExportGroup("Fx Events")]
    [Export] public bool use_local_fx = true;
    [Export] public bool use_local_muzzle_fx = true;
    [Export] public bool use_local_impact_fx = true;
    [Export(PropertyHint.Range, "0.01,0.5,0.01,suffix:s")] public float edge_impact_emit_interval = 0.05f;
    [Export(PropertyHint.Range, "0.01,0.5,0.01,suffix:s")] public float clash_emit_interval = 0.035f;
    [Export(PropertyHint.Range, "0.2,5.0,0.1")] public float edge_impact_intensity = 1.0f;
    [Export(PropertyHint.Range, "0.2,8.0,0.1")] public float clash_intensity = 2.8f;

    public float _visual_length_ratio
    {
        get => _visualLengthRatio;
        set
        {
            _visualLengthRatio = Mathf.Clamp(value, 0.0f, 1.0f);
            RefreshShapeOrEditorPreview();
        }
    }

    private Vector2 _sourceGlobal = Vector2.Zero;
    private Vector2 _direction = Vector2.Right;
    private bool _active = false;
    private Vector2 _baseEndGlobal = Vector2.Zero;
    private Vector2 _endGlobal = Vector2.Zero;
    private bool _hasClash = false;
    private readonly Dictionary<GodotObject, float> _hitCooldowns = new();
    private float _pulseTime = 0.0f;
    private float _visualWidthMultiplier = 1.0f;
    private float _impactTimer = 0.0f;
    private bool _lastImpactWasClash = false;
    private bool _isClosing = false;
    private Vector2 _closeStartGlobal = Vector2.Zero;
    private Vector2 _closeEndGlobal = Vector2.Zero;
    private Tween? _visualTween;

    private Line2D? _glowLineFar;
    private Line2D? _glowLineNear;
    private Line2D? _line;
    private CollisionShape2D? _collisionShape;
    private GpuParticles2D? _muzzleFlashParticles;
    private GpuParticles2D? _muzzleStreamParticles;
    private GpuParticles2D? _edgeImpactParticles;
    private GpuParticles2D? _clashParticles;
    private PointLight2D? _muzzleLight;
    private PointLight2D? _impactLight;

    public override void _Ready()
    {
        ResolvePreviewNodes();
        EnsureLineMaterialInstance();

        if (Engine.IsEditorHint())
        {
            RefreshEditorPreview();
            return;
        }

        AddToGroup(LASER_GROUP);
        ApplyTeamCollisionMask();
        ApplyVisualColors();
        SetLocalFxEmitting(false, false, false);
        set_active(starts_active);
    }

    public override void _Process(double delta)
    {
        if (Engine.IsEditorHint())
        {
            RefreshEditorPreview();
            return;
        }

        if (!Visible)
        {
            return;
        }

        _pulseTime += (float)delta;
        var period = Mathf.Max(pulse_seconds, 0.001f);
        _visualWidthMultiplier = 1.0f + Mathf.Sin(_pulseTime * Mathf.Tau / period) * pulse_width_factor;
        UpdateShape();
    }

    public override void _PhysicsProcess(double delta)
    {
        if (!_active)
        {
            return;
        }

        TickHitCooldowns((float)delta);
        RefreshBeam((float)delta);
        ApplyOverlappingHits();
    }

    public void OnBeforeSerialize()
    {
        _glowLineFar = null;
        _glowLineNear = null;
        _line = null;
        _collisionShape = null;
        _muzzleFlashParticles = null;
        _muzzleStreamParticles = null;
        _edgeImpactParticles = null;
        _clashParticles = null;
        _muzzleLight = null;
        _impactLight = null;
        _visualTween = null;
    }

    public void OnAfterDeserialize()
    {
        if (Engine.IsEditorHint())
        {
            CallDeferred(nameof(RefreshEditorPreview));
        }
    }

    public void RefreshEditorPreview()
    {
        if (!Engine.IsEditorHint())
        {
            return;
        }

        ResolvePreviewNodes();
        EnsureLineMaterialInstance();
        _direction = _editorPreviewDirection.IsZeroApprox() ? Vector2.Right : _editorPreviewDirection.Normalized();
        Visible = true;
        Monitoring = false;
        Monitorable = false;

        var localStart = Vector2.Zero;
        var localEnd = _direction * Mathf.Max(_editorPreviewLength, 1.0f);
        var visualWidth = Mathf.Max(thickness, 0.01f);
        var collisionWidth = Mathf.Max(thickness * collision_width_multiplier, 0.1f);

        ApplyVisualColors();
        SetLinePointsAndWidth(_line, localStart, localEnd, visualWidth);
        ApplyEditorPreviewShaderParameters();
        SetLinePointsAndWidth(_glowLineFar, localStart, localEnd, visualWidth * glow_far_width_multiplier);
        SetLinePointsAndWidth(_glowLineNear, localStart, localEnd, visualWidth * glow_near_width_multiplier);

        if (_collisionShape != null)
        {
            if (_collisionShape.Shape is not RectangleShape2D rectShape)
            {
                rectShape = new RectangleShape2D();
                _collisionShape.Shape = rectShape;
            }
            rectShape.Size = new Vector2(Mathf.Max(_editorPreviewLength, 1.0f), collisionWidth);
            _collisionShape.Position = (localStart + localEnd) * 0.5f;
            _collisionShape.Rotation = _direction.Angle();
            _collisionShape.Disabled = false;
        }

        SetLocalFxEmitting(false, false, false);
        UpdateChildFxTransform(localStart, localEnd);
    }

    private void ApplyEditorPreviewShaderParameters()
    {
        if (!Engine.IsEditorHint() || _line?.Material is not ShaderMaterial)
        {
            return;
        }

        UpdateShaderParameters(1.0f);
    }

    private void ResolvePreviewNodes()
    {
        _glowLineFar = GetNodeOrNull<Line2D>("GlowLineFar");
        _glowLineNear = GetNodeOrNull<Line2D>("GlowLineNear");
        _line = GetNodeOrNull<Line2D>("Line2D");
        _collisionShape = GetNodeOrNull<CollisionShape2D>("CollisionShape2D");
        _muzzleFlashParticles = GetNodeOrNull<GpuParticles2D>("MuzzleFlashParticles");
        _muzzleStreamParticles = GetNodeOrNull<GpuParticles2D>("MuzzleStreamParticles");
        _edgeImpactParticles = GetNodeOrNull<GpuParticles2D>("EdgeImpactParticles");
        _clashParticles = GetNodeOrNull<GpuParticles2D>("ClashParticles");
        _muzzleLight = GetNodeOrNull<PointLight2D>("MuzzleLight");
        _impactLight = GetNodeOrNull<PointLight2D>("ImpactLight");
    }

    private void EnsureLineMaterialInstance()
    {
        if (_line?.Material == null)
        {
            return;
        }

        var shouldDuplicate = !string.IsNullOrEmpty(_line.Material.ResourcePath) || !Engine.IsEditorHint();
        if (!shouldDuplicate)
        {
            return;
        }

        if (_line.Material.Duplicate() is Material material)
        {
            material.ResourceLocalToScene = true;
            _line.Material = material;
        }
    }

    private void RefreshShapeOrEditorPreview()
    {
        if (Engine.IsEditorHint())
        {
            RefreshEditorPreview();
            return;
        }

        UpdateShape();
    }

    private void RefreshEditorPreviewIfNeeded()
    {
        if (Engine.IsEditorHint())
        {
            RefreshEditorPreview();
        }
    }

    public void set_source(Vector2 sourceGlobal, Vector2 direction)
    {
        _sourceGlobal = sourceGlobal;
        _direction = direction.IsZeroApprox() ? Vector2.Right : direction.Normalized();

        if (_active)
        {
            RefreshBeam(0.0f);
        }
        else if (Visible && !_isClosing)
        {
            GlobalPosition = _sourceGlobal;
            UpdateShape();
        }
    }

    public void set_active(bool active)
    {
        ApplyTeamCollisionMask();
        if (active)
        {
            if (_active)
            {
                return;
            }

            _isClosing = false;
            _active = true;
            Visible = true;
            SetPhysicsActiveDeferred(true);
            SetCollisionShapeDisabledDeferred(false);
            _hitCooldowns.Clear();
            _visual_length_ratio = 0.0f;
            _pulseTime = 0.0f;
            StartOpenTween();
            PlayMuzzleFx();
            RefreshBeam(0.0f);
            EmitSignal(SignalName.beam_started, _sourceGlobal, _direction);
            return;
        }

        if (_isClosing)
        {
            return;
        }
        if (!_active && !Visible)
        {
            return;
        }

        FreezeCurrentVisualSegmentForFlattenClose();
        _active = false;
        _isClosing = true;
        SetPhysicsActiveDeferred(false);
        SetCollisionShapeDisabledDeferred(true);
        _hitCooldowns.Clear();
        StopContinuousFx();
        StartCloseTween();
        EmitSignal(SignalName.beam_stopped);
    }

    public bool is_active() => _active;
    public StringName get_team() => team;
    public Vector2 get_segment_start() => _sourceGlobal;
    public Vector2 get_segment_end() => _endGlobal;
    public Vector2 get_base_segment_end() => _baseEndGlobal;
    public void force_update_beam() => RefreshBeam(0.0f);

    private void FreezeCurrentVisualSegmentForFlattenClose()
    {
        var visibleEndGlobal = _sourceGlobal + (_endGlobal - _sourceGlobal) * _visual_length_ratio;
        _closeStartGlobal = _sourceGlobal;
        _closeEndGlobal = visibleEndGlobal;
        _visual_length_ratio = 1.0f;
    }

    private void RefreshBeam(float delta = 0.0f)
    {
        var viewportEnd = _clip_ray_to_viewport(_sourceGlobal, _direction);
        _baseEndGlobal = GetBlockedEnd(viewportEnd);
        _endGlobal = GetStalemateEnd(_baseEndGlobal);
        GlobalPosition = _sourceGlobal;
        UpdateShape();
        UpdateImpactFx(delta);
        EmitSignal(SignalName.beam_updated, _sourceGlobal, _endGlobal);
    }

    private Vector2 GetBlockedEnd(Vector2 defaultEnd)
    {
        if (CollisionMask == 0 || _sourceGlobal.DistanceSquaredTo(defaultEnd) <= 0.001f)
        {
            return defaultEnd;
        }

        var world = GetWorld2D();
        if (world == null)
        {
            return defaultEnd;
        }

        var query = PhysicsRayQueryParameters2D.Create(_sourceGlobal, defaultEnd);
        query.CollisionMask = CollisionMask;
        query.CollideWithAreas = true;
        query.CollideWithBodies = true;
        var exclude = new Array<Rid> { GetRid() };
        foreach (var node in GetTree().GetNodesInGroup(LASER_GROUP))
        {
            if (node is CollisionObject2D laserObject)
            {
                exclude.Add(laserObject.GetRid());
            }
        }
        query.Exclude = exclude;

        var result = world.DirectSpaceState.IntersectRay(query);
        if (result.Count == 0 || !result.ContainsKey("position"))
        {
            return defaultEnd;
        }

        var collider = result.ContainsKey("collider") ? result["collider"].AsGodotObject() : null;
        if (collider != null && collider.HasMethod("receive_hit") && GetCooldown(collider) <= 0.0f)
        {
            if (collider.Call("receive_hit", this).AsBool())
            {
                _hitCooldowns[collider] = hit_interval;
            }
        }

        return result["position"].AsVector2();
    }

    private Vector2 _clip_ray_to_viewport(Vector2 sourceGlobal, Vector2 directionGlobal)
    {
        var viewport = GetViewport();
        if (viewport == null)
        {
            return sourceGlobal + directionGlobal * 4096.0f;
        }

        var canvasTransform = viewport.CanvasTransform;
        var sourceViewport = canvasTransform * sourceGlobal;
        var directionViewport = canvasTransform.BasisXform(directionGlobal).Normalized();
        if (directionViewport.IsZeroApprox())
        {
            return sourceGlobal;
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
            var fallbackSize = GetProjectViewportSize();
            if (viewportRect.Size.X <= 64.0f && viewportRect.Size.Y <= 64.0f && fallbackSize.X > 0.0f && fallbackSize.Y > 0.0f)
            {
                viewportRect = new Rect2(Vector2.Zero, fallbackSize);
            }
        }
        var maxDistance = float.PositiveInfinity;
        if (directionViewport.X > 0.0f)
        {
            maxDistance = Mathf.Min(maxDistance, (viewportRect.End.X - sourceViewport.X) / directionViewport.X);
        }
        else if (directionViewport.X < 0.0f)
        {
            maxDistance = Mathf.Min(maxDistance, (viewportRect.Position.X - sourceViewport.X) / directionViewport.X);
        }

        if (directionViewport.Y > 0.0f)
        {
            maxDistance = Mathf.Min(maxDistance, (viewportRect.End.Y - sourceViewport.Y) / directionViewport.Y);
        }
        else if (directionViewport.Y < 0.0f)
        {
            maxDistance = Mathf.Min(maxDistance, (viewportRect.Position.Y - sourceViewport.Y) / directionViewport.Y);
        }

        if (float.IsInfinity(maxDistance) || float.IsNaN(maxDistance) || maxDistance < 0.0f)
        {
            return sourceGlobal;
        }

        var endViewport = sourceViewport + directionViewport * maxDistance;
        return canvasTransform.AffineInverse() * endViewport;
    }

    private Vector2 GetStalemateEnd(Vector2 defaultEnd)
    {
        var closestEnd = defaultEnd;
        var closestDistance = _sourceGlobal.DistanceSquaredTo(defaultEnd);
        _hasClash = false;

        foreach (var node in GetTree().GetNodesInGroup(LASER_GROUP))
        {
            if (node is not LaserBeam2D other || other == this || !other.is_active() || other.get_team() == team)
            {
                continue;
            }

            var intersection = _segment_intersection(
                _sourceGlobal,
                defaultEnd,
                other.get_segment_start(),
                other.get_base_segment_end()
            );
            if (intersection == null)
            {
                continue;
            }

            var point = intersection.Value;
            var distance = _sourceGlobal.DistanceSquaredTo(point);
            if (distance < closestDistance)
            {
                closestDistance = distance;
                closestEnd = point;
                _hasClash = true;
            }
        }

        return closestEnd;
    }

    private Vector2? _segment_intersection(Vector2 aStart, Vector2 aEnd, Vector2 bStart, Vector2 bEnd)
    {
        var r = aEnd - aStart;
        var s = bEnd - bStart;
        var denominator = r.Cross(s);

        if (Mathf.IsZeroApprox(denominator))
        {
            if (!Mathf.IsZeroApprox((bStart - aStart).Cross(r)))
            {
                return null;
            }
            if (r.Dot(s) >= 0.0f)
            {
                return null;
            }
            var midpoint = (aStart + bStart) * 0.5f;
            return PointOnSegment(midpoint, aStart, aEnd) && PointOnSegment(midpoint, bStart, bEnd) ? midpoint : null;
        }

        var offset = bStart - aStart;
        var t = offset.Cross(s) / denominator;
        var u = offset.Cross(r) / denominator;
        if (t < 0.0f || t > 1.0f || u < 0.0f || u > 1.0f)
        {
            return null;
        }
        return aStart + r * t;
    }

    private static bool PointOnSegment(Vector2 point, Vector2 start, Vector2 end)
    {
        var segment = end - start;
        if (segment.LengthSquared() <= 0.001f)
        {
            return point.DistanceSquaredTo(start) <= 0.001f;
        }
        var projected = (point - start).Dot(segment) / segment.LengthSquared();
        return projected >= 0.0f && projected <= 1.0f && Mathf.IsZeroApprox((point - start).Cross(segment));
    }

    private static Vector2 GetProjectViewportSize()
    {
        var width = ProjectSettings.GetSetting("display/window/size/viewport_width").AsSingle();
        var height = ProjectSettings.GetSetting("display/window/size/viewport_height").AsSingle();
        return new Vector2(width, height);
    }

    private void UpdateShape()
    {
        if (_line == null || _collisionShape == null)
        {
            return;
        }

        var localStart = Vector2.Zero;
        var localEnd = Vector2.Zero;
        var fullVector = Vector2.Zero;

        if (_isClosing && !_active)
        {
            var closeCenterGlobal = (_closeStartGlobal + _closeEndGlobal) * 0.5f;
            fullVector = _closeEndGlobal - _closeStartGlobal;
            var halfVisualVector = fullVector * 0.5f;
            GlobalPosition = closeCenterGlobal;
            localStart = -halfVisualVector;
            localEnd = halfVisualVector;
        }
        else
        {
            fullVector = _endGlobal - _sourceGlobal;
            localEnd = fullVector * _visual_length_ratio;
        }

        var visualVector = localEnd - localStart;
        var visualLength = visualVector.Length();
        var closeWidthFactor = _isClosing && !_active ? _visual_length_ratio : 1.0f;
        var visualWidth = Mathf.Max(thickness * _visualWidthMultiplier * closeWidthFactor, 0.01f);
        var collisionWidth = Mathf.Max(thickness * collision_width_multiplier, 0.1f);

        ApplyVisualColors();
        if (_line.Material is ShaderMaterial)
        {
            UpdateShaderParameters(_isClosing ? 1.0f : _visual_length_ratio);
            var shaderLocalEnd = !_isClosing ? fullVector : _closeEndGlobal - _closeStartGlobal;
            SetLinePointsAndWidth(_line, localStart, localStart + shaderLocalEnd, visualWidth);
        }
        else
        {
            SetLinePointsAndWidth(_line, localStart, localEnd, visualWidth);
        }

        SetLinePointsAndWidth(_glowLineFar, localStart, localEnd, visualWidth * glow_far_width_multiplier);
        SetLinePointsAndWidth(_glowLineNear, localStart, localEnd, visualWidth * glow_near_width_multiplier);

        if (_collisionShape.Shape is not RectangleShape2D rectShape)
        {
            rectShape = new RectangleShape2D();
            _collisionShape.Shape = rectShape;
        }

        rectShape.Size = new Vector2(Mathf.Max(visualLength, 1.0f), collisionWidth);
        _collisionShape.Position = (localStart + localEnd) * 0.5f;
        _collisionShape.Rotation = visualLength > 0.001f ? visualVector.Angle() : _direction.Angle();
        SetCollisionShapeDisabledDeferred(!_active || visualLength <= 0.001f);

        UpdateChildFxTransform(localStart, localEnd);
    }

    private void SetPhysicsActiveDeferred(bool active)
    {
        SetDeferred(Area2D.PropertyName.Monitoring, active);
        SetDeferred(Area2D.PropertyName.Monitorable, active);
    }

    private void SetCollisionShapeDisabledDeferred(bool disabled)
    {
        _collisionShape?.SetDeferred(CollisionShape2D.PropertyName.Disabled, disabled);
    }

    private void UpdateShaderParameters(float currentProgress)
    {
        if (_line?.Material is not ShaderMaterial material)
        {
            return;
        }

        material.SetShaderParameter("progress", currentProgress);

        var alphaMultiplier = 1.0f;
        if (fade_out_while_closing && _isClosing && !_active)
        {
            alphaMultiplier = Mathf.SmoothStep(0.0f, 1.0f, _visual_length_ratio);
        }

        var color = beam_color;
        color.A *= alphaMultiplier;
        material.SetShaderParameter("color", color);
    }

    private static void SetLinePointsAndWidth(Line2D? line, Vector2 visualStart, Vector2 visualEnd, float widthValue)
    {
        if (line == null)
        {
            return;
        }
        line.Points = new[] { visualStart, visualEnd };
        line.Width = widthValue;
    }

    private void UpdateChildFxTransform(Vector2 localStart, Vector2 localEnd)
    {
        var beamVector = localEnd - localStart;
        var beamAngle = beamVector.LengthSquared() > 0.001f ? beamVector.Angle() : _direction.Angle();

        if (_muzzleFlashParticles != null)
        {
            _muzzleFlashParticles.Position = localStart;
            _muzzleFlashParticles.Rotation = beamAngle;
        }
        if (_muzzleStreamParticles != null)
        {
            _muzzleStreamParticles.Position = localStart;
            _muzzleStreamParticles.Rotation = beamAngle;
        }
        if (_edgeImpactParticles != null)
        {
            _edgeImpactParticles.Position = localEnd;
            _edgeImpactParticles.Rotation = beamAngle + Mathf.Pi;
        }
        if (_clashParticles != null)
        {
            _clashParticles.Position = localEnd;
            _clashParticles.Rotation = beamAngle + Mathf.Pi;
        }
        if (_muzzleLight != null)
        {
            _muzzleLight.Position = localStart;
        }
        if (_impactLight != null)
        {
            _impactLight.Position = localEnd;
        }
    }

    private void UpdateImpactFx(float delta)
    {
        if (!_active)
        {
            return;
        }

        var impactInterval = _hasClash ? clash_emit_interval : edge_impact_emit_interval;
        var intensity = _hasClash ? clash_intensity : edge_impact_intensity;
        var isNewType = _lastImpactWasClash != _hasClash;
        _impactTimer -= delta;
        if (_impactTimer <= 0.0f || isNewType)
        {
            _impactTimer = impactInterval;
            EmitSignal(SignalName.beam_impact, _endGlobal, -_direction, _hasClash, intensity);
            _lastImpactWasClash = _hasClash;
        }
        UpdateLocalImpactParticles(_hasClash);
    }

    private void UpdateLocalImpactParticles(bool isClash)
    {
        if (!use_local_fx || !use_local_impact_fx)
        {
            if (_edgeImpactParticles != null) _edgeImpactParticles.Emitting = false;
            if (_clashParticles != null) _clashParticles.Emitting = false;
            return;
        }
        if (_edgeImpactParticles != null) _edgeImpactParticles.Emitting = _active && !isClash;
        if (_clashParticles != null) _clashParticles.Emitting = _active && isClash;
    }

    private void SetLocalFxEmitting(bool muzzleStream, bool edgeImpact, bool clash)
    {
        if (_muzzleStreamParticles != null) _muzzleStreamParticles.Emitting = muzzleStream;
        if (_edgeImpactParticles != null) _edgeImpactParticles.Emitting = edgeImpact;
        if (_clashParticles != null) _clashParticles.Emitting = clash;
    }

    private void PlayMuzzleFx()
    {
        if (!use_local_fx || !use_local_muzzle_fx)
        {
            return;
        }
        if (_muzzleFlashParticles != null)
        {
            _muzzleFlashParticles.Restart();
            _muzzleFlashParticles.Emitting = true;
        }
        if (_muzzleStreamParticles != null)
        {
            _muzzleStreamParticles.Emitting = true;
        }
    }

    private void StopContinuousFx()
    {
        if (_muzzleStreamParticles != null) _muzzleStreamParticles.Emitting = false;
        if (_edgeImpactParticles != null) _edgeImpactParticles.Emitting = false;
        if (_clashParticles != null) _clashParticles.Emitting = false;
    }

    private void StartOpenTween()
    {
        KillVisualTween();
        _visualTween = CreateTween();
        _visualTween.TweenProperty(this, "_visual_length_ratio", 1.0f, laser_open_seconds)
            .SetTrans(Tween.TransitionType.Back)
            .SetEase(Tween.EaseType.Out);
    }

    private void StartCloseTween()
    {
        KillVisualTween();
        _visualTween = CreateTween();
        _visualTween.TweenProperty(this, "_visual_length_ratio", 0.0f, laser_close_seconds)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.In);
        _visualTween.Finished += () =>
        {
            if (_active)
            {
                return;
            }
            Visible = false;
            _isClosing = false;
            _baseEndGlobal = _sourceGlobal;
            _endGlobal = _sourceGlobal;
            GlobalPosition = _sourceGlobal;
            UpdateShape();
        };
    }

    private void KillVisualTween()
    {
        if (_visualTween != null && GodotObject.IsInstanceValid(_visualTween))
        {
            _visualTween.Kill();
        }
    }

    private void ApplyVisualColors()
    {
        var alphaMultiplier = 1.0f;
        if (fade_out_while_closing && _isClosing && !_active)
        {
            alphaMultiplier = Mathf.SmoothStep(0.0f, 1.0f, _visual_length_ratio);
        }

        if (_line != null)
        {
            _line.DefaultColor = ColorWithAlphaFactor(beam_color, alphaMultiplier);
        }
        if (_glowLineNear != null)
        {
            _glowLineNear.DefaultColor = ColorWithAlphaFactor(beam_color, glow_near_alpha * alphaMultiplier);
        }
        if (_glowLineFar != null)
        {
            _glowLineFar.DefaultColor = ColorWithAlphaFactor(beam_color, glow_far_alpha * alphaMultiplier);
        }
        if (_muzzleLight != null)
        {
            _muzzleLight.Color = new Color(beam_color.R, beam_color.G, beam_color.B, 1.0f);
            _muzzleLight.Energy = 0.58f * alphaMultiplier;
        }
        if (_impactLight != null)
        {
            _impactLight.Color = new Color(beam_color.R, beam_color.G, beam_color.B, 1.0f);
            _impactLight.Energy = _active || _isClosing ? 0.38f * alphaMultiplier : 0.0f;
        }
    }

    private static Color ColorWithAlphaFactor(Color color, float alphaFactor)
    {
        return new Color(color.R, color.G, color.B, Mathf.Clamp(color.A * alphaFactor, 0.0f, 1.0f));
    }

    private void ApplyTeamCollisionMask()
    {
        if (team == PLAYER_TEAM)
        {
            CollisionLayer = 4;
            CollisionMask = 16 | 64 | 128;
        }
        else if (team == BOSS_TEAM)
        {
            CollisionLayer = 4;
            CollisionMask = 8 | 64;
        }
        else
        {
            CollisionLayer = 4;
            CollisionMask = 64;
        }
    }

    private void TickHitCooldowns(float delta)
    {
        var keys = new Array<GodotObject>(_hitCooldowns.Keys);
        foreach (var area in keys)
        {
            if (!GodotObject.IsInstanceValid(area))
            {
                _hitCooldowns.Remove(area);
                continue;
            }
            _hitCooldowns[area] = _hitCooldowns[area] - delta;
        }
    }

    private void ApplyOverlappingHits()
    {
        if (!CanApplyOverlappingHits())
        {
            return;
        }

        foreach (var area in GetOverlappingAreas())
        {
            if (!area.HasMethod("receive_hit") || GetCooldown(area) > 0.0f)
            {
                continue;
            }
            if (area.Call("receive_hit", this).AsBool())
            {
                _hitCooldowns[area] = hit_interval;
            }
        }
    }

    private bool CanApplyOverlappingHits()
    {
        return _active && !_isClosing && IsInsideTree() && Monitoring;
    }

    private float GetCooldown(GodotObject area)
    {
        return _hitCooldowns.TryGetValue(area, out var cooldown) ? cooldown : 0.0f;
    }
}
