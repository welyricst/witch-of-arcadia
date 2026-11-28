// 人物脚下的影子。美术交付的原件：art/交付/2026-11-24_场景v4.0/07_着色器与效果预览/着色器/SH01_人物落地投影_v4.0.gdshader，这里原样照搬。
// 只为倒影加了两样（原件假定小人是单张图、和方块同一个放大倍数）：
// frame_x / frame_count = 横排序列帧里现在是第几帧、一共几帧；actor_px_per_quad_px = 方块一个像素等于小人贴图几个像素。
shader_type canvas_item;
render_mode unshaded, blend_mix;

// Draw on a transparent native-pixel quad below the character and above the floor.
uniform sampler2D actor_rgba : source_color, filter_nearest, repeat_disable;
uniform vec2 quad_native_px = vec2(112.0, 40.0);
uniform vec2 foot_on_quad_px = vec2(56.0, 2.0);
uniform vec2 foot_on_actor_px = vec2(32.0, 55.0);
uniform vec2 actor_native_px = vec2(64.0, 80.0);
uniform float footprint_half_width = 7.5;
uniform bool actor_faces_left = false;
uniform bool sunlit_ground = false;
uniform float cast_direction : hint_range(-1.0,1.0) = 1.0;
uniform float material_reflection : hint_range(0.0,0.16) = 0.0;
uniform float frame_x = 0.0;
uniform float frame_count = 1.0;
uniform float actor_px_per_quad_px = 1.0;
vec4 reflected(vec2 loc) {
    loc *= actor_px_per_quad_px;
    vec2 uv = (foot_on_actor_px + vec2(actor_faces_left ? -loc.x : loc.x, -(loc.y - 1.0)/0.75) + vec2(0.5)) / actor_native_px;
    if (any(lessThan(uv,vec2(0.0))) || any(greaterThanEqual(uv,vec2(1.0)))) { return vec4(0.0); }
    uv.x = (uv.x + frame_x) / frame_count;
    vec4 s = texture(actor_rgba,uv);
    return vec4(s.rgb*s.a,s.a);
}
void fragment() {
    vec2 xy = UV*quad_native_px - foot_on_quad_px;
    vec2 v = xy - vec2(0.0,1.0);
    float ell = dot(v/vec2(footprint_half_width,1.34),v/vec2(footprint_half_width,1.34));
    float contact = (xy.y>=0.0 && ell<=5.0) ? 0.48*exp(-0.97*ell) : 0.0;
    vec2 axis = vec2(cast_direction*(sunlit_ground ? 24.0 : 14.0),sunlit_ground ? 7.0 : 5.0);
    float t = clamp(dot(v,axis)/dot(axis,axis),0.0,1.0);
    vec2 ray = (v-axis*t)/vec2(footprint_half_width*(1.0-0.22*t),sunlit_ground ? 1.65 : 2.35);
    float cast_a = (sunlit_ground ? 0.32 : 0.25)*exp(-1.2*dot(ray,ray))*(1.0-0.82*t);
    if (xy.y<0.0 || cast_a<0.009) { cast_a=0.0; }
    vec4 mir = vec4(0.0);
    if (material_reflection>0.0 && xy.y>=1.0) {
        for (int j=-1;j<=1;j++) {
            for (int i=-1;i<=1;i++) {
                vec2 tap = vec2(float(i),float(j));
                mir += exp(-dot(tap,tap)/(2.0*0.55*0.55))*reflected(xy+tap);
            }
        }
        float side = exp(-1.0/(2.0*0.55*0.55));
        mir *= material_reflection*exp(-(xy.y-1.0)/5.5)/((1.0+2.0*side)*(1.0+2.0*side));
    }
    vec4 shade=vec4((sunlit_ground ? vec3(0.169,0.161,0.184) : vec3(0.129,0.157,0.184))*cast_a,cast_a);
    vec4 pm=shade+(1.0-cast_a)*mir;
    pm=vec4(vec3(0.137,0.137,0.157)*contact,contact)+(1.0-contact)*pm;
    COLOR=vec4(pm.a>0.00001 ? pm.rgb/pm.a : vec3(0.0),pm.a);
}