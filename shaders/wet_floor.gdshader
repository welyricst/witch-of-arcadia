// 湿地面反光（试验）：盖在地面那一条上，把墙和灯实时倒映下来。画在人物下面（人的倒影由人脚下的投影着色器管）。
// 两部分：一是墙脚的倒影（以墙脚线为镜面，一格对一格，不抹糊，越往下越淡）；
// 二是灯在湿地上映出来的一片光（按每盏灯的位置、颜色和它此刻的亮度算，灯闪地上也闪）。
// 都按美术的像素格子（3×3 游戏像素）对齐，所以看上去还是像素画，不是一团雾。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;

// 这块方块多大（游戏画面像素），脚本里填。
uniform vec2 rect_px = vec2(768.0, 60.0);
// 美术的一个像素是几个游戏画面像素。
uniform float cell = 3.0;
// 墙脚倒影有多亮（0 = 没有）。
uniform float mirror = 0.22;
// 倒影往下多少个游戏像素淡到三分之一。
uniform float mirror_fade = 22.0;
// 灯在地上映出来的那片光有多亮。
uniform float streak = 0.16;
// 场景里的灯（脚本每帧填）：lamp_x = 灯的横坐标和半宽（灯管有半宽，圆灯是 0），游戏画面像素；
// lamp_col = 灯的颜色 × 它现在有多亮（灯闪的那一下会掉下去，地上跟着暗）。
uniform int lamp_count = 0;
uniform vec2 lamp_x[8];
uniform vec3 lamp_col[8];
// 灯管两头在地上化开多宽（游戏画面像素）。
uniform float lamp_soft = 46.0;
// 反光的颜色（湿地面偏冷一点）。
uniform vec3 tint = vec3(0.92, 0.97, 1.05);

void fragment() {
	// 游戏像素 → 屏幕 UV 的换算（这块方块没有旋转，直接用导数）
	vec2 px2uv = vec2(dFdx(SCREEN_UV.x) / dFdx(UV.x), dFdy(SCREEN_UV.y) / dFdy(UV.y)) / rect_px;
	vec2 p = UV * rect_px;
	// 对到格子中心
	vec2 c = (floor(p / cell) + 0.5) * cell;
	vec2 to_cell = (c - p) * px2uv;
	vec3 base = texture(screen, SCREEN_UV).rgb;

	// 一、墙脚的倒影：格子 c 往下 d，就取墙脚线往上 d 的那一格
	float d = c.y;
	vec3 refl = texture(screen, SCREEN_UV + to_cell + vec2(0.0, -2.0 * d) * px2uv).rgb;
	float fall = exp(-d / mirror_fade);

	// 二、灯：正对着灯的那一段地面最亮，往两边化开
	vec3 glint = vec3(0.0);
	for (int i = 0; i < lamp_count; i++) {
		float off = max(abs(c.x - lamp_x[i].x) - lamp_x[i].y, 0.0);
		float w = 1.0 - smoothstep(0.0, lamp_soft, off);
		glint += lamp_col[i] * w * w;
	}
	float glint_fall = 0.15 + 0.85 * exp(-d / 26.0);

	// 地面本身越暗的地方（积水、砖缝）反得越清楚
	float floor_l = dot(base, vec3(0.299, 0.587, 0.114));
	float wetness = mix(1.2, 0.75, clamp(floor_l * 2.0, 0.0, 1.0));

	vec3 add = (refl * mirror * fall + glint * streak * glint_fall) * tint * wetness;
	COLOR = vec4(base + add, 1.0);
}
