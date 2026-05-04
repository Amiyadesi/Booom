using System.Collections.Generic;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class ElectricFlicker2D : Node2D
{
    [Export] public Array light_paths = new();
    [Export] public PackedScene? burst_particles_scene;
    [Export] public PackedScene? observation_burst_scene;
    [Export] public NodePath burst_anchor_path = new("");
    [Export] public NodePath observation_anchor_path = new("");
    [Export(PropertyHint.Range, "0.02,1.0,0.01,suffix:s")] public float pulse_interval = 0.055f;
    [Export(PropertyHint.Range, "0.0,8.0,0.05")] public float min_energy = 0.15f;
    [Export(PropertyHint.Range, "0.0,8.0,0.05")] public float max_energy = 1.55f;
    [Export(PropertyHint.Range, "0.0,8.0,0.05")] public float end_energy = 0.9f;

    private readonly List<Light2D> _lights = new();
    private readonly RandomNumberGenerator _rng = new();
    private double _remainingSeconds;
    private double _pulseTimer;

    public override void _Ready()
    {
        _rng.Randomize();
        CacheLights();
        SetProcess(false);
    }

    public override void _Process(double delta)
    {
        _remainingSeconds -= delta;
        _pulseTimer -= delta;
        if (_pulseTimer <= 0.0)
        {
            _pulseTimer = pulse_interval;
            ApplyRandomEnergy();
        }

        if (_remainingSeconds <= 0.0)
        {
            stop_flicker();
        }
    }

    public void start_flicker(double seconds)
    {
        _remainingSeconds = Mathf.Max((float)seconds, 0.0f);
        _pulseTimer = 0.0;
        CacheLights();
        SetProcess(_remainingSeconds > 0.0);
        emit_burst();
    }

    public void stop_flicker()
    {
        SetProcess(false);
        foreach (var light in _lights)
        {
            if (IsInstanceValid(light))
            {
                light.Energy = end_energy;
            }
        }
    }

    public void emit_burst()
    {
        var burstAnchor = !burst_anchor_path.IsEmpty ? GetNodeOrNull<Node2D>(burst_anchor_path) : null;
        var observationAnchor = !observation_anchor_path.IsEmpty ? GetNodeOrNull<Node2D>(observation_anchor_path) : null;
        SpawnParticles(burst_particles_scene, burstAnchor?.GlobalPosition ?? GlobalPosition);
        SpawnParticles(observation_burst_scene, observationAnchor?.GlobalPosition ?? burstAnchor?.GlobalPosition ?? GlobalPosition);
    }

    private void CacheLights()
    {
        _lights.Clear();
        foreach (var pathValue in light_paths)
        {
            var path = pathValue.AsNodePath();
            var light = GetNodeOrNull<Light2D>(path);
            if (light != null)
            {
                _lights.Add(light);
            }
        }
    }

    private void ApplyRandomEnergy()
    {
        foreach (var light in _lights)
        {
            if (IsInstanceValid(light))
            {
                light.Energy = _rng.RandfRange(min_energy, max_energy);
            }
        }
    }

    private void SpawnParticles(PackedScene? scene, Vector2 globalPosition)
    {
        if (scene == null)
        {
            return;
        }

        var instance = scene.Instantiate();
        GetParent()?.AddChild(instance);
        if (instance is Node2D node2D)
        {
            node2D.GlobalPosition = globalPosition;
        }
        if (instance is GpuParticles2D particles)
        {
            particles.Restart();
            particles.Emitting = true;
        }
        else if (instance is ElectricBurst2D burst)
        {
            burst.emit_once();
        }
    }
}
