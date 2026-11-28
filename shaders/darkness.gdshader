// 魔女崩溃时涌出来的黑暗：一团粘稠的、会流动的液体，从 src 往外漫、往下淌。
// 光（light / light_r）能驱散它：光照到的地方黑暗退开，交界处有一道被灼烧的亮线；光照不到的地方一直是黑的。
// held = 被权杖压住的程度：整团黑暗的表面都泛起那道亮线（被光箍住了）。
// 盖在整个场景上面（一张和画面一样大的 ColorRect）。
shader_type canvas_item;
render_mode unshaded;

// 画面大小（像素）。
uniform vec2 view = vec2(768.0, 432.0);
// 黑暗从哪里涌出来、已经漫了多远（像素）。
uniform vec2 src = vec2(674.0, 200.0);
uniform float spread = 0.0;
// 光在哪、照多远、什么颜色。light_r = 0 就是没有光。
uniform vec2 light = vec2(0.0);
uniform float light_r = 0.0;
uniform vec3 light_col : source_color = vec3(1.0, 0.8, 0.4);
uniform float held : hint_range(0.0, 1.0) = 0.0;
// 一格多大（像素），做出像素画的颗粒。
uniform float cell = 2.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 grad(vec2 p) {
	float a = hash(p) * 6.2831853;
	return vec2(cos(a), sin(a));
}

// 梯度噪声：比“每格一个随机数”的噪声圆润，没有一格一格的方块感。
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f);
	float b = dot(grad(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y) * 0.7 + 0.5;
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += noise(p) * a;
		p = rot * p * 2.02 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v / 0.9375;
}

// 2×2 的抖点：两档颜色之间用它过渡，是像素画的画法。
float dither(vec2 cellpos) {
	vec2 m = mod(cellpos, 2.0);
	return (m.x + m.y * 2.0 == 0.0 ? 0.0 : (m.x + m.y * 2.0 == 3.0 ? 0.25 : (m.x + m.y * 2.0 == 2.0 ? 0.5 : 0.75))) - 0.375;
}

void fragment() {
	vec2 p = floor(UV * view / cell) * cell;
	float t = TIME;
	vec2 q = p / 110.0;
	// 液体自己在慢慢搅动：先把取样的位置扭一扭
	vec2 w = vec2(fbm(q + vec2(0.0, t * 0.2)), fbm(q + vec2(5.2, -t * 0.16)));
	float n = fbm(q * 1.2 + w * 1.8 + vec2(t * 0.07, 0.0));

	// 离源头多远。往下淌得比往上爬得快。
	vec2 dv = p - src;
	dv.y *= dv.y > 0.0 ? 0.74 : 1.22;
	float d = length(dv);
	// body > 0 的地方在黑暗里。边缘被噪声顶出鼓包；被压住以后鼓包小一些，更像一团被箍紧的东西。
	float lumpy = mix(0.55, 0.3, held);
	float body = spread - d + (n - 0.5) * (spread * lumpy + 30.0);
	// 往下垂的几道“滴落”
	body += max(dv.y, 0.0) * (noise(vec2(p.x / 22.0, t * 0.12)) - 0.42) * 0.55 * (1.0 - held);
	float a = step(0.0, body);

	// 光：边界微微翻滚
	float ld = length(p - light);
	float lr = light_r * (1.0 + (fbm(q * 2.6 + vec2(-t * 0.3, t * 0.2)) - 0.5) * 0.22);
	float on = step(0.5, light_r);
	a *= 1.0 - step(ld, lr) * on;

	// 质感。先算一张“液面高度”：取样位置被扭两层（像墨在水里搅开），扭的方向随时间慢慢变，所以一直在缓缓翻搅。
	vec2 f0 = (p - src) / 78.0;
	vec2 w1 = vec2(fbm(f0 + vec2(1.7, 9.2) + vec2(t * 0.09, -t * 0.05)), fbm(f0 + vec2(8.3, 2.8) + vec2(-t * 0.06, t * 0.08)));
	vec2 w2 = vec2(fbm(f0 + w1 * 2.6 + vec2(3.1, 7.7) + t * 0.04), fbm(f0 + w1 * 2.6 + vec2(6.4, 1.3) - t * 0.05));
	float h = fbm(f0 + w2 * 2.4);
	// 高度分成几档颜色，档与档之间用抖点过渡
	float hd = h + dither(p / cell) * 0.045;
	vec3 col = vec3(0.01, 0.006, 0.024);
	col = mix(col, vec3(0.034, 0.02, 0.074), step(0.46, hd));
	col = mix(col, vec3(0.07, 0.042, 0.142), step(0.56, hd));
	col = mix(col, vec3(0.125, 0.08, 0.235), step(0.66, hd));
	// 油一样的细纹：高度恰好跨过某个值的地方是一条细线
	col = mix(col, vec3(0.09, 0.055, 0.18), step(abs(h - 0.51), 0.006) * 0.8);
	// 高光：液面朝着光的那一侧亮（离光越近越明显）。把扭曲的方向当作液面的朝向。
	vec3 nrm = normalize(vec3((w2 - 0.5) * 2.6, 0.55));
	vec3 lv = normalize(vec3(light - p, 120.0));
	float spec = pow(max(dot(nrm, lv), 0.0), 18.0) * on * smoothstep(lr + 260.0, lr, ld);
	col = mix(col, vec3(0.34, 0.27, 0.56), step(0.5, spec + dither(p / cell) * 0.2));
	col = mix(col, vec3(0.72, 0.66, 0.9), step(0.86, spec));
	// 液面：贴着边缘的一条略亮（反光），最外面一格是深色描边
	col = mix(col, vec3(0.15, 0.1, 0.27), smoothstep(16.0, 5.0, body));
	col = mix(col, vec3(0.3, 0.22, 0.48), step(body, 7.0) * step(4.0, body));
	col = mix(col, vec3(0.0, 0.0, 0.012), step(body, 3.0));

	// 被光灼到：紧贴光的边界是一道细亮线，往里是一圈很快暗下去的余光
	float edge = (ld - lr) * on + 9999.0 * (1.0 - on);
	float line = step(edge, 3.0);
	float glow = smoothstep(34.0, 3.0, edge) * 0.42;
	col = mix(col, light_col, clamp(line + glow * glow, 0.0, 1.0));
	// 被权杖箍住：整团的表面都是这道亮线
	float hline = step(body, 4.0) * held;
	float hglow = smoothstep(26.0, 4.0, body) * 0.38 * held;
	col = mix(col, light_col, clamp(hline + hglow * hglow, 0.0, 1.0));

	COLOR = vec4(col, a);
}
