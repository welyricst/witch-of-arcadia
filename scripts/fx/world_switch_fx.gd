class_name WorldSwitchFx
extends CanvasLayer
## 切换世界时“突然展开”的那一下（美术特效包“世界切换 v1.0”，策划 11/27：放在我们的聚焦后面）。
## 用法：聚焦满了，先 var fx := WorldSwitchFx.capture(origin) 拍下当前画面；然后换世界；再 await fx.play(to_mind)。
## 盖在游戏画面上、界面下面：旧画面从 origin 那里炸开一圈光圈（进阿卡迪亚）或一条条揭开（回现实），露出底下的新世界。

const ENTER_TIME := 0.5
const EXIT_TIME := 0.42
const DIR := "res://art/fx/world_switch/"

var _rect: ColorRect
var _mat: ShaderMaterial
var _orn: Sprite2D
var _origin := Vector2(0.5, 0.5)


## 拍下现在的画面（界面也在里面，0.5 秒以内看不出来）。origin_screen = 光圈从屏幕上哪一点长出来。
static func capture(host: Node, origin_screen: Vector2) -> WorldSwitchFx:
	var fx := WorldSwitchFx.new()
	fx.layer = 9
	host.add_child(fx)
	var img := host.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		img = Image.create(int(Main.VIEW.x), int(Main.VIEW.y), false, Image.FORMAT_RGBA8)
	fx._origin = (origin_screen / Main.VIEW).clamp(Vector2.ZERO, Vector2.ONE)
	fx._rect = ColorRect.new()
	fx._rect.size = Main.VIEW
	fx._rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx._mat = ShaderMaterial.new()
	fx._mat.shader = preload("res://shaders/world_switch.gdshader")
	fx._mat.set_shader_parameter(&"from_tex", ImageTexture.create_from_image(img))
	fx._mat.set_shader_parameter(&"peel_mask", load(DIR + "fx_switch_exit_mask.png"))
	fx._mat.set_shader_parameter(&"origin_uv", fx._origin)
	fx._mat.set_shader_parameter(&"progress", 0.0)
	fx._rect.material = fx._mat
	fx.add_child(fx._rect)
	# 装饰（光圈上的金色花边、星光）：美术画的 10 帧，256×144 一屏，中心对着光圈起点
	fx._orn = Sprite2D.new()
	fx._orn.centered = false
	fx._orn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx._orn.scale = Main.VIEW / Vector2(256, 144)
	fx._orn.visible = false
	fx.add_child(fx._orn)
	return fx


func play(to_mind: bool) -> void:
	var which := "enter" if to_mind else "exit"
	_mat.set_shader_parameter(&"mode", 0 if to_mind else 1)
	var frames: Array[Texture2D] = []
	for i in 10:
		frames.append(load(DIR + "fx_switch_%s_%02d.png" % [which, i]))
	if to_mind:
		_orn.position = ((_origin - Vector2(0.5, 0.5)) * Main.VIEW).round()
	var seconds := ENTER_TIME if to_mind else EXIT_TIME
	var t := 0.0
	while t < seconds:
		var p := t / seconds
		_mat.set_shader_parameter(&"progress", p)
		_orn.visible = p > 0.0
		_orn.texture = frames[mini(9, floori(p * 10.0))]
		await get_tree().process_frame
		t += get_process_delta_time()
	queue_free()
