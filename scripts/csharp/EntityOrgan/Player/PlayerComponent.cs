using System;
using System.Threading.Tasks;
using Godot;
using Godot.Collections;

[GlobalClass]
public partial class PlayerComponent : CharacterComponent
{
    [Signal] public delegate void diedEventHandler();
    [Signal] public delegate void pause_pressedEventHandler();

    private const float DefaultObservationValue = 1.0f;
    private const int DefaultPullbackSteps = 18;
    private const int MainViewportVisibilityNone = 0;
    private const string LaserUnlockedCustomKey = "laser_unlocked";
    private const string WindowExpandUnlockedCustomKey = "window_expand_unlocked";
    private const string MeleeWeaponItemId = "rusty_knife";
    private const float DialogueEndDashSuppressSeconds = 0.2f;
    private static readonly Vector2I DefaultObservationWindowSize = new(1280, 720);

    [ExportGroup("Observation")]
    [Export(PropertyHint.Range, "0.1,20.0,0.1,suffix:s")] public float offscreen_survival_seconds = 4.5f;
    [Export(PropertyHint.Range, "0.1,20.0,0.1,suffix:s")] public float observation_recover_seconds = 1.4f;
    [Export(PropertyHint.Range, "0.0,1.0,0.01")] public float offscreen_projection_visible_threshold = 0.95f;
    [Export(PropertyHint.Range, "0.0,1.0,0.01")] public float max_error_shake_power = 0.08f;
    [Export(PropertyHint.Range, "0.0,1.0,0.01")] public float max_error_color_rate = 0.025f;
    [Export] public bool observation_zero_kills_player = true;

    [ExportGroup("Combat")]
    [Export(PropertyHint.Range, "0.0,5.0,0.1,suffix:s")] public float hit_invulnerable_seconds = 0.8f;

    [ExportGroup("Laser")]
    [Export] public bool can_laser = false;
    [Export] public Vector2 laser_source_offset = new(0.0f, -26.0f);
    [Export(PropertyHint.Range, "0.0,1.0,0.01")] public float laser_observation_cost_per_second = 0.18f;

    [ExportGroup("Window Expand")]
    [Export] public bool can_window_expand = false;
    [Export(PropertyHint.Range, "0.0,1.0,0.01")] public float window_expand_observation_cost_per_second = 0.22f;
    [Export] public int window_expand_left = 320;
    [Export] public int window_expand_right = 320;
    [Export] public int window_expand_top = 180;
    [Export] public int window_expand_bottom = 180;
    [Export(PropertyHint.Range, "0.05,5.0,0.05,suffix:s")] public float window_expand_ramp_seconds = 1.2f;

    [ExportGroup("Offscreen Projection")]
    [Export] public bool show_offscreen_projection = true;
    [Export] public Vector2 offscreen_projection_size = new(360.0f, 184.0f);
    [Export] public Vector2 offscreen_projection_margin = new(18.0f, 18.0f);

    [ExportGroup("Camera Pause Seal")]
    [Export(PropertyHint.Range, "0.0,20.0,0.1,suffix:s")] public float camera_pause_seal_default_seconds = 3.0f;

    [ExportGroup("Audio")]
    [Export(PropertyHint.Range, "0.05,1.0,0.01,suffix:s")] public float footstep_interval_seconds = 0.28f;
    [Export(PropertyHint.Range, "0.0,600.0,1.0,suffix:px/s")] public float footstep_min_horizontal_speed = 36.0f;

    public bool is_dead = false;
    public bool can_pause = true;

    public Node? animation_component;
    public Node? canying_component;

    public bool _body_flip_pending = false;
    public float _hit_invulnerable_timer = 0.0f;

    private bool _isObserved = true;
    private bool _mainViewportObserved = true;
    private readonly System.Collections.Generic.HashSet<long> _blindObservationSources = new();
    private float _observationValue = DefaultObservationValue;
    private float _cameraPauseSealTimer = 0.0f;
    private bool _cameraPauseSealed = false;
    private bool _inputLockedByDialogue = false;
    private bool _dash_heading_locked = false;
    private bool _laserWasActive = false;
    private bool _laserDemoActive = false;
    private int _laserDemoVersion = 0;
    private int _windowExpandTemporaryToken;
    private float _windowExpandProgress = 0.0f;
    private bool _windowExpandSuppressedByBoss = false;
    private bool _stageIntroLogicLocked = false;
    private bool _introObservationAnimationActive = false;
    private string _lastDeathSourcePath = "";
    private string _lastDeathSourceName = "";
    private float _footstepTimer = 0.0f;
    private float _hitBlinkAlpha = 1.0f;
    private float _observationSpriteAlpha = 1.0f;
    private Vector2 _observationProgressBaseScale = Vector2.One;
    private Color _defaultSpriteModulate = Colors.White;
    private Tween? _introObservationTween;
    private bool _visualOverlaySyncQueued = false;

    private Sprite2D? _sprite2D;
    private Sprite2D? _dissolveOverlay;
    private Sprite2D? _errorVfx;
    private PointLight2D? _presenceLight;
    private Area2D? _attackBox;
    private LaserBeam2D? _playerLaser;
    private ColorRect? _observationProgressBar;
    private Node? _mainViewportVisibility;
    private Control? _offscreenProjection;
    private CanvasItem? _projectionBorder;
    private Label? _trackingLabel;
    private SubViewport? _projectionViewport;
    private Camera2D? _projectionCamera;
    private InputComponent? _inputComponent;
    private DashComponent? _dashComponent;
    private readonly System.Collections.Generic.List<AudioStreamPlayer> _activeFootstepAudioPlayers = new();
    private ShaderMaterial? _errorVfxMaterial;
    private ShaderMaterial? _observationBallMaterial;
    private ShaderMaterial? _dissolveMaterial;
    private Node? _cameraSealIndicator;
    private Node? _laserReadyIndicator;
    private Node? _dashCooldownIndicator;

