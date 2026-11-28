// 广播室：怀表被捏碎那一下，全屏反色顿一帧，再留一点残像。照美术特效包 v2.4 的 invert_flash.gdshader。
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_color : hint_screen_texture, filter_nearest, repeat_disable;
// 0 = 反色，1 = 只剩一点偏紫的残像。
uniform float afterimage = 0.0;

void fragment() {
	vec3 original = texture(screen_color, SCREEN_UV).rgb;
	vec3 inverted = clamp(vec3(1.0) - original * 2.8, 0.0, 1.0);
	COLOR = vec4(mix(inverted, original + vec3(0.20, 0.12, 0.24), afterimage), 1.0);
}
