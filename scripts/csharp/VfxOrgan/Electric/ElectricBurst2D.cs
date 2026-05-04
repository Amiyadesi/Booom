using Godot;
using Godot.Collections;

[GlobalClass]
public partial class ElectricBurst2D : Node2D
{
    [Export] public Array particle_scenes = new();
    [Export] public bool emit_on_ready = false;
    [Export] public bool queue_free_after_lifetime = false;
    [Export(PropertyHint.Range, "0.05,5.0,0.05,suffix:s")] public float lifetime = 0.75f;

    public override void _Ready()
    {
        if (emit_on_ready)
        {
            emit_once();
        }
    }

    public void emit_once()
    {
        foreach (var sceneValue in particle_scenes)
        {
            if (sceneValue.AsGodotObject() is not PackedScene scene)
            {
                continue;
            }

            var instance = scene.Instantiate();
            AddChild(instance);
            if (instance is Node2D node2D)
            {
                node2D.Position = Vector2.Zero;
            }
        }

        RestartParticles(this);

        if (queue_free_after_lifetime)
        {
            var timer = GetTree()?.CreateTimer(lifetime);
            if (timer != null)
            {
                timer.Timeout += QueueFree;
            }
        }
    }

    public void stop()
    {
        SetParticlesEmitting(this, false);
    }

    private static void RestartParticles(Node node)
    {
        foreach (var child in node.GetChildren())
        {
            if (child is GpuParticles2D particles)
            {
                particles.Restart();
                particles.Emitting = true;
            }

            RestartParticles(child);
        }
    }

    private static void SetParticlesEmitting(Node node, bool emitting)
    {
        foreach (var child in node.GetChildren())
        {
            if (child is GpuParticles2D particles)
            {
                particles.Emitting = emitting;
            }

            SetParticlesEmitting(child, emitting);
        }
    }
}
