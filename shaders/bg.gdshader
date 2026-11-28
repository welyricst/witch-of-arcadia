// 背景：按图自己的明暗起伏当场算出法线（亮的地方当作凸起），这样灯照上去砖缝、木纹、窗框会有受光面和背光面。
// 不用给每张背景单独画法线图。
shader_type canvas_item;

// 起伏有多明显。
uniform float bump = 2.2;
// 隔几个贴图像素取样（背景是放大 3 倍的图，所以隔 3 个）。
uniform float step_px = 3.0;
// 提亮暗部：1 = 不动，越大暗的地方提得越多（特别暗的夜景用，亮的地方基本不变）。
uniform float lift = 1.0;
// 画面最底下的地面一点点虚化（美术 README 第 4 节：从画面高度的 0.88 处开始，到底边最多 4.5 个“1536 宽的显示像素”）。
uniform float bottom_start = 0.88;
uniform float bottom_sigma = 4.5;
// 贴图一个像素等于多少个“1536 宽的显示像素”（背景图是 768 一屏，所以是 2）。
uniform float px_scale = 2.0;

// 节点的调色。片元里的 COLOR 已经乘过贴图，虚化时要自己重新取贴图，所以单独传过来。
varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * step_px;
	vec3 w = vec3(0.299, 0.587, 0.114);
	float l = dot(texture(TEXTURE, UV - vec2(px.x, 0.0)).rgb, w);
	float r = dot(texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb, w);
	float u = dot(texture(TEXTURE, UV - vec2(0.0, px.y)).rgb, w);
	float d = dot(texture(TEXTURE, UV + vec2(0.0, px.y)).rgb, w);
	NORMAL = normalize(vec3((l - r) * bump, (u - d) * bump, 1.0));
	// 底部虚化：越靠近底边越虚
	float k = smoothstep(bottom_start, 1.0, SCREEN_UV.y);
	if (k > 0.0) {
		float radius = bottom_sigma * k / px_scale;
		vec4 acc = vec4(0.0);
		float wsum = 0.0;
		for (int iy = -2; iy <= 2; iy++) {
			for (int ix = -2; ix <= 2; ix++) {
				vec2 tap = vec2(float(ix), float(iy)) * 0.6;
				float wt = exp(-0.5 * dot(tap, tap));
				vec4 s = texture(TEXTURE, UV + tap * radius * TEXTURE_PIXEL_SIZE);
				acc += vec4(s.rgb * s.a, s.a) * wt;
				wsum += wt;
			}
		}
		acc /= wsum;
		COLOR = vec4(acc.a > 0.0001 ? acc.rgb / acc.a : vec3(0.0), acc.a) * modulate;
	}
	// 注意：到这里 COLOR 已经是“贴图 × 调色”了，不能再乘一次贴图（否则整张图会被压暗）。
	COLOR.rgb = pow(COLOR.rgb, vec3(1.0 / lift));
}
