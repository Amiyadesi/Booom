using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class EyeTeleportPlatform : AnimatableBody2D
{
    private StringName _teleportPointId = new("");

    [Export]
    public StringName teleport_point_id
    {
        get => _teleportPointId;
        set
        {
            _teleportPointId = value;
            _sync_observed_state();
        }
    }

    [Export] public Array<Node2D> carried_node_paths = new();

    private EyeObservedState? _observedState;
    private Polygon2D? _visual;
    private Sprite2D? _glow;
    private PointLight2D? _platformLight;
    private Tween? _platformLightTween;
    private bool _isTeleporting;
    private Vector2 _baseScale = Vector2.One;

    public override void _Ready()
    {
        SyncToPhysics = false;
        _observedState = GetNodeOrNull<EyeObservedState>("%EyeObservedState");
        _visual = GetNodeOrNull<Polygon2D>("Visual");
        _glow = GetNodeOrNull<Sprite2D>("Glow");
        _platformLight = GetNodeOrNull<PointLight2D>("%PlatformLight");
        _baseScale = Scale;
        CollisionLayer |= 64;
        _sync_observed_state();
        SetGlowVisible(false, Colors.White);
        SetPlatformLight(Colors.Cyan, 0.8f);

        if (_visual?.Material is ShaderMaterial material)
        {
            material.SetShaderParameter("seed", (float)GD.RandRange(0, 100));
        }

        if (_observedState != null)
        {
            var laserVisualCallable = Callable.From<bool, Color>(OnLaserHitVisualRequested);
            if (!_observedState.IsConnected("laser_hit_visual_requested", laserVisualCallable))
            {
                _observedState.Connect("laser_hit_visual_requested", laserVisualCallable);
            }
        }
    }

    public bool receive_hit(Area2D laser)
    {
        return _observedState?.receive_hit(laser) == true;
    }

    public async void play_teleport_animation(bool is_appearing)
    {
        await play_teleport_animation_async(is_appearing);
    }

    public async Task play_teleport_animation_async(bool is_appearing)
    {
        _isTeleporting = true;
        AudioCues.Play(AudioCue.EyePlatformTeleport);
        SpikePlatformLight();
        var tween = CreateTween();
        tween.SetParallel(true);
        var carriedNodes = _get_carried_nodes();

        if (is_appearing)
        {
            Scale = new Vector2(Scale.X, 0.0f);
            Modulate = new Color(Modulate.R, Modulate.G, Modulate.B, 0.0f);
            tween.TweenProperty(this, "scale:y", _baseScale.Y, 0.2f)
                .SetTrans(Tween.TransitionType.Cubic)
                .SetEase(Tween.EaseType.Out);
            tween.TweenProperty(this, "modulate:a", 1.0f, 0.1f);

            foreach (var node in carriedNodes)
            {
                node.Scale = new Vector2(node.Scale.X, 0.0f);
                var baseScaleY = node.HasMeta("base_scale_y") ? node.GetMeta("base_scale_y").AsSingle() : 1.0f;
                tween.TweenProperty(node, "scale:y", baseScaleY, 0.2f)
                    .SetTrans(Tween.TransitionType.Cubic)
                    .SetEase(Tween.EaseType.Out);
            }
        }
        else
        {
            tween.TweenProperty(this, "scale:y", 0.0f, 0.15f)
                .SetTrans(Tween.TransitionType.Cubic)
                .SetEase(Tween.EaseType.In);
            tween.TweenProperty(this, "modulate:a", 0.0f, 0.1f);

            foreach (var node in carriedNodes)
            {
                node.SetMeta("base_scale_y", node.Scale.Y);
                tween.TweenProperty(node, "scale:y", 0.0f, 0.15f)
                    .SetTrans(Tween.TransitionType.Cubic)
                    .SetEase(Tween.EaseType.In);
            }
        }

        await ToSignal(tween, Tween.SignalName.Finished);
        _isTeleporting = false;
    }

    public bool is_teleporting() => _isTeleporting;

    private List<Node2D> _get_carried_nodes()
    {
        var nodes = new List<Node2D>();
        foreach (var node2d in carried_node_paths)
        {

            if (node2d != null)
            {
                nodes.Add(node2d);
            }
        }

        return nodes;
    }

    private void _sync_observed_state()
    {
        if (_observedState == null)
        {
            return;
        }

        _observedState.teleport_point_id = teleport_point_id;
        _observedState.carried_node_paths = carried_node_paths;
    }

    private void OnLaserHitVisualRequested(bool isActive, Color laserColor)
    {
        SetGlowVisible(isActive, laserColor);
        SetPlatformLight(isActive ? Colors.White : Colors.Cyan, isActive ? 1.25f : 0.8f);
    }

    private void SetGlowVisible(bool isVisible, Color color)
    {
        if (_glow == null)
        {
            return;
        }

        _glow.Visible = isVisible;
        _glow.Modulate = new Color(color.R, color.G, color.B, isVisible ? 0.72f : 0.0f);
        _glow.SelfModulate = _glow.Modulate;
    }

    private void SpikePlatformLight()
    {
        if (_platformLight == null)
        {
            return;
        }

        _platformLightTween?.Kill();
        _platformLightTween = CreateTween();
        _platformLightTween.TweenProperty(_platformLight, "energy", 2.0f, 0.08f);
        _platformLightTween.TweenProperty(_platformLight, "energy", 0.8f, 0.16f);
    }

    private void SetPlatformLight(Color color, float energy)
    {
        if (_platformLight == null)
        {
            return;
        }

        _platformLight.Color = color;
        _platformLight.Energy = energy;
    }
}
