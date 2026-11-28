// 广播室：黑液从四周往中间吞掉画面。照美术特效包 v2.4 的 broadcast_swallow.gdshader。
shader_type canvas_item;
render_mode unshaded;

// 吞了多少：0 = 没开始，1 = 全黑。
uniform float amount = 0.0;

void fragment() {
	vec2 p = floor(UV * vec2(256.0, 144.0)) + 0.5;
	vec2 xy = abs((p - vec2(128.0, 72.0)) / vec2(128.0, 72.0));
	float wave = 0.045 * sin(p.y * 0.23) + 0.03 * sin(p.x * 0.19 + p.y * 0.10);
	float edge = max(xy.x, xy.y) + wave;
	float threshold = 1.10 - 1.23 * amount;
	float a = step(threshold, edge);
	// 吞进来的那条边是一圈暗紫
	vec3 c = (edge < threshold + 0.018 && amount < 0.96) ? vec3(0.083, 0.034, 0.105) : vec3(0.0);
	COLOR = vec4(c, amount >= 1.0 ? 1.0 : a);
}
