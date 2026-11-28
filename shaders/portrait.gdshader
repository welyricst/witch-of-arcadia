// 立绘和小头像。matte：图带不透明底色时把四边羽化掉（现在的立绘是透明底，不用开）。
shader_type canvas_item;

uniform float matte = 0.0;
// 圆形头像（耳机通讯条用）。
uniform float circle = 0.0;

// 节点的调色（modulate）。片元里的 COLOR 已经乘过贴图，直接再乘贴图会把颜色压暗，所以单独传过来。
varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float a = 1.0;
	if (matte > 0.0) {
		float ex = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
		float ey = smoothstep(0.0, 0.1, UV.y);
		a = mix(1.0, ex * ey, matte);
	}
	if (circle > 0.0) {
		a *= 1.0 - smoothstep(0.46, 0.5, length(UV - vec2(0.5)));
	}
	COLOR = vec4(c.rgb, c.a * a) * modulate;
}
