using System.Collections.Generic;
using Godot;

[GlobalClass]
public partial class ProjectedObservationField : Area2D
{
    private static readonly StringName SetProjectedObservationSourceMethod = new("set_projected_observation_source");

    [Signal] public delegate void field_activatedEventHandler();
    [Signal] public delegate void field_deactivatedEventHandler();

    [Export(PropertyHint.Range, "16,512,1,suffix:px")] public float field_radius = 144.0f;
    [Export(PropertyHint.Range, "16,512,1,suffix:px")] public float visual_base_radius = 144.0f;
    [Export(PropertyHint.Range, "0.1,20,0.1,suffix:s")] public float duration_seconds = 4.0f;

    private readonly HashSet<Node> _receivers = new();
    private CollisionShape2D? _collisionShape;
    private Node2D? _visualRoot;
    private long _sourceId;
    private float _remainingSeconds;
    private bool _active;

    public override void _Ready()
    {
        _sourceId = (long)GetInstanceId();
        _collisionShape = GetNodeOrNull<CollisionShape2D>("CollisionShape2D");
        _visualRoot = GetNodeOrNull<Node2D>("VisualRoot") ?? GetNodeOrNull<Node2D>("FieldVisual");
        BodyEntered += OnBodyEntered;
        BodyExited += OnBodyExited;
        AreaEntered += OnAreaEntered;
        AreaExited += OnAreaExited;
        SetFieldRadius(field_radius);
        Deactivate();
    }

    public override void _ExitTree()
    {
        ClearReceivers();
    }

    public override void _Process(double delta)
    {
        if (!_active)
        {
            return;
        }

        _remainingSeconds -= (float)delta;
        if (_remainingSeconds <= 0.0f)
        {
            Deactivate();
        }
    }

    public void activate(float durationSeconds = -1.0f, float radius = -1.0f)
    {
        if (radius > 0.0f)
        {
            SetFieldRadius(radius);
        }

        _remainingSeconds = Mathf.Max(durationSeconds > 0.0f ? durationSeconds : duration_seconds, 0.05f);
        _active = true;
        Visible = true;
        Monitoring = true;
        Monitorable = true;
        if (_collisionShape != null)
        {
            _collisionShape.Disabled = false;
        }

        ApplyOverlaps();
        EmitSignal(SignalName.field_activated);
    }

    public void deactivate() => Deactivate();
    public bool is_active() => _active;
    public float get_remaining_seconds() => _remainingSeconds;
    public float get_field_radius() => field_radius;
    public long get_source_id() => _sourceId;

    public void apply_to_receiver(Node receiver)
    {
        if (!_active)
        {
            return;
        }

        ApplyReceiver(receiver);
    }

    private void SetFieldRadius(float radius)
    {
        field_radius = Mathf.Max(radius, 1.0f);
        if (_collisionShape?.Shape is CircleShape2D circle)
        {
            circle.Radius = field_radius;
        }

        if (_visualRoot != null)
        {
            _visualRoot.Scale = Vector2.One * (field_radius / Mathf.Max(visual_base_radius, 1.0f));
        }
    }

    private void Deactivate()
    {
        ClearReceivers();
        _active = false;
        _remainingSeconds = 0.0f;
        Visible = false;
        Monitoring = false;
        Monitorable = false;
        if (_collisionShape != null)
        {
            _collisionShape.Disabled = true;
        }

        EmitSignal(SignalName.field_deactivated);
    }

    private void ApplyOverlaps()
    {
        foreach (var body in GetOverlappingBodies())
        {
            ApplyReceiver(body);
        }

        foreach (var area in GetOverlappingAreas())
        {
            ApplyReceiver(area);
        }
    }

    private void OnBodyEntered(Node2D body) => ApplyReceiver(body);
    private void OnAreaEntered(Area2D area) => ApplyReceiver(area);
    private void OnBodyExited(Node2D body) => ClearReceiver(body);
    private void OnAreaExited(Area2D area) => ClearReceiver(area);

    private void ApplyReceiver(Node node)
    {
        foreach (var receiver in ObservationReceiverSearch.FindReceivers(node, SetProjectedObservationSourceMethod))
        {
            if (!_receivers.Add(receiver))
            {
                continue;
            }

            receiver.Call(SetProjectedObservationSourceMethod, _sourceId, true);
        }
    }

    private void ClearReceiver(Node node)
    {
        foreach (var receiver in ObservationReceiverSearch.FindReceivers(node, SetProjectedObservationSourceMethod))
        {
            if (!_receivers.Remove(receiver))
            {
                continue;
            }

            if (GodotObject.IsInstanceValid(receiver))
            {
                receiver.Call(SetProjectedObservationSourceMethod, _sourceId, false);
            }
        }
    }

    private void ClearReceivers()
    {
        foreach (var receiver in _receivers)
        {
            if (GodotObject.IsInstanceValid(receiver))
            {
                receiver.Call(SetProjectedObservationSourceMethod, _sourceId, false);
            }
        }

        _receivers.Clear();
    }
}
