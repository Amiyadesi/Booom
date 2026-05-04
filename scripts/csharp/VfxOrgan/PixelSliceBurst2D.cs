using Godot;

[GlobalClass]
public partial class PixelSliceBurst2D : Node2D
{
    [Export(PropertyHint.Range, "1,64,1,suffix:px")] public int cell_size = 8;
    [Export(PropertyHint.Range, "0.0,900.0,1.0,suffix:px/s")] public float min_speed = 70.0f;
    [Export(PropertyHint.Range, "0.0,1200.0,1.0,suffix:px/s")] public float max_speed = 260.0f;
    [Export(PropertyHint.Range, "0.01,5.0,0.01,suffix:s")] public float lifetime = 0.65f;
    [Export(PropertyHint.Range, "0.01,2.0,0.01,suffix:s")] public float fade_seconds = 0.28f;
    [Export(PropertyHint.Range, "0.0,4.0,0.05")] public float fragment_scale = 1.0f;
    [Export] public Vector2 gravity = new(0.0f, 120.0f);
    [Export] public int random_seed = 0;

    private readonly RandomNumberGenerator _rng = new();

    public override void _Ready()
    {
        if (random_seed == 0)
        {
            _rng.Randomize();
        }
        else
        {
            _rng.Seed = (ulong)random_seed;
        }
    }

    public void emit_from_sprite(Sprite2D source)
    {
        EmitFromSprite(source);
    }

    public void EmitFromSprite(Sprite2D source)
    {
        if (source == null || source.Texture == null)
        {
            return;
        }

        var texture = ResolveTextureAndRegion(source, out var frameRegion);
        if (texture == null || frameRegion.Size.X <= 0.0f || frameRegion.Size.Y <= 0.0f)
        {
            return;
        }

        GlobalPosition = source.GlobalPosition;
        var safeCellSize = Mathf.Max(cell_size, 1);
        var sourceDrawOrigin = source.Centered ? -frameRegion.Size * 0.5f : Vector2.Zero;
        sourceDrawOrigin += source.Offset;

        for (var y = 0.0f; y < frameRegion.Size.Y; y += safeCellSize)
        {
            for (var x = 0.0f; x < frameRegion.Size.X; x += safeCellSize)
            {
                var size = new Vector2(
                    Mathf.Min(safeCellSize, frameRegion.Size.X - x),
                    Mathf.Min(safeCellSize, frameRegion.Size.Y - y));
                if (size.X <= 0.0f || size.Y <= 0.0f)
                {
                    continue;
                }

                var fragmentRegion = new Rect2(frameRegion.Position + new Vector2(x, y), size);
                var fragmentLocalCenter = sourceDrawOrigin + new Vector2(x + size.X * 0.5f, y + size.Y * 0.5f);
                SpawnFragment(source, texture, fragmentRegion, fragmentLocalCenter);
            }
        }

        var cleanupTimer = GetTree()?.CreateTimer(lifetime + fade_seconds + 0.05f);
        if (cleanupTimer != null)
        {
            cleanupTimer.Timeout += QueueFree;
        }
    }

    private Texture2D? ResolveTextureAndRegion(Sprite2D source, out Rect2 frameRegion)
    {
        var texture = source.Texture;
        var baseRegion = new Rect2(Vector2.Zero, texture.GetSize());
        if (texture is AtlasTexture atlasTexture && atlasTexture.Atlas != null)
        {
            texture = atlasTexture.Atlas;
            baseRegion = atlasTexture.Region;
        }

        if (source.RegionEnabled && source.RegionRect.Size != Vector2.Zero)
        {
            baseRegion = source.RegionRect;
        }

        var hframes = Mathf.Max(source.Hframes, 1);
        var vframes = Mathf.Max(source.Vframes, 1);
        var frameSize = new Vector2(baseRegion.Size.X / hframes, baseRegion.Size.Y / vframes);
        var frame = Mathf.Clamp(source.Frame, 0, hframes * vframes - 1);
        var frameX = frame % hframes;
        var frameY = frame / hframes;
        frameRegion = new Rect2(
            baseRegion.Position + new Vector2(frameX * frameSize.X, frameY * frameSize.Y),
            frameSize);
        return texture;
    }

    private void SpawnFragment(Sprite2D source, Texture2D texture, Rect2 regionRect, Vector2 sourceLocalCenter)
    {
        var fragment = new Sprite2D
        {
            Texture = texture,
            RegionEnabled = true,
            RegionRect = regionRect,
            Centered = true,
            Modulate = source.Modulate,
            ZIndex = source.ZIndex + 1,
            YSortEnabled = source.YSortEnabled,
        };

        AddChild(fragment);
        fragment.GlobalPosition = source.ToGlobal(sourceLocalCenter);
        fragment.GlobalRotation = source.GlobalRotation;
        fragment.GlobalScale = source.GlobalScale * fragment_scale;

        var direction = (sourceLocalCenter - source.Offset).Normalized();
        if (direction.IsZeroApprox())
        {
            direction = Vector2.Right.Rotated(_rng.RandfRange(0.0f, Mathf.Tau));
        }

        direction = direction.Rotated(_rng.RandfRange(-0.55f, 0.55f));
        var speed = _rng.RandfRange(min_speed, max_speed);
        var travel = direction * speed * lifetime + gravity * lifetime * lifetime * 0.5f;
        var spin = _rng.RandfRange(-Mathf.Pi * 2.0f, Mathf.Pi * 2.0f);

        var tween = fragment.CreateTween();
        tween.SetParallel(true);
        tween.TweenProperty(fragment, "global_position", fragment.GlobalPosition + travel, lifetime)
            .SetTrans(Tween.TransitionType.Cubic)
            .SetEase(Tween.EaseType.Out);
        tween.TweenProperty(fragment, "rotation", fragment.Rotation + spin, lifetime)
            .SetTrans(Tween.TransitionType.Sine)
            .SetEase(Tween.EaseType.Out);
        tween.TweenProperty(fragment, "modulate:a", 0.0f, fade_seconds)
            .SetDelay(Mathf.Max(lifetime - fade_seconds, 0.0f));
        tween.Finished += fragment.QueueFree;
    }
}
