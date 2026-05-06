shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.3;
uniform vec4 vignette_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
    vec2 uv = UV - 0.5;
    float vignette = 1.0 - dot(uv, uv) * strength * 4.0;
    vignette = clamp(vignette, 0.0, 1.0);
    COLOR = vec4(vignette_color.rgb, (1.0 - vignette) * vignette_color.a);
}
