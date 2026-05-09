using Godot;
using Godot.Collections;

[GlobalClass]
public partial class WindowAlignmentZone : Control
{
    [Export] public Color fill_color = new(0.2f, 0.95f, 0.78f, 0.12f);
    [Export] public Color border_color = new(0.2f, 0.95f, 0.78f, 0.62f);
    [Export] public float border_width = 3.0f;

    private Rect2I _screenRect;

    public override void _Ready()
    {
        MouseFilter = MouseFilterEnum.Ignore;
    }

    public override void _Draw()
    {
        var localRect = new Rect2(Vector2.Zero, Size);
        DrawRect(localRect, fill_color, true);
        DrawRect(localRect, border_color, false, border_width);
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
        }

        QueueRedraw();
    }

    public Rect2I get_screen_rect() => _screenRect;
}