    public override void _Ready()
    {
        base._Ready();
        AddToGroup("player");

        canying_component = GetNodeOrNull<Node>("%CanyingComponent");
        animation_component = GetNodeOrNull<Node>("%AnimationComponent");
        _sprite2D = GetNodeOrNull<Sprite2D>("%Sprite2D");
        _dissolveOverlay = GetNodeOrNull<Sprite2D>("%DissolveOverlay");
        _errorVfx = GetNodeOrNull<Sprite2D>("%ErrorVfx");
        _presenceLight = GetNodeOrNull<PointLight2D>("%PresenceLight");
        _attackBox = GetNodeOrNull<Area2D>("%AttackBox");
        _playerLaser = GetNodeOrNull<LaserBeam2D>("%PlayerLaserBeam");
        _observationProgressBar = GetNodeOrNull<ColorRect>("CanvasLayer/ProgressBar");
        _mainViewportVisibility = GetNodeOrNull<Node>("%MainViewportVisibility2D");
        _offscreenProjection = GetNodeOrNull<Control>("%OffscreenProjection");
        _projectionBorder = GetNodeOrNull<CanvasItem>("%ProjectionBorder");
        _trackingLabel = GetNodeOrNull<Label>("%TrackingLabel");
        _projectionViewport = GetNodeOrNull<SubViewport>("%ProjectionViewport");
        _projectionCamera = GetNodeOrNull<Camera2D>("%ProjectionCamera");

        if (_sprite2D != null)
        {
            _defaultSpriteModulate = _sprite2D.Modulate;
        }
        if (_dissolveOverlay != null)
        {
            _dissolveMaterial = _dissolveOverlay.Material as ShaderMaterial;
            _dissolveOverlay.Visible = false;
        }
        if (_observationProgressBar != null)
        {
            _observationProgressBaseScale = _observationProgressBar.Scale;
        }

        InitStatusStrip();

        _inputComponent = GetComponent<InputComponent>();
        _dashComponent = GetComponent<DashComponent>();
        if (_dashComponent != null)
        {
            ConnectIfNeeded(_dashComponent, DashComponent.SignalName.dash_started, Callable.From<Vector2>(OnDashStart));
            ConnectIfNeeded(_dashComponent, DashComponent.SignalName.dash_ended, Callable.From(OnDashEnd));
        }
        var jumpComponent = GetComponent<JumpComponent>();
        if (jumpComponent != null)
        {
            ConnectIfNeeded(jumpComponent, JumpComponent.SignalName.jumped, Callable.From(OnJumped));
            ConnectIfNeeded(jumpComponent, JumpComponent.SignalName.landed, Callable.From(OnLanded));
        }

        if (_attackBox != null)
        {
            ConnectIfNeeded(_attackBox, "hit_landed", Callable.From<Area2D>(OnAttackBoxHitLanded));
        }
        if (animation_component != null)
        {
            ConnectIfNeeded(animation_component, "animation_finished", Callable.From<StringName>(OnAnimationFinished));
        }

        LoadLaserUnlockState();
        LoadWindowExpandUnlockState();
        RefreshAttackBoxAvailability();
        SetupObservation();
        SetupDialogueLocking();
    }

    public override void _Process(double delta)
    {
        if (_stageIntroLogicLocked)
        {
            EndWindowExpand();
            QueuePlayerVisualOverlaySync();
            return;
        }

        base._Process(delta);
        if (is_dead)
        {
            EndWindowExpand();
            QueuePlayerVisualOverlaySync();
            return;
        }

        TickCameraPauseSeal((float)delta);
        TickHitInvulnerable((float)delta);
        RefreshAttackBoxAvailability();
        tick_observation((float)delta);
        TickPlayerLaser((float)delta);
        TickWindowExpand((float)delta);
        TickDashCooldownIndicator();
        QueuePlayerVisualOverlaySync();
    }

    public override void _PhysicsProcess(double delta)
    {
        if (_stageIntroLogicLocked)
        {
            return;
        }

        base._PhysicsProcess(delta);
        TickFootstepAudio((float)delta);
        if (!IsOnFloor() && _body_flip_pending)
        {
            _body_flip_pending = false;
            base._update_body_scale();
        }
    }

    public override void _UnhandledKeyInput(InputEvent @event)
    {
        if (@event.IsActionPressed("pause") && can_use_camera_pause())
        {
            EmitSignal(SignalName.pause_pressed);
        }
    }

    private void SetupDialogueLocking()
    {
        if (!Engine.HasSingleton("DialogueManager"))
        {
            return;
        }

        var dialogueManager = Engine.GetSingleton("DialogueManager");
        ConnectIfNeeded(dialogueManager, "dialogue_started", Callable.From<Variant>(OnDialogueStarted));
        ConnectIfNeeded(dialogueManager, "got_dialogue", Callable.From<Variant>(OnGotDialogue));
        ConnectIfNeeded(dialogueManager, "dialogue_ended", Callable.From<Variant>(OnDialogueEnded));
    }

    private void OnDialogueStarted(Variant resource) => SetDialogueInputLock(true);

    private void OnDialogueEnded(Variant resource)
    {
        suppress_dash_for_seconds(DialogueEndDashSuppressSeconds);
        SetDialogueInputLock(false);
    }

    private void OnGotDialogue(Variant line)
    {
        var interactive = false;
        var lineObject = line.AsGodotObject();
        var tagsVariant = lineObject?.Get("tags") ?? default;
        if (tagsVariant.VariantType != Variant.Type.Nil)
        {
            foreach (var tag in tagsVariant.AsGodotArray())
            {
                if (tag.ToString().ToLowerInvariant() == "interactive")
                {
                    interactive = true;
                    break;
                }
            }
        }
        SetDialogueInputLock(!interactive);
    }

    private void SetDialogueInputLock(bool locked)
    {
        if (_inputLockedByDialogue == locked)
        {
            return;
        }

        _inputLockedByDialogue = locked;
        SetComponentEnabled<InputComponent>(!locked);

        if (!locked)
        {
            return;
        }

        if (!_laserDemoActive)
        {
            SetPlayerLaserActive(false);
        }
        EndWindowExpand();
        StopMovementAudio();
    }

    public void set_dialogue_control_locked(bool locked) => SetDialogueInputLock(locked);

    public void suppress_dash_for_seconds(float seconds)
    {
        _dashComponent?.suppress_dash_for_seconds(seconds);
    }

