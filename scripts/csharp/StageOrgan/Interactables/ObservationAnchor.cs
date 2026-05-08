using Godot;

[GlobalClass]
public partial class ObservationAnchor : Area2D
{
    [Signal] public delegate void anchor_chargedEventHandler();
    [Signal] public delegate void field_activatedEventHandler();

    [Export(PropertyHint.Range, "0.05,5,0.01,suffix:s")] public float charge_seconds = 0.36f;
    [Export(PropertyHint.Range, "0.05,1,0.01,suffix:s")] public float laser_contact_grace_seconds = 0.18f;
    [Export(PropertyHint.Range, "0.1,20,0.1,suffix:s")] public float field_duration_seconds = 4.0f;
    [Export(PropertyHint.Range, "16,512,1,suffix:px")] public float field_radius = 144.0f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float charge_decay_per_second = 0.22f;
    [Export] public NodePath projected_field_path = new("ProjectedObservationField");

    private ProjectedObservationField? _projectedField;
    private CanvasItem? _chargedVisual;
    private PointLight2D? _anchorLight;
    private float _chargeProgressSeconds;
    private float _laserContactRemaining;
    private bool _charged;

    public override void _Ready()
    {
        CollisionLayer |= 128;
        CollisionMask = 0;
        _projectedField = ResolveNodePath<ProjectedObservationField>(projected_field_path);
        _chargedVisual = GetNodeOrNull<CanvasItem>("ChargedVisual");
        _anchorLight = GetNodeOrNull<PointLight2D>("AnchorLight");
        if (_projectedField != null)
        {
            _projectedField.field_deactivated += OnProjectedFieldDeactivated;
        }
        UpdateVisuals();
    }

    public override void _Process(double delta)
    {
        var dt = (float)delta;
        if (_laserContactRemaining > 0.0f)
        {
            _laserContactRemaining = Mathf.Max(0.0f, _laserContactRemaining - dt);
            AddCharge(dt);
            return;
        }

        if (_charged || _chargeProgressSeconds <= 0.0f)
        {
            return;
        }

        _chargeProgressSeconds = Mathf.Max(0.0f, _chargeProgressSeconds - charge_decay_per_second * dt);
        UpdateVisuals();
    }

    public bool receive_hit(Area2D hitbox)
    {
        if (!IsPlayerLaser(hitbox))
        {
            return false;
        }

        _laserContactRemaining = Mathf.Max(laser_contact_grace_seconds, 0.01f);
        return true;
    }

    public void force_activate_for_test()
    {
        _chargeProgressSeconds = Mathf.Max(charge_seconds, 0.01f);
        ActivateField();
    }

    public bool is_charged() => _charged;
    public float get_charge_ratio() => charge_seconds <= 0.0f ? 1.0f : Mathf.Clamp(_chargeProgressSeconds / charge_seconds, 0.0f, 1.0f);

    private void AddCharge(float delta)
    {
        if (_charged)
        {
            return;
        }

        _chargeProgressSeconds += delta;
        if (_chargeProgressSeconds >= Mathf.Max(charge_seconds, 0.01f))
        {
            ActivateField();
            return;
        }

        UpdateVisuals();
    }

    private void ActivateField()
    {
        _charged = true;
        _chargeProgressSeconds = Mathf.Max(charge_seconds, 0.01f);
        UpdateVisuals();
        EmitSignal(SignalName.anchor_charged);
        _projectedField?.activate(field_duration_seconds, field_radius);
        EmitSignal(SignalName.field_activated);
    }

    private void OnProjectedFieldDeactivated()
    {
        _charged = false;
        _chargeProgressSeconds = 0.0f;
        _laserContactRemaining = 0.0f;
        UpdateVisuals();
    }

    private void UpdateVisuals()
    {
        var ratio = get_charge_ratio();
        if (_chargedVisual != null)
        {
            _chargedVisual.Visible = ratio > 0.01f;
            _chargedVisual.Modulate = new Color(0.45f, 0.95f, 1.0f, Mathf.Lerp(0.18f, 0.78f, ratio));
        }

        if (_anchorLight != null)
        {
            _anchorLight.Energy = Mathf.Lerp(0.45f, 1.55f, ratio);
            _anchorLight.Color = _charged ? new Color(0.96f, 0.76f, 0.32f, 1.0f) : new Color(0.24f, 0.86f, 1.0f, 1.0f);
        }
    }

    private static bool IsPlayerLaser(Area2D hitbox)
    {
        if (hitbox is LaserBeam2D laser)
        {
            return laser.get_team() == LaserBeam2D.PLAYER_TEAM;
        }

        if (!hitbox.HasMethod("get_team"))
        {
            return false;
        }

        var team = hitbox.Call("get_team").AsStringName();
        return team == LaserBeam2D.PLAYER_TEAM;
    }

    private T? ResolveNodePath<T>(NodePath path) where T : Node
    {
        if (path.IsEmpty)
        {
            return null;
        }

        return GetNodeOrNull<T>(path);
    }
}
