class_name ActorShadow
extends ColorRect
## 人物脚下的影子，用美术交付的着色器（shaders/actor_shadow.gdshader = SH01_人物落地投影_v4.0）：
## 紧贴鞋底的一小团暗影，加一条往背光方向拖出去的投影。
## 投影往哪边拖：附近有灯就背着最近的那盏灯（人走过灯下，影子从一边转到另一边）；
## 没有灯的露天场景按太阳的方向（从左上照下来，影子往右）。

const SHADER := preload("res://shaders/actor_shadow.gdshader")
## 美术定的：影子画在一块 112×40 原像素的透明方块上，脚底在方块里的 (56, 2)。小人在游戏里放大 3 倍。
const QUAD := Vector2(112, 40)
const FOOT := Vector2(56, 2)
const SCALE := 3.0
## 多远以内的灯算“附近”。
const REACH := 460.0

var _dir := 0.5
var _mat: ShaderMaterial


func _init() -> void:
	color = Color.WHITE
	size = QUAD * SCALE
	position = -FOOT * SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = -1
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat


## 湿地面上人的倒影：把现在显示的那个小人的图交给着色器，它会贴着脚底映一段压扁的倒影。amount = 多亮，0 = 没有。
func _reflect(amount: float) -> void:
	var sp: CharSprite = null
	if amount > 0.0:
		for c in get_parent().get_children():
			if c is CharSprite and (c as CharSprite).visible:
				sp = c
				break
	if sp == null or sp.texture == null:
		_mat.set_shader_parameter(&"material_reflection", 0.0)
		return
	var frame_size := Vector2(sp.texture.get_width() / float(sp.hframes), sp.texture.get_height())
	_mat.set_shader_parameter(&"actor_rgba", sp.texture)
	_mat.set_shader_parameter(&"actor_native_px", frame_size)
	_mat.set_shader_parameter(&"foot_on_actor_px", -sp.offset)
	_mat.set_shader_parameter(&"actor_faces_left", sp.flip_h)
	_mat.set_shader_parameter(&"frame_x", float(sp.frame))
	_mat.set_shader_parameter(&"frame_count", float(sp.hframes))
	_mat.set_shader_parameter(&"actor_px_per_quad_px", SCALE / sp.scale.x)
	_mat.set_shader_parameter(&"material_reflection", amount)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var me: Vector2 = (get_parent() as Node2D).global_position
	var want := 0.6
	var best := REACH
	for n in get_tree().get_nodes_in_group(&"lamp"):
		var l := n as Lamp
		if not l.is_visible_in_tree() or l.global_position.y > me.y - 30.0:
			continue
		var dx: float = me.x - l.global_position.x
		if absf(dx) < best:
			best = absf(dx)
			want = clampf(dx / 110.0, -1.0, 1.0)
	_dir = lerpf(_dir, want, clampf(delta * 6.0, 0.0, 1.0))
	_mat.set_shader_parameter(&"cast_direction", _dir)
	var lv: Level = Game.main.level if Game.main else null
	_reflect(float(WetFloor.wet_now(lv).get("actor", 0.0)))
	_mat.set_shader_parameter(&"sunlit_ground", lv != null and Art.lights.get("_sun", {}).has(lv.bg_id_now()))
