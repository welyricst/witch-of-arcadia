// 幻象的边缘：盖在幻象背景上面、人物下面。越靠四周越模糊、越泛一层暖雾，还轻轻地晃；
// 贴近地面的那一条逐渐透明，让幻象“浮”在真实的地面上。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
// 0 = 看不出来，1 = 最明显。
uniform float amount = 1.0;
uniform vec3 haze : source_color = vec3(1.0, 0.95, 0.82);

void fragment() {
	vec2 d = (UV - vec2(0.5, 0.46)) * vec2(1.85, 2.0);
	float e = smoothstep(0.66, 1.18, length(d));
	// 最下面贴着地面的一条也算边缘
	e = max(e, smoothstep(0.86, 0.98, UV.y));
	vec2 wob = vec2(sin(UV.y * 38.0 + TIME * 1.3), cos(UV.x * 27.0 + TIME * 1.1)) * 0.0028 * e;
	// 中间也留一点点柔化，把缩放过的像素抹匀
	vec3 c = textureLod(screen, SCREEN_UV + wob, (0.2 + e * 2.6) * amount).rgb;
	c = mix(c, haze, e * 0.3 * amount);
	float a = (1.0 - smoothstep(0.93, 1.0, UV.y)) * step(0.001, amount);
	COLOR = vec4(c, a);
}
