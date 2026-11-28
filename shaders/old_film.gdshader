shader_type canvas_item;
// 回忆的胶片质感（策划 11/27）：泛黄、颗粒、暗角、偶尔的竖划痕和灰尘、亮度轻轻闪。
// 盖在回忆三幕的整个画面上（对话框在界面层，不受影响）。噪点按 256×144 的像素格走，和像素画对齐。
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 pixel_grid = vec2(256.0, 144.0);
uniform float sepia = 0.42;
uniform float grain = 0.07;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(SCREEN_UV * pixel_grid);
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	// 泛黄、褪色
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 tone = vec3(l * 1.07 + 0.03, l * 0.97 + 0.015, l * 0.78);
	c = mix(c, tone, sepia);
	c = mix(vec3(0.5), c, 0.9);
	// 一秒 12 格的胶片：颗粒、灰尘、划痕都按这个节拍跳
	float f = floor(TIME * 12.0);
	c += (hash(cell + f * 17.0) - 0.5) * grain;
	// 亮度轻轻闪
	c *= 0.97 + 0.04 * hash(vec2(f, 3.0));
	// 竖划痕：偶尔一道，细、亮
	float sx = floor(hash(vec2(f, 9.0)) * pixel_grid.x);
	if (hash(vec2(f, 5.0)) > 0.72 && abs(cell.x - sx) < 0.5) c += vec3(0.18, 0.16, 0.12);
	// 灰尘：零星几个暗点
	if (hash(cell * 0.73 + f * 3.1) > 0.9985) c *= 0.35;
	// 暗角
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * 1.25;
	COLOR = vec4(c, 1.0);
}
