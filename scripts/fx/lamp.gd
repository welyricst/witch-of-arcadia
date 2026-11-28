class_name Lamp
extends PointLight2D
## 场景里的一盏实体光。位置、颜色、大小来自 data/lights.json（tools/find_lights.py 从美术的光影图层里找出来的）。
## 现实里的灯有一点点不稳；阿卡迪亚的灯纹丝不动（那边的一切都太整齐了）。

static var _tex: GradientTexture2D
static var _px: ImageTexture
static var _flat: GradientTexture2D

var base := 0.5
## 长条灯（灯管）有多长，游戏画面像素；0 = 圆灯。来自 lights.json 的 "w"。
var strip_w := 0.0
var steady := false
## 现在比平常亮多少（1 = 平常；闪的那一下会掉下去）。人身上的明暗（LampTint）跟着它变。
var flicker := 1.0
## lights.json 里这盏灯的那一条。
var info := {}
## 试验·凹凸质感：日光灯偶尔“闪一下”。_dip_in = 离下一次闪还有多久，_dip_left = 这一下还要暗多久。
var _blink := false
var _dip_in := 0.0
var _dip_left := 0.0
var _dip_depth := 0.0
var _again := false
var _t := 0.0
var _deco: Array[CanvasItem] = []


static func make(d: Dictionary, k: float, steady_light: bool) -> Lamp:
	if _tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(0.5, 0.5, 0.5), Color(0.12, 0.12, 0.12), Color.BLACK])
		_tex = GradientTexture2D.new()
		_tex.gradient = g
		_tex.width = 128
		_tex.height = 128
		_tex.fill = GradientTexture2D.FILL_RADIAL
		_tex.fill_from = Vector2(0.5, 0.5)
		_tex.fill_to = Vector2(1.0, 0.5)
	var l := Lamp.new()
	l.texture = _tex
	l.position = Vector2(float(d["x"]), float(d["y"])) * k
	l.texture_scale = float(d["r"]) * 2.4 * k / 64.0
	var c: Array = d["color"]
	l.color = Color(float(c[0]), float(c[1]), float(c[2]))
	l.base = 0.1 + 0.3 * float(d["power"])
	if Art.rich_light:
		l.base *= 4.0
		l.texture_scale *= 2.1
	l.energy = l.base
	l.info = d
	l.strip_w = float(d.get("w", 0.0)) * k
	if l.strip_w > 0.0:
		# 灯管：光斑横向拉宽半根灯管那么多
		var radius := float(d["r"]) * 2.4 * k
		l.scale.x = (radius + l.strip_w * 0.5) / radius
	l.add_to_group(&"lamp")
	l.height = 110.0
	l.steady = steady_light
	l._t = randf() * 20.0
	return l


## 光影加强版：灯具上的一小团光晕（往上加亮的半透明图，跟着灯一起抖）。
func dress() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var halo := Sprite2D.new()
	halo.texture = _tex
	halo.material = add
	halo.scale = Vector2.ONE * 0.26
	# 颜色故意给到 1 以上：画面开了高动态范围，超过 1 的部分会被泛光“晕”开，灯才像真的在发光
	halo.modulate = Color(color.r * 2.0, color.g * 2.0, color.b * 2.0, 0.7)
	halo.z_index = 2
	add_child(halo)
	_deco.append(halo)


