// 从窗户洒进来的一道光（月光、晨光）。画在一块四边形上：上边是窗口，下边落在地上。
// 两边是柔的；里面有几条明暗不同的细光，很慢地漂；越往下越淡。往上叠亮，不遮东西。
// pool = true 时画的是落在地上的那片光斑（一个压扁的椭圆）。
shader_type canvas_item;
render_mode unshaded, blend_add;

// 两边化开多宽（占这道光宽度的比例）。
uniform float soft = 0.24;
// 里面分几条细光。
uniform float rays = 6.0;
// 细光漂得多快。
uniform float drift = 0.035;
uniform bool pool = false;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

void fragment() {
	float a;
	if (pool) {
		float d = length((UV - vec2(0.5)) * 2.0);
		a = 1.0 - smoothstep(0.15, 1.0, d);
		a *= 0.75 + 0.25 * noise1(UV.x * rays + TIME * drift);
	} else {
		float across = smoothstep(0.0, soft, UV.x) * smoothstep(0.0, soft, 1.0 - UV.x);
		float ray = 0.5 + 0.5 * noise1(UV.x * rays + TIME * drift);
		ray *= 0.75 + 0.25 * noise1(UV.x * rays * 2.7 - TIME * drift * 1.7 + 9.0);
		float along = smoothstep(0.0, 0.08, UV.y) * mix(1.0, 0.32, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
		a = across * ray * along;
	}
	COLOR = vec4(COLOR.rgb, COLOR.a * a);
}
