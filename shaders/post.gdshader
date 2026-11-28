// 全屏后期：暗部调色、暗角、颗粒；切换世界时的聚焦（四周收紧、变暗、褪色）；黑场。
// 画在世界上面、界面下面。泛光由 Main 里的 WorldEnvironment 做。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest, repeat_disable;

uniform vec4 shadow_tint : source_color = vec4(0.02, 0.07, 0.13, 1.0);
uniform float shadow_tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float grain_amount : hint_range(0.0, 0.1) = 0.012;
// 聚焦进度 0–1：四周往里收紧、变暗、褪色。
uniform float focus : hint_range(0.0, 1.0) = 0.0;
// 聚焦中心（屏幕 UV）。
uniform vec2 focus_center = vec2(0.5, 0.5);
// 0 = 正常，1 = 全黑。
uniform float fade = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 c = texture(screen_texture, SCREEN_UV).rgb;

	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c += (1.0 - clamp(lum * 2.2, 0.0, 1.0)) * shadow_tint.rgb * shadow_tint_amount;

	vec2 d = vec2((SCREEN_UV.x - 0.5) * 2.0, (SCREEN_UV.y - 0.5) * 1.7);
	c *= 1.0 - vignette_strength * pow(clamp(length(d) - 0.3, 0.0, 1.0), 1.5);

	// 聚焦：四周往里收紧到只剩中间一小块，其余全黑，颜色褪掉一半。
	float fr = length(vec2((SCREEN_UV.x - focus_center.x) * 2.0, (SCREEN_UV.y - focus_center.y) * 1.7));
	float edge = mix(1.8, 0.35, focus);
	c *= 1.0 - focus * smoothstep(edge, edge + 0.45, fr);
	c = mix(c, vec3((c.r + c.g + c.b) / 3.0), focus * 0.5);

	c += (hash(FRAGCOORD.xy + fract(TIME) * 97.0) - 0.5) * grain_amount * (1.0 + focus * 2.5);
	c *= 1.0 - fade;
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