## 泛光：灯具上一团亮到过曝的光（颜色给到 1 以上），由引擎的泛光往四周晕开。
## host = 灯具画在哪一层背景上（没有就跟着灯自己）。
## lights.json 里这盏灯可以单独写："ge" 这团光多强（默认 1，暗着的灯写小）、"gs" 圆灯这团光多大（默认 1）。
## 画在前景层的灯本身是虚的（移轴景深），所以只给柔光，不叠清楚的亮带。
func glow_on(host: Node2D) -> void:
	var ge := float(info.get("ge", 1.0))
	var blurry := String(info.get("plane", "mid")) == "fg"
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var halo := Sprite2D.new()
	halo.material = add
	if strip_w > 0.0:
		# 灯管：正好盖住灯管的一条亮带，泛光由引擎从这条带往外晕
		if _px == null:
			var one := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
			one.fill(Color.WHITE)
			_px = ImageTexture.create_from_image(one)
		halo.texture = _px
		halo.scale = Vector2(strip_w, 4.0)
		var core := 0.0 if blurry else 1.45 * ge
		halo.modulate = Color(color.r * core, color.g * core, color.b * core, 1.0)
		var soft := Sprite2D.new()
		soft.texture = _tex
		soft.material = add
		soft.scale = Vector2((strip_w + 70.0) / 128.0, 44.0 / 128.0) / halo.scale
		# 柔光的颜色自己给（不跟着亮带的颜色乘），前景的灯管全靠它
		var soft_k := (1.5 if blurry else 0.32) * ge
		soft.modulate = Color(color.r * soft_k, color.g * soft_k, color.b * soft_k, 1.0)
		soft.self_modulate = Color.WHITE
		_deco.append(soft)
		if host:
			soft.position = position - Vector2(0, host.position.y)
			soft.scale = Vector2((strip_w + 70.0) / 128.0, 44.0 / 128.0)
			soft.z_index = 1
			host.add_child(soft)
		else:
			soft.scale = Vector2((strip_w + 70.0) / 128.0, 44.0 / 128.0)
			soft.z_index = 62
			add_child(soft)
	else:
		# 圆灯：一团光。lights.json 里这盏灯写 "gs" 可以放大缩小这团光（灯具大的写大一点）
		halo.texture = _tex
		halo.scale = Vector2.ONE * 0.42 * float(info.get("gs", 1.0))
		halo.modulate = Color(color.r * 1.5 * ge, color.g * 1.5 * ge, color.b * 1.5 * ge, 0.6)
	_deco.append(halo)
	if host:
		halo.position = position - Vector2(0, host.position.y)
		halo.z_index = 1
		host.add_child(halo)
	else:
		halo.z_index = 62
		add_child(halo)


## 环境光压暗的场景里，由这盏灯把附近照回来。光斑更大、中间不那么尖，墙面按凹凸受光。
## blink = 会不会像日光灯那样偶尔闪一下。
## lights.json 里这盏灯可以单独写："energy" 多亮（默认 1.45）、"spread" 光斑放大几倍（默认 1.3）、
## "h" 灯离墙多远（默认 100，越小凹凸越明显）。
func relief(blink: bool) -> void:
	if _flat == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
		g.colors = PackedColorArray([Color(0.6, 0.6, 0.6), Color(0.42, 0.42, 0.42), Color(0.14, 0.14, 0.14), Color.BLACK])
		_flat = GradientTexture2D.new()
		_flat.gradient = g
		_flat.width = 128
		_flat.height = 128
		_flat.fill = GradientTexture2D.FILL_RADIAL
		_flat.fill_from = Vector2(0.5, 0.5)
		_flat.fill_to = Vector2(1.0, 0.5)
	texture = _flat
	texture_scale *= float(info.get("spread", 1.3))
	height = float(info.get("h", 100.0))
	# 补光（画里没有灯具，只是墙上地上的一片亮）默认弱一些
	base = float(info.get("energy", 0.7 if info.get("fill", false) else 1.45))
	energy = base
	_blink = blink and not steady
	_dip_in = randf_range(1.5, 6.0)


## 光影加强版：这盏灯照背景和家具，并且被人、被家具挡住时投出影子。
func cast_shadows() -> void:
	range_item_cull_mask = 1
	add_to_group(&"lamp_main")
	shadow_enabled = true
	shadow_color = Color(0.0, 0.0, 0.02, 0.62)
	shadow_filter = Light2D.SHADOW_FILTER_PCF13
	shadow_filter_smooth = 5.0
	shadow_item_cull_mask = 1


## 光影加强版：这盏灯只照人（不投影，不然人会被自己的轮廓挡黑）。灯压低一点，侧面来的光更明显。
func light_people() -> void:
	range_item_cull_mask = 2
	height = 46.0
	base *= 1.5
	energy = base


func _process(delta: float) -> void:
	if steady or not is_visible_in_tree():
		return
	_t += delta
	var k := 1.0 + sin(_t * 7.3) * 0.02 + sin(_t * 23.0 + 1.7) * 0.015
	if _blink:
		# 日光灯：隔几秒短促地暗一下，有时紧跟着再闪一下
		if _dip_left > 0.0:
			_dip_left -= delta
			k *= 1.0 - _dip_depth
		else:
			_dip_in -= delta
			if _dip_in <= 0.0:
				_dip_left = randf_range(0.05, 0.12)
				_dip_depth = randf_range(0.22, 0.4)
				_dip_in = 0.09 if _again else randf_range(2.5, 8.0)
				_again = not _again and randf() < 0.35
		for n in _deco:
			n.self_modulate.a = clampf(1.0 + (k - 1.0) * 1.6, 0.0, 1.0)
	else:
		for n in _deco:
			n.self_modulate.a = 0.8 + (k - 1.0) * 6.0
	flicker = k
	energy = base * k
