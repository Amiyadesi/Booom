shader_type canvas_item;
render_mode blend_mix;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float break_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 impact_point = vec2(0.5, 0.5);
uniform float point_jitter : hint_range(0.0, 0.48) = 0.0;
uniform float crack_width : hint_range(0.0, 0.03) = 0.0;
uniform float transparency : hint_range(0.0, 1.0) = 0.0;
uniform float blackout_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float deep_black_alpha : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float crack_pattern(vec2 uv) {
	vec2 delta = uv - impact_point;
	float angle = atan(delta.y, delta.x);
	float dist = length(delta);
	float rays = abs(sin(angle * 13.0 + hash12(floor(uv * 18.0)) * 2.4));
	float radial = smoothstep(0.86, 0.08, dist);
	float line = 1.0 - smoothstep(crack_width, crack_width * 3.0 + 0.0001, rays * dist);
	return clamp(line * radial * step(0.0001, crack_width), 0.0, 1.0);
}

void fragment() {
	vec4 base = texture(screen_tex, SCREEN_UV);
	float crack = crack_pattern(UV);
	float jitter = point_jitter * break_progress;
	vec2 offset = (vec2(hash12(UV * 41.0), hash12(UV * 47.0)) - 0.5) * jitter * 0.018;
	vec3 refracted = texture(screen_tex, clamp(SCREEN_UV + offset, vec2(0.0), vec2(1.0))).rgb;
	vec3 darkened = mix(refracted, vec3(0.0), clamp(deep_black_alpha, 0.0, 1.0));
	darkened = mix(darkened, vec3(0.02, 0.07, 0.09), transparency);
	darkened += vec3(0.85, 0.95, 1.0) * crack * 0.55;
	darkened = mix(darkened, vec3(0.0), clamp(blackout_alpha, 0.0, 1.0));
	float alpha = max(max(blackout_alpha, deep_black_alpha), max(transparency, crack * 0.9));
	COLOR = vec4(mix(base.rgb, darkened, clamp(alpha, 0.0, 1.0)), clamp(alpha, 0.0, 1.0));
}