    private void SetComponentEnabled<T>(bool isEnabled) where T : CharacterComponentBase
    {
        var component = GetComponent<T>();
        if (component != null)
        {
            component.enabled = isEnabled;
        }
    }

    public bool receive_hit(Area2D hitbox)
    {
        if (is_dead || _hit_invulnerable_timer > 0.0f)
        {
            return false;
        }

        if (IsLethalHitbox(hitbox))
        {
            RecordDeathSource(hitbox);
            _observationValue = 0.0f;
            ApplyObservationFeedback();
            AudioCues.Play(AudioCue.PlayerHurt);
            OnDied();
            return true;
        }

        SpendObservation(GetHitboxDamage(hitbox) * 0.15f, hitbox);
        _hit_invulnerable_timer = hit_invulnerable_seconds;
        AudioCues.Play(AudioCue.PlayerHurt);
        PlayHitFeedback();
        return true;
    }

    public void set_attack_active(bool active)
    {
        if (_attackBox != null)
        {
            _attackBox.Monitoring = active;
        }

        if (active)
        {
            AudioCues.Play(AudioCue.PlayerAttack);
            PlayMeleeAttackAnimation();
        }
    }

    public GodotAsyncOperation play_death_and_revive(Vector2 respawnPosition)
    {
        var operation = new GodotAsyncOperation();
        _ = PlayDeathAndReviveAsync(respawnPosition, operation);
        return operation;
    }

    private async Task PlayDeathAndReviveAsync(Vector2 respawnPosition, GodotAsyncOperation operation)
    {
        await PlayDeathAnimationAsync();
        GlobalPosition = respawnPosition;
        reset_observation();
        await PlayReviveAnimationAsync();
        is_dead = false;
        set_paused(false);
        operation.Complete();
    }

    private async Task PlayDeathAnimationAsync()
    {
        if (animation_component == null)
        {
            return;
        }

        animation_component.Set("enabled", true);
        if (animation_component.Call("play_death").AsBool())
        {
            await ToSignal(animation_component, "animation_finished");
        }
    }

    private async Task PlayReviveAnimationAsync()
    {
        if (animation_component != null && animation_component.Call("play_revive").AsBool())
        {
            await ToSignal(animation_component, "animation_finished");
        }
        ApplyObservationFeedback();
    }

    public GodotAsyncOperation pullback_to_position(Vector2 targetPosition, int steps = DefaultPullbackSteps)
    {
        var operation = new GodotAsyncOperation();
        _ = PullbackToPositionAsync(targetPosition, steps, operation);
        return operation;
    }

