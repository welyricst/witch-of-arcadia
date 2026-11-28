// 广播室：魔女的手从黑里一粒一粒显出来，手腕那头一直是散的。照美术特效包 v2.4 的 witch_hand_dissolve.gdshader。
shader_type canvas_item;
render_mode unshaded;

uniform float reveal : hint_range(0.0, 1.0) = 1.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV / TEXTURE_PIXEL_SIZE);
	vec4 src = texture(TEXTURE, UV);
	float noise = grain(cell);
	float wrist = smoothstep(0.84, 1.0, UV.y);
	float threshold = clamp(0.55 * noise + 0.23 * UV.y + 0.28 * wrist, 0.0, 1.0);
	vec4 result = src * tint;
	result.a *= step(threshold, reveal) * step(wrist * 0.95, noise + 0.01);
	if (abs(threshold - reveal) < 0.045 && reveal < 0.96 && src.a > 0.0) {
		result.rgb = mix(result.rgb, vec3(0.48, 0.24, 0.72), 0.50);
	}
	COLOR = result;
}
