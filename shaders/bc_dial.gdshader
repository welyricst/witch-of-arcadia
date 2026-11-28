// 广播室怀表的上视窗：窗里是一张会转的半昼半夜轮盘。照美术特效包 v2.4 的 broadcast_dial_aperture.gdshader。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D wheel : filter_nearest, repeat_disable;
// 轮盘转了多少（弧度）。
uniform float angle = 0.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = floor(UV * 64.0) + 0.5 - vec2(32.0, 34.0);
	float c = cos(angle), s = sin(angle);
	vec2 q = floor(vec2(c * p.x + s * p.y, -s * p.x + c * p.y) + 22.0);
	vec4 col = texture(wheel, (clamp(q, vec2(0.0), vec2(43.0)) + 0.5) / 44.0);
	COLOR = texture(TEXTURE, UV).a > 0.5 ? vec4(mix(vec3(0.0706, 0.0392, 0.1059), col.rgb, col.a), 1.0) * tint : vec4(0.0);
}