    private async Task PullbackToPositionAsync(Vector2 targetPosition, int steps, GodotAsyncOperation operation)
    {
        var startPosition = GlobalPosition;
        var count = Mathf.Max(steps, 1);
        for (var step = 0; step < count; step++)
        {
            var t = (float)(step + 1) / count;
            GlobalPosition = startPosition.Lerp(targetPosition, 1.0f - Mathf.Pow(1.0f - t, 2.0f));
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        GlobalPosition = targetPosition;
        Velocity = Vector2.Zero;
        operation.Complete();
    }

    private void OnDied()
    {
        if (is_dead)
        {
            return;
        }

        is_dead = true;
        SetPlayerLaserActive(false);
        EndWindowExpand();
        StopMovementAudio();
        AudioCues.Play(AudioCue.PlayerDeath);
        freeze();
        EmitSignal(SignalName.died);
    }

    private void TickHitInvulnerable(float delta)
    {
        _hit_invulnerable_timer = Mathf.Max(0.0f, _hit_invulnerable_timer - delta);
        if (_sprite2D == null)
        {
            return;
        }

        _hitBlinkAlpha = _hit_invulnerable_timer > 0.0f
            ? 0.5f + 0.5f * Mathf.Sin(Time.GetTicksMsec() * 0.001f * Mathf.Tau * 10.0f)
            : 1.0f;
        ApplySpriteAlpha();
    }

    private void PlayHitFeedback()
    {
        if (_sprite2D == null)
        {
            return;
        }

        var tween = CreateTween();
        tween.TweenProperty(_sprite2D, "modulate", Colors.Red, 0.1f);
        tween.TweenProperty(_sprite2D, "modulate", _defaultSpriteModulate, 0.1f);
    }

    private static int GetHitboxDamage(Area2D hitbox)
    {
        if (hitbox == null)
        {
            return 1;
        }

        var damageValue = hitbox.Get("damage");
        return Mathf.Max(damageValue.VariantType == Variant.Type.Nil ? 1 : damageValue.AsInt32(), 1);
    }

    private static bool IsLethalHitbox(Area2D hitbox)
    {
        if (hitbox == null)
        {
            return false;
        }

        var lethal = hitbox.Get("is_lethal");
        return lethal.VariantType != Variant.Type.Nil && lethal.AsBool();
    }

    private void OnAttackBoxHitLanded(Area2D hurtbox)
    {
        PlayMeleeAttackAnimation();
    }

    private void PlayMeleeAttackAnimation()
    {
        animation_component?.Call("play_attack");
    }

    private void RefreshAttackBoxAvailability()
    {
        if (_attackBox == null)
        {
            return;
        }

        var shouldMonitor = !_stageIntroLogicLocked && !is_dead && PlayerHasItem(MeleeWeaponItemId);
        if (_attackBox.Monitoring != shouldMonitor)
        {
            _attackBox.Monitoring = shouldMonitor;
        }
    }

    private static bool PlayerHasItem(string itemId)
    {
        return !string.IsNullOrEmpty(itemId)
            && GdAccess.PlayerModule?.Call("has_item", itemId).AsBool() == true;
    }

    public void set_observed(bool observed)
    {
        _mainViewportObserved = observed;
        RecomputeObserved();
    }

    public void set_blind_observation_source(long sourceId, bool active)
    {
        if (sourceId == 0)
        {
            return;
        }

        if (active)
        {
            _blindObservationSources.Add(sourceId);
        }
        else
        {
            _blindObservationSources.Remove(sourceId);
        }

        RecomputeObserved();
    }

    private void RecomputeObserved()
    {
        _isObserved = _mainViewportObserved && _blindObservationSources.Count == 0;
        if (_introObservationAnimationActive)
        {
            return;
        }
        ApplyObservationFeedback();
    }

    public float get_observation_value() => _observationValue;

    public bool is_main_viewport_observed() => _mainViewportObserved;

    public bool is_observed() => _isObserved;

    public void reset_observation()
    {
        _observationValue = DefaultObservationValue;
        if (_introObservationAnimationActive)
        {
            SetObservationBallProgress(DefaultObservationValue);
            return;
        }
        ApplyObservationFeedback();
    }

    public void set_stage_intro_logic_locked(bool locked, bool allowAnimation)
    {
        _stageIntroLogicLocked = locked;
        can_pause = !locked;
        Velocity = Vector2.Zero;
        SetPlayerLaserActive(false);
        StopMovementAudio();
        SetGameplayComponentsForStageIntro(!locked, allowAnimation);
        if (!locked)
        {
            GetNodeOrNull<Node>("StateCoordinator")?.Call("reset_runtime_state");
        }
    }

    public void set_player_canvas_layers_visible(bool visible)
    {
        foreach (var child in GetChildren())
        {
            if (child is CanvasLayer canvasLayer)
            {
                canvasLayer.Visible = visible;
            }
        }

        if (!visible)
        {
            if (_offscreenProjection != null)
            {
                _offscreenProjection.Visible = false;
            }
            if (_projectionViewport != null)
            {
                _projectionViewport.RenderTargetUpdateMode = SubViewport.UpdateMode.Disabled;
            }
        }
    }

    public void show_intro_observation_meter()
    {
        _introObservationTween?.Kill();
        _introObservationTween = null;
        set_player_canvas_layers_visible(false);
        ShowOnlyObservationMeter(true);
        SetIntroObservationProgress(0.0f);
    }

    public void prepare_intro_observation_animation()
    {
        _introObservationTween?.Kill();
        _introObservationTween = null;
        _introObservationAnimationActive = true;
        _mainViewportObserved = true;
        _blindObservationSources.Clear();
        _isObserved = true;
        _observationValue = 0.0f;
        set_player_canvas_layers_visible(false);
        ShowOnlyObservationMeter(true);
        SetObservationBallProgress(0.0f);
        if (_offscreenProjection != null)
        {
            _offscreenProjection.Visible = false;
        }
        if (_projectionViewport != null)
        {
            _projectionViewport.RenderTargetUpdateMode = SubViewport.UpdateMode.Disabled;
        }
    }

    public void complete_intro_observation_animation()
    {
        _introObservationAnimationActive = false;
        _mainViewportObserved = true;
        _blindObservationSources.Clear();
        _isObserved = true;
        _observationValue = DefaultObservationValue;
        ApplyObservationFeedback();
    }

    public GodotAsyncOperation play_intro_observation_fill(double seconds)
    {
        var operation = new GodotAsyncOperation();
        show_intro_observation_meter();
        if (seconds <= 0.0)
        {
            SetIntroObservationProgress(DefaultObservationValue);
            operation.Complete();
            return operation;
        }

        _introObservationTween = CreateTween();
        _introObservationTween.TweenMethod(Callable.From<float>(SetIntroObservationProgress), 0.0f, DefaultObservationValue, seconds)
            .SetTrans(Tween.TransitionType.Sine)
            .SetEase(Tween.EaseType.Out);
        _introObservationTween.Finished += () =>
        {
            _introObservationTween = null;
            operation.Complete();
        };
        return operation;
    }

    public void restore_player_canvas_layers()
    {
        _introObservationTween?.Kill();
        _introObservationTween = null;
        _introObservationAnimationActive = false;
        SetIntroObservationProgress(DefaultObservationValue);
        set_player_canvas_layers_visible(true);
        GetNodeOrNull<CanvasItem>("CanvasLayer/HBoxContainer")?.Show();
        _observationProgressBar?.Show();
        if (_offscreenProjection != null)
        {
            _offscreenProjection.Visible = false;
        }
        if (_projectionViewport != null)
        {
            _projectionViewport.RenderTargetUpdateMode = SubViewport.UpdateMode.Disabled;
        }
    }

    public bool spend_observation(float amount) => SpendObservation(amount, null);

    private bool SpendObservation(float amount, Area2D? deathSource)
    {
        if (amount <= 0.0f)
        {
            return true;
        }
        if (_observationValue <= 0.0f)
        {
            return false;
        }

        _observationValue = Mathf.Clamp(_observationValue - amount, 0.0f, 1.0f);
        ApplyObservationFeedback();
        if (observation_zero_kills_player && Mathf.IsZeroApprox(_observationValue))
        {
            RecordDeathSource(deathSource);
            OnDied();
        }
        return _observationValue > 0.0f;
    }

    public void apply_external_force(Vector2 deltaVelocity)
    {
        if (is_dead || deltaVelocity == Vector2.Zero)
        {
            return;
        }

        Velocity += deltaVelocity;
    }

    public void tick_observation(float delta)
    {
        var duration = _isObserved ? observation_recover_seconds : offscreen_survival_seconds;
        if (is_dead || duration <= 0.0f)
        {
            return;
        }

        var direction = _isObserved ? 1.0f : -1.0f;
        var recoveryMultiplier = _isObserved ? ResolveObservationRecoveryAreaMultiplier() : 1.0f;
        _observationValue = Mathf.Clamp(_observationValue + direction * delta * recoveryMultiplier / duration, 0.0f, 1.0f);
        ApplyObservationFeedback();
        if (observation_zero_kills_player && Mathf.IsZeroApprox(_observationValue))
        {
            RecordDeathSource(null);
            OnDied();
        }
    }

    public string get_last_death_source_path() => _lastDeathSourcePath;

    public string get_last_death_source_name() => _lastDeathSourceName;

    private void RecordDeathSource(Area2D? source)
    {
        _lastDeathSourcePath = "";
        _lastDeathSourceName = "";
        if (source == null)
        {
            return;
        }

        _lastDeathSourceName = source.Name.ToString();
        _lastDeathSourcePath = source.IsInsideTree() ? source.GetPath().ToString() : "";
    }

    private float ResolveObservationRecoveryAreaMultiplier()
    {
        var targetSize = ResolveWindowBoundsManager()?.get_target_rect().Size ?? GetWindow()?.Size ?? DefaultObservationWindowSize;
        var defaultArea = Math.Max(DefaultObservationWindowSize.X * DefaultObservationWindowSize.Y, 1);
        var currentArea = Math.Max(targetSize.X * targetSize.Y, 1);
        var areaRatio = currentArea / (float)defaultArea;
        return Mathf.Clamp(Mathf.Sqrt(areaRatio), 0.5f, 1.6f);
    }

    private void SetupObservation()
    {
        _errorVfxMaterial = _errorVfx?.Material as ShaderMaterial;
        _observationBallMaterial = _observationProgressBar?.Material as ShaderMaterial;
        SetupProjectionViewport();
        if (_mainViewportVisibility != null)
        {
            ConnectIfNeeded(_mainViewportVisibility, "visibility_state_changed", Callable.From<int, int>(OnMainViewportVisibilityChanged));
            ApplyMainViewportVisibility(_mainViewportVisibility.Call("get_visibility_state").AsInt32());
        }
        reset_observation();
    }

    private void SetupProjectionViewport()
    {
        if (_projectionViewport != null)
        {
            _projectionViewport.World2D = GetViewport().World2D;
            _projectionViewport.RenderTargetUpdateMode = SubViewport.UpdateMode.Disabled;
        }
        if (_projectionCamera != null)
        {
            _projectionCamera.Enabled = true;
            _projectionCamera.Zoom = Vector2.One;
        }
        UpdateProjectionLayout();
    }

    private void OnMainViewportVisibilityChanged(int state, int previousState) => ApplyMainViewportVisibility(state);
    private void ApplyMainViewportVisibility(int state) => set_observed(state != MainViewportVisibilityNone);

    private void ApplyObservationFeedback()
    {
        SetObservationBallProgress(_observationValue);
        UpdatePresenceLight(_observationValue);
        if (_errorVfxMaterial != null)
        {
            var instability = 1.0f - _observationValue;
            SetErrorFeedback(max_error_shake_power * instability, max_error_color_rate * instability);
        }
        UpdateObservationPulse(_observationValue);
        UpdateObservationDissolve(_observationValue);
        UpdateOffscreenProjection();
        UpdateOffscreenProjectionStyle(_observationValue);
    }

    private void SetGameplayComponentsForStageIntro(bool enabled, bool allowAnimation)
    {
        if (components == null)
        {
            return;
        }

        foreach (var child in components.GetChildren())
        {
            if (child is ComponentBase component)
            {
                component.enabled = enabled || (allowAnimation && child.Name == "AnimationComponent");
            }
        }
    }

    private void ShowOnlyObservationMeter(bool visible)
    {
        if (_observationProgressBar == null)
        {
            return;
        }

        if (_observationProgressBar.GetParent() is CanvasLayer observationLayer)
        {
            observationLayer.Visible = visible;
            foreach (var child in observationLayer.GetChildren())
            {
                if (child is CanvasItem canvasItem)
                {
                    canvasItem.Visible = false;
                }
            }
        }

        _observationProgressBar.Visible = visible;
    }

    private void SetIntroObservationProgress(float value)
    {
        _mainViewportObserved = true;
        _blindObservationSources.Clear();
        _isObserved = true;
        _observationValue = Mathf.Clamp(value, 0.0f, DefaultObservationValue);
        SetObservationBallProgress(_observationValue);
        if (!_introObservationAnimationActive)
        {
            ApplyObservationFeedback();
        }
    }

    private void SetObservationBallProgress(float value)
    {
        _observationBallMaterial?.SetShaderParameter("progress", Mathf.Clamp(value, 0.0f, DefaultObservationValue));
    }

    private void UpdatePresenceLight(float ratio)
    {
        if (_presenceLight == null)
        {
            return;
        }

        _presenceLight.Energy = Mathf.Lerp(0.06f, 0.4f, Mathf.Clamp(ratio, 0.0f, 1.0f));
    }

    private void UpdateObservationPulse(float ratio)
    {
        if (_observationProgressBar == null)
        {
            return;
        }

        if (ratio >= 0.3f || _introObservationAnimationActive)
        {
            _observationProgressBar.Scale = _observationProgressBaseScale;
            return;
        }

        var pulse = 1.0f + 0.05f * Mathf.Sin(Time.GetTicksMsec() * 0.001f * Mathf.Tau * 2.8f);
        _observationProgressBar.Scale = _observationProgressBaseScale * pulse;
    }

    private void UpdateObservationDissolve(float ratio)
    {
        _observationSpriteAlpha = Mathf.Lerp(0.4f, 1.0f, ratio);
        ApplySpriteAlpha();

        if (_dissolveOverlay == null)
        {
            return;
        }

        SyncPlayerVisualOverlays();
        var active = ratio < 0.3f && !_introObservationAnimationActive;
        _dissolveOverlay.Visible = active;
        if (!active)
        {
            return;
        }

        _dissolveOverlay.Modulate = new Color(1.0f, 1.0f, 1.0f, Mathf.Clamp(1.0f - ratio, 0.0f, 0.85f));
        _dissolveMaterial?.SetShaderParameter("dissolve_amount", Mathf.Clamp(1.0f - ratio / 0.3f, 0.0f, 1.0f));
    }

    private void SyncPlayerVisualOverlays()
    {
        if (_sprite2D == null)
        {
            return;
        }

        SyncSpriteOverlay(_dissolveOverlay);
        SyncSpriteOverlay(_errorVfx);
    }

    private void SyncSpriteOverlay(Sprite2D? overlay)
    {
        if (overlay == null || _sprite2D == null)
        {
            return;
        }

        overlay.Texture = _sprite2D.Texture;
        overlay.Frame = _sprite2D.Frame;
        overlay.Hframes = _sprite2D.Hframes;
        overlay.Vframes = _sprite2D.Vframes;
        overlay.FlipH = _sprite2D.FlipH;
        overlay.FlipV = _sprite2D.FlipV;
    }

    private void QueuePlayerVisualOverlaySync()
    {
        if (_visualOverlaySyncQueued || !IsInsideTree())
        {
            return;
        }

        _visualOverlaySyncQueued = true;
        CallDeferred(nameof(FlushPlayerVisualOverlaySync));
    }

    public void FlushPlayerVisualOverlaySync()
    {
        _visualOverlaySyncQueued = false;
        SyncPlayerVisualOverlays();
    }

    private void ApplySpriteAlpha()
    {
        if (_sprite2D == null)
        {
            return;
        }

        var modulate = _sprite2D.Modulate;
        modulate.A = _defaultSpriteModulate.A * _observationSpriteAlpha * _hitBlinkAlpha;
        _sprite2D.Modulate = modulate;
    }

    public void flash_white(double attackSeconds = 0.04, double releaseSeconds = 0.16)
    {
        if (_sprite2D == null)
        {
            return;
        }

        var flashColor = new Color(1.75f, 1.9f, 2.0f, _sprite2D.Modulate.A);
        var restoreColor = _defaultSpriteModulate;
        restoreColor.A = _defaultSpriteModulate.A * _observationSpriteAlpha * _hitBlinkAlpha;

        var tween = CreateTween();
        tween.TweenProperty(_sprite2D, "modulate", flashColor, attackSeconds);
        tween.TweenProperty(_sprite2D, "modulate", restoreColor, releaseSeconds);
    }

    private void UpdateOffscreenProjection()
    {
        if (_offscreenProjection == null)
        {
            return;
        }

        UpdateProjectionLayout();
        var shouldShow = show_offscreen_projection && !_isObserved && _observationValue < offscreen_projection_visible_threshold;
        _offscreenProjection.Visible = shouldShow;
        if (_projectionViewport != null)
        {
            _projectionViewport.RenderTargetUpdateMode = shouldShow ? SubViewport.UpdateMode.Always : SubViewport.UpdateMode.Disabled;
        }
        if (_projectionCamera != null)
        {
            _projectionCamera.GlobalPosition = GlobalPosition;
        }
    }

    private void UpdateOffscreenProjectionStyle(float ratio)
    {
        var danger = 1.0f - Mathf.Clamp((ratio - 0.15f) / 0.35f, 0.0f, 1.0f);
        var color = new Color(
            Mathf.Lerp(0.0f, 1.0f, danger),
            Mathf.Lerp(0.88f, 0.08f, danger),
            Mathf.Lerp(1.0f, 0.0f, danger),
            1.0f
        );

        if (_projectionBorder != null)
        {
            _projectionBorder.Modulate = color;
        }
        if (_trackingLabel != null)
        {
            _trackingLabel.Modulate = color;
        }
    }

    private void UpdateProjectionLayout()
    {
        if (_offscreenProjection == null)
        {
            return;
        }

        var viewportSize = GetViewportRect().Size;
        _offscreenProjection.Size = offscreen_projection_size;
        _offscreenProjection.Position = new Vector2(
            Mathf.Max(offscreen_projection_margin.X, viewportSize.X - offscreen_projection_size.X - offscreen_projection_margin.X),
            offscreen_projection_margin.Y
        );
    }

    private void InitStatusStrip()
    {
        var canvasLayer = GetNodeOrNull<CanvasLayer>("CanvasLayer");
        if (canvasLayer == null)
        {
            return;
        }

        var scene = ResourceLoader.Load<PackedScene>("res://scenes/UiOrgan/StatusStrip/status_strip.tscn");
        if (scene == null)
        {
            return;
        }

        var strip = scene.Instantiate<Control>();
        strip.Position = new Vector2(4.0f, 54.0f);
        canvasLayer.AddChild(strip);
        _cameraSealIndicator = strip.GetNodeOrNull<Node>("%CameraSealIndicator");
        _laserReadyIndicator = strip.GetNodeOrNull<Node>("%LaserReadyIndicator");
        _dashCooldownIndicator = strip.GetNodeOrNull<Node>("%DashCooldownIndicator");

        if (can_laser)
        {
            _laserReadyIndicator?.Call("set_unlocked", true);
        }
    }

    private void TickDashCooldownIndicator()
    {
        if (_dashCooldownIndicator == null || _dashComponent == null)
        {
            return;
        }

        var state = _dashComponent.Call("get_component_data").AsGodotDictionary();
        if (state == null)
        {
            return;
        }

        var remaining = (float)state["cooldown_remaining"];
        var total = (float)state["cooldown_time"];
        _dashCooldownIndicator.Call("set_cooldown", remaining, total);
    }

    public void seal_camera_pause(float seconds = -1.0f)
    {
        var duration = seconds < 0.0f ? camera_pause_seal_default_seconds : seconds;
        _cameraPauseSealTimer = Mathf.Max(_cameraPauseSealTimer, duration);
        _cameraPauseSealed = true;
        _cameraSealIndicator?.Call("set_active", true, _cameraPauseSealTimer);
    }

    public void clear_camera_pause_seal()
    {
        _cameraPauseSealTimer = 0.0f;
        _cameraPauseSealed = false;
        _cameraSealIndicator?.Call("set_active", false, 0.0f);
    }

    public bool is_camera_pause_sealed() => _cameraPauseSealed;
    public bool can_use_camera_pause() => can_pause && !_cameraPauseSealed && !_inputLockedByDialogue;

    private void TickCameraPauseSeal(float delta)
    {
        if (!_cameraPauseSealed)
        {
            return;
        }

        _cameraPauseSealTimer -= delta;
        _cameraSealIndicator?.Call("update_timer", _cameraPauseSealTimer);
        if (_cameraPauseSealTimer <= 0.0f)
        {
            clear_camera_pause_seal();
        }
    }

    private void TickPlayerLaser(float delta)
    {
        if (_playerLaser == null)
        {
            return;
        }

        if (_laserDemoActive)
        {
            return;
        }

        if (!can_laser || is_dead || _inputLockedByDialogue || !Input.IsActionPressed("laser"))
        {
            SetPlayerLaserActive(false);
            return;
        }

        if (!spend_observation(laser_observation_cost_per_second * delta))
        {
            SetPlayerLaserActive(false);
            return;
        }

        var source = GlobalPosition + laser_source_offset;
        _playerLaser.set_source(source, GetGlobalMousePosition() - source);
        SetPlayerLaserActive(true);
    }

    public async Task play_laser_demo(Vector2 direction, float seconds)
    {
        if (_playerLaser == null || !IsInsideTree())
        {
            return;
        }

        var tree = GetTree();
        if (tree == null)
        {
            return;
        }

        var version = ++_laserDemoVersion;
        _laserDemoActive = true;
        var resolvedDirection = direction.IsZeroApprox() ? Vector2.Right : direction.Normalized();
        FaceLaserDemoDirection(resolvedDirection);
        var durationMs = Mathf.Max(Mathf.RoundToInt(Mathf.Max(seconds, 0.05f) * 1000.0f), 50);
        var endTicks = Time.GetTicksMsec() + (ulong)durationMs;

        try
        {
            while (version == _laserDemoVersion && !is_dead && Time.GetTicksMsec() < endTicks)
            {
                var source = GlobalPosition + laser_source_offset;
                _playerLaser.set_source(source, resolvedDirection);
                SetPlayerLaserActive(true, false);
                await ToSignal(tree, SceneTree.SignalName.ProcessFrame);
            }
        }
        finally
        {
            if (version == _laserDemoVersion)
            {
                _laserDemoActive = false;
                SetPlayerLaserActive(false, false);
            }
        }
    }

    private void SetPlayerLaserActive(bool active, bool playEdgeCues = true)
    {
        _playerLaser?.set_active(active);
        _laserReadyIndicator?.Call("set_firing", active);
        if (active)
        {
            if (!_laserWasActive && playEdgeCues)
            {
                AudioCues.Play(AudioCue.PlayerLaserShot);
            }

            _laserWasActive = true;
            AudioCues.StartLoop(AudioCue.PlayerLaserLoop, AudioCues.PlayerLaserLoopKey);
            return;
        }

        if (!_laserWasActive)
        {
            return;
        }

        _laserWasActive = false;
        AudioCues.StopLoop(AudioCues.PlayerLaserLoopKey);
        if (playEdgeCues)
        {
            AudioCues.Play(AudioCue.PlayerLaserShutdown);
        }
    }

    public void unlock_laser()
    {
        set_laser_unlocked(true);
    }

    public void set_laser_unlocked(bool unlocked)
    {
        can_laser = unlocked;
        PersistLaserUnlockState(unlocked);
        _laserReadyIndicator?.Call("set_unlocked", unlocked);
        if (!unlocked)
        {
            SetPlayerLaserActive(false);
        }
    }

    public bool is_laser_unlocked() => can_laser;

    private void FaceLaserDemoDirection(Vector2 direction)
    {
        if (Mathf.Abs(direction.X) <= 0.05f)
        {
            return;
        }

        _body_flip_pending = false;
        heading = direction.X > 0.0f ? Vector2.Right : Vector2.Left;
        base._update_body_scale();
    }

    public void unlock_window_expand()
    {
        set_window_expand_unlocked(true);
    }

    public void set_window_expand_unlocked(bool unlocked)
    {
        can_window_expand = unlocked;
        PersistWindowExpandUnlockState(unlocked);
        if (!unlocked)
        {
            EndWindowExpand();
        }
    }

    public bool is_window_expand_unlocked() => can_window_expand;

    public void set_window_expand_suppressed_by_boss(bool suppressed)
    {
        _windowExpandSuppressedByBoss = suppressed;
        if (suppressed)
        {
            EndWindowExpand();
        }
    }

    private void TickWindowExpand(float delta)
    {
        if (_windowExpandSuppressedByBoss || !can_window_expand || is_dead || _inputLockedByDialogue || !IsWindowExpandInputPressed())
        {
            EndWindowExpand();
            return;
        }

        var manager = ResolveWindowBoundsManager();
        if (manager == null)
        {
            EndWindowExpand();
            return;
        }

        if (!spend_observation(window_expand_observation_cost_per_second * delta))
        {
            EndWindowExpand(manager);
            return;
        }

        _windowExpandProgress = Mathf.Clamp(
            _windowExpandProgress + delta / Mathf.Max(window_expand_ramp_seconds, 0.05f),
            0.0f,
            1.0f);
        ApplyWindowExpand(manager);
    }

    private static bool IsWindowExpandInputPressed()
    {
        return InputMap.HasAction("window_expand") && Input.IsActionPressed("window_expand");
    }

    private void ApplyWindowExpand(WindowBoundsManager manager)
    {
        var edges = WindowExpandEdges(_windowExpandProgress);
        if (_windowExpandTemporaryToken == 0)
        {
            _windowExpandTemporaryToken = manager.begin_temporary_edges(edges, (int)GetInstanceId());
            return;
        }

        manager.begin_temporary_edges(edges, _windowExpandTemporaryToken);
    }

    private void EndWindowExpand(WindowBoundsManager? manager = null)
    {
        if (_windowExpandTemporaryToken == 0)
        {
            return;
        }

        (manager ?? ResolveWindowBoundsManager())?.end_temporary_edges(_windowExpandTemporaryToken);
        _windowExpandTemporaryToken = 0;
        _windowExpandProgress = 0.0f;
    }

    private Dictionary WindowExpandEdges(float scale = 1.0f)
    {
        var clampedScale = Mathf.Clamp(scale, 0.0f, 1.0f);
        return new Dictionary
        {
            ["left"] = Mathf.RoundToInt(window_expand_left * clampedScale),
            ["top"] = Mathf.RoundToInt(window_expand_top * clampedScale),
            ["right"] = Mathf.RoundToInt(window_expand_right * clampedScale),
            ["bottom"] = Mathf.RoundToInt(window_expand_bottom * clampedScale),
        };
    }

    private WindowBoundsManager? ResolveWindowBoundsManager()
    {
        return GetTree()?.GetFirstNodeInGroup(WindowBoundsManager.GROUP_NAME) as WindowBoundsManager;
    }

    private void LoadLaserUnlockState()
    {
        var custom = GetPlayerCustomData();
        if (!custom.ContainsKey(LaserUnlockedCustomKey))
        {
            return;
        }

        can_laser = custom[LaserUnlockedCustomKey].AsBool();
    }

    private void LoadWindowExpandUnlockState()
    {
        var custom = GetPlayerCustomData();
        if (!custom.ContainsKey(WindowExpandUnlockedCustomKey))
        {
            return;
        }

        can_window_expand = custom[WindowExpandUnlockedCustomKey].AsBool();
    }

    private static void PersistLaserUnlockState(bool unlocked)
    {
        var custom = GetPlayerCustomData();
        custom[LaserUnlockedCustomKey] = unlocked;
        GdAccess.PlayerModule?.Set("custom", custom);
    }

    private static void PersistWindowExpandUnlockState(bool unlocked)
    {
        var custom = GetPlayerCustomData();
        custom[WindowExpandUnlockedCustomKey] = unlocked;
        GdAccess.PlayerModule?.Set("custom", custom);
    }

    private static Dictionary GetPlayerCustomData()
    {
        var playerModule = GdAccess.PlayerModule;
        if (playerModule == null)
        {
            return new Dictionary();
        }

        var customVariant = playerModule.Get("custom");
        if (customVariant.VariantType == Variant.Type.Dictionary)
        {
            return customVariant.AsGodotDictionary();
        }

        var custom = new Dictionary();
        playerModule.Set("custom", custom);
        return custom;
    }

    private void OnDashStart(Vector2 dashDirection)
    {
        StopFootstepAudio();
        AudioCues.PlayPlayerDash();
        AnchorHeadingToDash(dashDirection);
        canying_component?.Call("set_enable", true);
    }

    private void OnDashEnd()
    {
        _dash_heading_locked = false;
        canying_component?.Call("set_enable", false);
    }

    private void OnJumped()
    {
        StopFootstepAudio();
        if (CanPlayMovementAudio())
        {
            AudioCues.PlayPlayerJump();
        }
    }

    private void OnLanded()
    {
        StopFootstepAudio();
        if (CanPlayMovementAudio() && IsOnFloor())
        {
            AudioCues.PlayPlayerLand();
            _footstepTimer = footstep_interval_seconds * 0.65f;
        }
    }

    private void TickFootstepAudio(float delta)
    {
        if (!ShouldPlayFootstepAudio())
        {
            StopFootstepAudio();
            return;
        }

        _footstepTimer -= delta;
        if (_footstepTimer > 0.0f)
        {
            return;
        }

        var footstepAudio = AudioCues.PlayFootstepMetal();
        if (footstepAudio != null)
        {
            TrackFootstepAudio(footstepAudio);
        }
        var speedScale = Mathf.Clamp(Mathf.Abs(Velocity.X) / 220.0f, 0.85f, 1.2f);
        _footstepTimer = footstep_interval_seconds / speedScale;
    }

    private bool CanPlayMovementAudio()
    {
        return !_stageIntroLogicLocked
            && !is_dead
            && !_inputLockedByDialogue;
    }

    private bool ShouldPlayFootstepAudio()
    {
        return CanPlayMovementAudio()
            && IsOnFloor()
            && Mathf.Abs(GetMovementInputX()) > 0.1f
            && Mathf.Abs(Velocity.X) >= footstep_min_horizontal_speed
            && _dashComponent?.is_dashing != true;
    }

    private float GetMovementInputX()
    {
        if (_inputComponent == null)
        {
            return 0.0f;
        }
        return _inputComponent.get_direction().X;
    }

    private void StopMovementAudio()
    {
        StopFootstepAudio();
    }

    private void StopFootstepAudio()
    {
        _footstepTimer = 0.0f;
        for (var index = _activeFootstepAudioPlayers.Count - 1; index >= 0; index--)
        {
            var player = _activeFootstepAudioPlayers[index];
            if (GodotObject.IsInstanceValid(player))
            {
                player.Stop();
            }
        }
        _activeFootstepAudioPlayers.Clear();
    }

    private void TrackFootstepAudio(AudioStreamPlayer player)
    {
        _activeFootstepAudioPlayers.Add(player);
        player.Finished += () => _activeFootstepAudioPlayers.Remove(player);
    }

    public override void _update_body_scale()
    {
        if (_dash_heading_locked)
        {
            _body_flip_pending = false;
            base._update_body_scale();
            return;
        }
        if (IsOnFloor() && IsPlayingGroundTurnAnimation())
        {
            _body_flip_pending = true;
            return;
        }

        _body_flip_pending = false;
        base._update_body_scale();
    }

    private void OnAnimationFinished(StringName animationName)
    {
        var config = animation_component?.Get("config").AsGodotObject();
        var changeDir = config?.Get("change_dir").AsStringName() ?? default;
        if (animationName == changeDir)
        {
            _body_flip_pending = false;
            base._update_body_scale();
        }
    }

    private static void ConnectIfNeeded(GodotObject node, StringName signal, Callable callable)
    {
        if (!node.IsConnected(signal, callable))
        {
            node.Connect(signal, callable);
        }
    }

    private bool IsPlayingGroundTurnAnimation()
    {
        var priority = animation_component?.Get("current_priority").AsInt32() ?? -1;
        return priority == 15;
    }

    private void AnchorHeadingToDash(Vector2 dashDirection)
    {
        _dash_heading_locked = true;
        _body_flip_pending = false;
        if (!Mathf.IsZeroApprox(dashDirection.X))
        {
            heading = dashDirection.X > 0.0f ? Vector2.Right : Vector2.Left;
        }
        base._update_body_scale();
    }

    private void SetErrorFeedback(float shakePower, float colorRate)
    {
        _errorVfxMaterial?.SetShaderParameter("shake_power", shakePower);
        _errorVfxMaterial?.SetShaderParameter("shake_color_rate", colorRate);
    }

    public Dictionary get_component_data()
    {
        var data = get_all_component_data();
        data["is_dead"] = is_dead;
        data["heading"] = heading;
        data["velocity"] = Velocity;
        data["is_on_floor"] = IsOnFloor();
        data["is_observed"] = _isObserved;
        data["observation_value"] = _observationValue;
        return data;
    }
}
