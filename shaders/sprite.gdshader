// 小人和物件共用：靠近可交互的东西时的描边，外加几个程序调色的开关（压暗、褪色，演出用）。
shader_type canvas_item;

// 色相偏移，0~1 转一圈。
uniform float hue = 0.0;
// 饱和度，1 = 不变。
uniform float sat = 1.0;
// 叠色（相乘）。
uniform vec3 tint = vec3(1.0);
// 压暗，1 = 不变。
uniform float dark = 1.0;
// 把图的下面这一截藏掉（占整张图高度的比例）：人站在桌子后面时用。
uniform float clip_bottom = 0.0;
// 描边强度 0~1（靠近可交互的东西时亮起）。
uniform float outline = 0.0;
uniform vec4 outline_color : source_color = vec4(1.0, 0.93, 0.72, 1.0);
// 受光的起伏有多明显。
uniform float bump = 1.6;
// 光影加强版：用凹凸图（把轮廓抹圆算出来的）代替上面那种“按明暗算”的起伏，0 = 不用，越大人越“鼓”。
uniform float round_light = 0.0;
// 描边像素的透明度记号（看不出来），light() 认它跳过受光。
const float OUTLINE_TAG = 0.996;
// 描边粗细，单位是贴图像素。
uniform float outline_px = 1.0;

vec3 hue_rotate(vec3 c, float turns) {
	float a = turns * 6.28318530718;
	vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

// 节点的调色（modulate）。片元里的 COLOR 已经乘过贴图，直接再乘贴图会把颜色压暗，所以单独传过来。
varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (hue != 0.0) {
		c.rgb = hue_rotate(c.rgb, hue);
	}
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = max(mix(vec3(l), c.rgb, sat), vec3(0.0)) * tint * dark;
	float edge = 0.0;
	if (outline > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * outline_px;
		float n = max(max(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
				max(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
		edge = n * (1.0 - c.a) * outline;
	}
	// 法线：只按轮廓算（贴图的不透明度），轮廓边上往外翻，灯照过来的那一侧会亮一道边；轮廓里面当平面。
	// 原来按明暗起伏算，脸上眼睛、嘴、腮红这些小细节被灯一照就一块亮一块暗，看着脏（策划 11/28）。
	vec2 np = TEXTURE_PIXEL_SIZE;
	float hl = texture(TEXTURE, UV - vec2(np.x, 0.0)).a;
	float hr = texture(TEXTURE, UV + vec2(np.x, 0.0)).a;
	float hu = texture(TEXTURE, UV - vec2(0.0, np.y)).a;
	float hd = texture(TEXTURE, UV + vec2(0.0, np.y)).a;
	NORMAL = normalize(vec3((hl - hr) * bump, (hu - hd) * bump, 1.0));
	if (round_light > 0.0) {
		vec2 n = texture(NORMAL_TEXTURE, UV).rg * 2.0 - 1.0;
		// 圆柱一样的大起伏为主，再叠一点原来的细节
		NORMAL = normalize(vec3(n.x * round_light + (hl - hr) * 0.5, -n.y * round_light + (hu - hd) * 0.5, 0.55));
	}
	if (UV.y > 1.0 - clip_bottom) {
		c.a = 0.0;
	}
	// 描边不吃人物身上的调色（试玩反馈 11/28：不同的人描边颜色不一样）；灯光也不照它（见 light()），
	// 环境色由 entity.gd 按场景反算进 outline_color，走到哪都是同一个颜色。
	vec4 col = c * modulate;
	if (edge > 0.0) {
		col = mix(col, vec4(outline_color.rgb, OUTLINE_TAG), edge);
	}
	COLOR = col;
}

// 和 Godot 默认的 2D 受光一样（按法线算明暗），只有描边像素（透明度打了记号）不受光。
void light() {
	if (abs(COLOR.a - OUTLINE_TAG) < 0.002) {
		LIGHT = vec4(0.0);
	} else {
		float cNdotL = max(0.0, dot(NORMAL, LIGHT_DIRECTION));
		LIGHT = vec4(LIGHT_COLOR.rgb * COLOR.rgb * LIGHT_ENERGY * cNdotL, LIGHT_COLOR.a);
	}
}
