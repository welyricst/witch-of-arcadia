shader_type canvas_item;
render_mode unshaded;
// 世界切换（美术特效包“世界切换 v1.0”的 enter_arcadia / exit_arcadia 两个着色器，改成盖在新世界上面的一层）：
// from_tex 是切换前拍下的画面；光圈里 / 揭开的地方透明，露出底下已经换好的新世界。
// mode 0 = 进阿卡迪亚：从 origin_uv 长出一圈带八瓣起伏的光圈；mode 1 = 回现实：旧画面先褪成冷色，再按遮罩一条条揭开。
uniform sampler2D from_tex : filter_nearest, repeat_disable;
uniform sampler2D peel_mask : filter_nearest, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 pixel_grid = vec2(256.0, 144.0);
uniform vec2 origin_uv = vec2(0.5);
uniform int mode = 0;

void fragment() {
	vec2 cell = floor(UV * pixel_grid), uv = (cell + 0.5) / pixel_grid;
	vec4 a = texture(from_tex, uv);
	vec4 clear = vec4(0.0);
	vec4 col;
	if (mode == 0) {
		vec2 v = (uv - origin_uv) * pixel_grid;
		float petal = 1.0 + 0.12 * cos(8.0 * atan(v.y, v.x + 0.00001));
		float limit = length(max(origin_uv, 1.0 - origin_uv) * pixel_grid) / 0.88 + 5.0;
		float d = length(v) / petal - progress * limit;
		vec2 m = mod(cell, 2.0);
		float bayer = (m.x * 2.0 + m.y * 3.0 - 4.0 * m.x * m.y) * 0.5;
		float led = min(mod(v.x + v.y + 512.0, 12.0), mod(v.x - v.y + 512.0, 12.0));
		col = d < bayer ? clear : a;
		if (d > 1.0 && d < 6.0 && bayer < 1.0) col.rgb = mix(a.rgb, vec3(0.961, 0.812, 0.463), 0.13);
		if (d < 0.0 && d > -9.0 && bayer < 1.0) col = vec4(1.0, 0.973, 0.894, 0.2);
		if (d > -5.0 && d < -3.0) col = vec4(0.769, 0.573, 1.0, 1.0);
		if (abs(d - bayer) < 1.3) col = vec4(0.961, 0.812, 0.463, 1.0);
		if (abs(d) < 8.0 && led < 1.0) col = vec4(1.0, 0.973, 0.894, 1.0);
	} else {
		float phase = floor(progress * 10.0);
		float band = min(abs(cell.y - (23.0 + phase * 2.0)), min(abs(cell.y - (80.0 - phase)), abs(cell.y - (111.0 + phase))));
		float shift = (progress < 0.78 && band < 1.1) ? (mod(cell.y, 2.0) < 1.0 ? 6.0 : -4.0) : 0.0;
		vec4 src = texture(from_tex, uv + vec2(shift / pixel_grid.x, 0.0));
		float l = dot(src.rgb, vec3(0.28, 0.56, 0.16));
		vec4 cool = vec4(mix(src.rgb, l * vec3(0.81, 0.94, 1.0), min(0.85, progress * 4.4)), src.a);
		float mask = texture(peel_mask, uv).r;
		float sweep = (progress - 0.22) / 0.66;
		col = mask < sweep ? clear : cool;
		float edge = mask - sweep;
		if (progress >= 0.22 && progress < 0.90) {
			if (edge >= 0.0 && edge < 0.006) col = vec4(0.949, 0.984, 1.0, 1.0);
			else if (edge > -0.006 && edge < 0.0) col = vec4(0.302, 0.443, 0.541, 1.0);
			else if (edge < 0.011 && edge >= 0.006 && mod(cell.y, 3.0) < 1.0) col = vec4(0.62, 0.204, 0.329, 1.0);
		}
		float rim = min(min(cell.x, cell.y), min(pixel_grid.x - cell.x - 1.0, pixel_grid.y - cell.y - 1.0));
		if (progress > 0.78 && progress < 0.97 && rim == mod(phase, 2.0) && mod(cell.x + cell.y, 29.0) < 6.0) col = vec4(0.62, 0.769, 0.839, 1.0);
	}
	COLOR = progress <= 0.0 ? a : (progress >= 1.0 ? clear : col);
}
