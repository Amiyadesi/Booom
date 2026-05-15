using Godot;
using Godot.Collections;

[GlobalClass]
public partial class WindowAlignmentZone : Control
{
    [Export] public Color fill_color = new(0.06f, 0.26f, 0.30f, 0.026f);
    [Export] public Color border_color = new(0.20f, 0.92f, 0.86f, 0.68f);
    [Export] public float border_width = 2.0f;
    [Export(PropertyHint.Range, "4,96,1,suffix:px")] public float corner_length = 34.0f;
    [Export(PropertyHint.Range, "1,12,0.5,suffix:px")] public float corner_thickness = 3.0f;
    [Export(PropertyHint.Range, "4,48,1,suffix:px")] public float scanline_spacing = 18.0f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float scanline_alpha = 0.08f;
    [Export(PropertyHint.Range, "0,1,0.01")] public float scanline_flicker_amount = 0.22f;
    [Export(PropertyHint.Range, "0,8,0.1,suffix:Hz")] public float scanline_drift_speed = 2.4f;
    [Export(PropertyHint.Range, "0,96,1,suffix:px")] public float edge_tick_spacing = 64.0f;
    [Export(PropertyHint.Range, "2,32,1,suffix:px")] public float edge_tick_length = 12.0f;

    private Rect2I _screenRect;
    private float _flickerPhase;
    private float _spawnFlash;

    public override void _Ready()
    {
        MouseFilter = MouseFilterEnum.Ignore;
        SetProcess(true);
    }

    public override void _Process(double delta)
    {
        if (Size.X <= 0.0f || Size.Y <= 0.0f)
        {
            return;
        }

        _flickerPhase += (float)delta * scanline_drift_speed;
        _spawnFlash = Mathf.Max(0.0f, _spawnFlash - (float)delta / 0.55f);
        QueueRedraw();
    }

    public override void _Draw()
    {
        var localRect = new Rect2(Vector2.Zero, Size);
        var flash = FlashStrength();
        DrawRect(localRect, fill_color, true);
        if (flash > 0.0f)
        {
            DrawRect(localRect, new Color(border_color.R, border_color.G, border_color.B, 0.10f * flash), true);
        }
        DrawRect(localRect, new Color(border_color.R, border_color.G, border_color.B, (border_color.A * 0.30f + flash * 0.55f) * HologramFlicker()), false, border_width + flash * 2.0f);
        DrawEdgeTicks(localRect);
        DrawSurveillanceCorners(localRect);
        DrawScanlines(localRect);
    }

    public void configure(Rect2I screenRect, Dictionary? options = null)
    {
        _screenRect = screenRect;
        Size = screenRect.Size;
        MouseFilter = MouseFilterEnum.Ignore;
        if (options != null)
        {
            if (options.TryGetValue("fill_color", out var fillVariant) && fillVariant.VariantType == Variant.Type.Color)
            {
                fill_color = fillVariant.AsColor();
            }
            if (options.TryGetValue("border_color", out var borderVariant) && borderVariant.VariantType == Variant.Type.Color)
            {
                border_color = borderVariant.AsColor();
            }
            if (options.TryGetValue("border_width", out var widthVariant))
            {
                border_width = Mathf.Max(1.0f, (float)widthVariant.AsDouble());
            }
            if (options.TryGetValue("corner_length", out var cornerVariant))
            {
                corner_length = Mathf.Max(4.0f, (float)cornerVariant.AsDouble());
            }
            if (options.TryGetValue("scanline_spacing", out var scanVariant))
            {
                scanline_spacing = Mathf.Max(4.0f, (float)scanVariant.AsDouble());
            }
        }

        QueueRedraw();
    }

    public Rect2I get_screen_rect() => _screenRect;

    public void play_spawn_flash()
    {
        _spawnFlash = 1.0f;
        QueueRedraw();
    }

    private void DrawSurveillanceCorners(Rect2 rect)
    {
        var x0 = rect.Position.X;
        var y0 = rect.Position.Y;
        var x1 = rect.End.X;
        var y1 = rect.End.Y;
        var length = Mathf.Min(corner_length, Mathf.Min(rect.Size.X, rect.Size.Y) * 0.36f);
        var color = new Color(border_color.R, border_color.G, border_color.B, (border_color.A + FlashStrength() * 0.38f) * HologramFlicker(0.4f));
        var width = Mathf.Max(corner_thickness, border_width);

        DrawLine(new Vector2(x0, y0), new Vector2(x0 + length, y0), color, width);
        DrawLine(new Vector2(x0, y0), new Vector2(x0, y0 + length), color, width);
        DrawLine(new Vector2(x1, y0), new Vector2(x1 - length, y0), color, width);
        DrawLine(new Vector2(x1, y0), new Vector2(x1, y0 + length), color, width);
        DrawLine(new Vector2(x0, y1), new Vector2(x0 + length, y1), color, width);
        DrawLine(new Vector2(x0, y1), new Vector2(x0, y1 - length), color, width);
        DrawLine(new Vector2(x1, y1), new Vector2(x1 - length, y1), color, width);
        DrawLine(new Vector2(x1, y1), new Vector2(x1, y1 - length), color, width);
    }

    private void DrawScanlines(Rect2 rect)
    {
        var spacing = Mathf.Max(scanline_spacing, 4.0f);
        var flash = FlashStrength();
        var scanColor = new Color(border_color.R, border_color.G, border_color.B, (scanline_alpha + flash * 0.18f) * HologramFlicker(0.9f));
        for (var y = rect.Position.Y + spacing; y < rect.End.Y; y += spacing)
        {
            var localAlpha = scanColor.A * HologramFlicker(y * 0.025f);
            DrawLine(new Vector2(rect.Position.X + 3.0f, y), new Vector2(rect.End.X - 3.0f, y), new Color(scanColor.R, scanColor.G, scanColor.B, localAlpha), 1.0f);
        }
    }

    private void DrawEdgeTicks(Rect2 rect)
    {
        var spacing = Mathf.Max(edge_tick_spacing, 16.0f);
        var length = Mathf.Min(edge_tick_length, Mathf.Min(rect.Size.X, rect.Size.Y) * 0.08f);
        var color = new Color(border_color.R, border_color.G, border_color.B, (border_color.A * 0.42f + FlashStrength() * 0.28f) * HologramFlicker(1.3f));

        for (var x = rect.Position.X + spacing; x < rect.End.X - spacing * 0.5f; x += spacing)
        {
            DrawLine(new Vector2(x, rect.Position.Y), new Vector2(x, rect.Position.Y + length), color, 1.0f);
            DrawLine(new Vector2(x, rect.End.Y), new Vector2(x, rect.End.Y - length), color, 1.0f);
        }

        for (var y = rect.Position.Y + spacing; y < rect.End.Y - spacing * 0.5f; y += spacing)
        {
            DrawLine(new Vector2(rect.Position.X, y), new Vector2(rect.Position.X + length, y), color, 1.0f);
            DrawLine(new Vector2(rect.End.X, y), new Vector2(rect.End.X - length, y), color, 1.0f);
        }
    }

    private float HologramFlicker(float offset = 0.0f)
    {
        var wave = 0.5f + 0.5f * Mathf.Sin(_flickerPhase * Mathf.Tau + offset);
        return Mathf.Clamp(1.0f - scanline_flicker_amount * wave, 0.35f, 1.0f);
    }

    private float FlashStrength()
    {
        return _spawnFlash * _spawnFlash;
    }
}
