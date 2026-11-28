// 移轴景深：远景、中远景、前景这几层用。离“对焦带”（人物站的那一条）越远越虚，画面四周比中间更虚。
// 写法和数值照美术交付的 arcadia_tilt_shift_v4.0.gdshader（7×7 取样、中心到边缘的虚化半径），
// 只是改成了每一层自己虚自己（原版是几层先各画进一张图、再在一个全屏着色器里合成）。
shader_type canvas_item;

// 虚化半径：画面中心 → 画面边缘。单位是“1536 宽的显示像素”（美术标的单位）。
uniform vec2 sigma = vec2(6.5, 11.5);
// 对焦带的上下边界（占画面高度的比例）。
uniform vec2 middle_y = vec2(0.44, 0.86);
// 单屏场景：左右两侧也算“边缘”。长场景只有上下算（屏与屏的接缝处要保持一致）。
uniform bool edge_x = true;
// 贴图一个像素等于多少个“1536 宽的显示像素”（普通场景的图是 768 一屏，所以是 2）。
uniform float px_scale = 2.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float lens_field(vec2 uv) {
	float dx = edge_x ? clamp((abs(uv.x - 0.5) - 0.30) / 0.20, 0.0, 1.0) : 0.0;
	float dy = max(clamp((middle_y.x - uv.y) / max(middle_y.x, 0.001), 0.0, 1.0),
			clamp((uv.y - middle_y.y) / max(1.0 - middle_y.y, 0.001), 0.0, 1.0));
	return smoothstep(0.15, 1.0, length(vec2(0.85 * dx, dy)));
}

void fragment() {
	float radius = mix(sigma.x, sigma.y, lens_field(SCREEN_UV)) / px_scale;
	vec4 accum = vec4(0.0);
	float weight_sum = 0.0;
	for (int iy = -3; iy <= 3; iy++) {
		for (int ix = -3; ix <= 3; ix++) {
			vec2 tap = vec2(float(ix), float(iy)) * 0.82;
			float weight = exp(-0.5 * dot(tap, tap));
			vec4 c = texture(TEXTURE, UV + tap * radius * TEXTURE_PIXEL_SIZE);
			c.rgb *= c.a;
			accum += weight * c;
			weight_sum += weight;
		}
	}
	accum /= weight_sum;
	COLOR = vec4(accum.a > 0.00001 ? accum.rgb / accum.a : vec3(0.0), accum.a) * tint;
}
