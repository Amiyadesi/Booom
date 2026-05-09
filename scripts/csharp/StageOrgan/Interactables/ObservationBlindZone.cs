using System.Collections.Generic;
using Godot;

[GlobalClass]
public partial class ObservationBlindZone : Area2D
{
    private static readonly StringName SetBlindObservationSourceMethod = new("set_blind_observation_source");

    [Export] public bool starts_active = true;
    [Export(PropertyHint.Layers2DPhysics)] public uint player_collision_mask = 2;
    [Export(PropertyHint.Layers2DPhysics)] public uint receiver_collision_mask = 64;

    private readonly HashSet<Node> _receivers = new();
    private long _sourceId;
    private bool _active;

    public override void _Ready()
    {
        _sourceId = (long)GetInstanceId();
        CollisionLayer = 0;
        CollisionMask |= player_collision_mask | receiver_collision_mask;
        BodyEntered += OnBodyEntered;
        BodyExited += OnBodyExited;
        AreaEntered += OnAreaEntered;
        AreaExited += OnAreaExited;
        _active = !starts_active;
        set_active(starts_active);
    }

    public override void _ExitTree()
    {
        ClearReceivers();
    }

    public void set_active(bool active)
    {
        if (_active == active)
        {
            return;
        }

        _active = active;
        Visible = active;
        Monitoring = active;
        Monitorable = active;

        if (_active)
        {
            ApplyOverlaps();
        }
        else
        {
            ClearReceivers();
        }
    }

    public bool is_active() => _active;
    public long get_source_id() => _sourceId;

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
        if (!_active)
        {
            return;
        }

        foreach (var receiver in ObservationReceiverSearch.FindReceivers(node, SetBlindObservationSourceMethod))
        {
            if (!_receivers.Add(receiver))
            {
                continue;
            }

            receiver.Call(SetBlindObservationSourceMethod, _sourceId, true);
        }
    }

    private void ClearReceiver(Node node)
    {
        foreach (var receiver in ObservationReceiverSearch.FindReceivers(node, SetBlindObservationSourceMethod))
        {
            if (!_receivers.Remove(receiver))
            {
                continue;
            }

            if (GodotObject.IsInstanceValid(receiver))
            {
                receiver.Call(SetBlindObservationSourceMethod, _sourceId, false);
            }
        }
    }

    private void ClearReceivers()
    {
        foreach (var receiver in _receivers)
        {
            if (GodotObject.IsInstanceValid(receiver))
            {
                receiver.Call(SetBlindObservationSourceMethod, _sourceId, false);
            }
        }

        _receivers.Clear();
    }
}
