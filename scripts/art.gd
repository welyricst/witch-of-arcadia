extends Node
## 素材库：按名字造背景、小人、物件、立绘、图标。
## 尺寸、帧数、帧率、原点、地面线直接读 art/sprites.json 和 art/manifest.json（美术素材自带的清单），
## 游戏里的名字对应哪套素材读 data/art_config.json。代码里不写死。

const SPRITE_SHADER := preload("res://shaders/sprite.gdshader")
const BG_SHADER := preload("res://shaders/bg.gdshader")
const PLANE_SHADER := preload("res://shaders/plane.gdshader")
## 小人没有 idle 时，按这个顺序找一个当待机。
const IDLE_FALLBACK := ["idle", "sleepwalk", "sit", "crouch", "speech", "tremble"]

var cfg := {}
## 小人动画清单：art/sprites.json。
var sprites := {}
## 每个文件的尺寸等信息：art/manifest.json，按文件路径索引。
var manifest := {}
## 每张背景里灯在哪：data/lights.json（tools/find_lights.py 生成）。
var lights := {}
var _bg_mat: ShaderMaterial
## 地面线（小人脚底的 y）。
var ground_y := 376.0
## 站在地上的人脚底的 y（比墙脚线靠前，见 art_config.json 的 stand_y）。
var stand_y := 390.0
var _tex := {}
var _mip := {}
var _face := {}
## 剧情里临时换立绘：说话人名字 → 用 pt 里的哪一条（会长在法庭上换成执法者）。
var pt_override := {}
## 人物图鉴头像裁多大一块（小人原图像素）。
const HEAD_SIDE := 26
var _head := {}
## 立绘一律用阿卡迪亚那一版，不管现在算哪个世界（终章：场景只有一版，但人都是阿卡迪亚的样子）。
var pt_mind_always := false


func _ready() -> void:
	cfg = _load_json("res://data/art_config.json")
	sprites = _load_json("res://art/sprites.json")
	sprites.merge(cfg.get("sprites", {}), true)
	ground_y = float(cfg.get("ground_y", ground_y))
	stand_y = float(cfg.get("stand_y", ground_y))
	if FileAccess.file_exists("res://data/lights.json"):
		lights = _load_json("res://data/lights.json")
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = BG_SHADER
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/manifest.json"))
	assert(list is Array, "art/manifest.json 读不出来")
	for m: Dictionary in list:
		manifest[m["file"]] = m


func _load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(parsed is Dictionary, path + " 读不出来")
	return parsed


## art/ 下的一张图；没有就返回 null 并警告一次。
func tex(file: String) -> Texture2D:
	if file == "":
		return null
	if not _tex.has(file):
		var path := "res://art/" + file
		_tex[file] = load(path) if ResourceLoader.exists(path) else null
		if _tex[file] == null:
			push_warning("找不到素材：" + path)
	return _tex[file]


## 这张背景有多亮（0~1）；没量过的当作够亮。
func brightness(id: String) -> float:
	return float(lights.get("_brightness", {}).get(id, 1.0))


## 背景用的材质（带法线）。从背景上抠下来的前景遮罩也要用它，不然受光和背景对不上。
func bg_material() -> ShaderMaterial:
	return _bg_mat


func new_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SPRITE_SHADER
	return m


## 光影加强版（试验中）：四周压暗、灯更亮更饱满；小人带凹凸图，走过灯下身上的受光面会变；
## 灯被人和家具挡住时实时投影子。
## 现在只有启动时带了环境变量 RICH_LIGHT=1 才打开，用来截对比图。
var rich_light := OS.get_environment("RICH_LIGHT") == "1"
## 实时光影：环境光压暗、由灯把附近照亮（墙面按凹凸受光）、灯的泛光、湿地面倒影、人经过灯的明暗。
## 每个场景要什么、要多少，一个场景一份设定，写在 tools/lights_manual.json 的 "_fx" 里（说明也在那儿）；
## 没写设定的场景保持原样。默认开；启动时带环境变量 FX=none 整个关掉（对比用）。
var fx_on := OS.get_environment("FX") != "none"


## 这张背景的光影设定；没写、或者整个关掉了，就是空的。
func fx_of(id: String) -> Dictionary:
	return lights.get("_fx", {}).get(id, {}) if fx_on else {}


func _enter_tree() -> void:
	if rich_light:
		# 截图工具靠这一项判断要不要把颜色换算回来
		ProjectSettings.set_setting("rendering/viewport/hdr_2d", true)

## 前景层比背景高多少层：背景在 -100，主角在 10，这样前景落在 20（人物前面，名字和提示图标后面）。
const FG_Z := 120

## 背景：art/bg/bg_<名字>_back.png。贴图里的地面线对到 ground_y，不够宽就接着铺。
## lit = 要不要按这张背景的光影设定来（场景自己的背景要；被别处借去当布景、当投影的不要，
## 那边没有压暗环境光，带着灯反而会变得更亮）。
func make_bg(id: String, width: float, steady := false, lit := true) -> Node2D:
	# 英文版：有英文招牌的那套图（bg_<名字>_en_*.png，接待处、电力室）就用它；灯、光影档案还按原名查
	var src := id
	if TranslationServer.get_locale().begins_with("en") and ResourceLoader.exists("res://art/bg/bg_%s_en_back.png" % id):
		src = id + "_en"
	var file := "bg/bg_%s_back.png" % src
	var root := Node2D.new()
	root.name = "Bg_" + id
	var t := tex(file)
	if t == null:
		return root
	var info: Dictionary = manifest.get("bg/bg_%s_back.png" % id, {})
	var y := ground_y - float(info.get("ground_y", ground_y))
	# 特别暗的背景（亮度 0.26 以下）把暗部稍微提亮一点点，越暗提得越多
	var mat := _bg_mat
	var lift := 1.0 + clampf((0.26 - brightness(id)) / 0.1, 0.0, 1.0) * 0.12
	if lift > 1.01:
		mat = _bg_mat.duplicate()
		mat.set_shader_parameter(&"lift", lift)
	var prof := fx_of(id) if lit else {}
	if prof.has("ambient"):
		# 由灯来照亮的场景：墙面的凹凸要更明显
		mat = mat.duplicate()
		mat.set_shader_parameter(&"bump", float(prof.get("bump", 4.5)))
	if ResourceLoader.exists("res://art/bg/bg_%s_mid.png" % src):
		# 露天有太阳的场景，远景（天、远处的房子）也在太阳底下，一起受光；室内的灯照不到窗外
		_add_planes(root, src, y, mat, prof.has("ambient") and not prof.has("sun"))
	else:
		# 没分层的背景（回忆画框、标题）：就一张图
		var x := 0.0
		while x < width - 0.5:
			var sp := Sprite2D.new()
			sp.texture = t
			sp.centered = false
			sp.position = Vector2(x, y)
			sp.material = mat
			root.add_child(sp)
			x += t.get_width()
	# 灯：在画里灯的位置放实体光。steady = 阿卡迪亚的背景，灯不抖。
	var k := t.get_height() / 432.0
	for d: Dictionary in lights.get(id, []):
		var lamp := Lamp.make(d, k, steady)
		lamp.position.y += y
		root.add_child(lamp)
		if prof.has("ambient"):
			lamp.relief(bool(prof.get("blink", false)))
		# 泛光：灯具本身亮到过曝，由引擎的泛光往四周晕开（补光没有灯具；个别灯写 "glow": false 不要）
		if prof.has("ambient") and not d.get("fill", false) and d.get("glow", true):
			# 灯具画在哪一层（lights.json 里的 plane，不写就是中景），光晕就挂在哪一层上，跟着那一层的视差走
			lamp.glow_on(root.get_node_or_null("Planes/" + String(d.get("plane", "mid"))) as Node2D)
		if rich_light:
			if not d.get("fill", false):
				lamp.dress()
			lamp.cast_shadows()
			var twin := Lamp.make(d, k, steady)
			twin.position.y += y
			twin.light_people()
			root.add_child(twin)
	# 从窗户洒进来的光（光影设定里的 "beams"，见 scripts/fx/light_beams.gd）
	if prof.has("beams"):
		var lb := LightBeams.new()
		lb.tint_people = bool(prof.get("beam_tint", false))
		lb.setup(prof["beams"], y)
		root.add_child(lb)
	# 太阳（露天场景，光影设定里的 "sun"）：一盏平行光，整个场景一起照，墙面石头按凹凸受光。
	# angle = 光往哪边照（度；0 是正右，90 是正下）；h = 太阳多“正对”画面（0 贴着画面擦过去、凹凸最明显，1 正对、最平）
	if prof.has("sun"):
		var s: Dictionary = prof["sun"]
		var sun := DirectionalLight2D.new()
		var sc: Array = s.get("color", [1.0, 0.95, 0.85])
		sun.color = Color(float(sc[0]), float(sc[1]), float(sc[2]))
		sun.energy = float(s.get("energy", 0.4))
		sun.height = float(s.get("h", 0.5))
		sun.rotation_degrees = float(s.get("angle", 60.0)) - 90.0
		sun.range_item_cull_mask = 1
		root.add_child(sun)
	# 光影加强版：家具的遮光轮廓（桌面这类会挡住灯光的东西），lights.json 的 _occluders 里按背景名写矩形 [x0, y0, x1, y1]
	if rich_light:
		for r: Array in lights.get("_occluders", {}).get(id, []):
			var oc := LightOccluder2D.new()
			var poly := OccluderPolygon2D.new()
			poly.polygon = PackedVector2Array([Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])])
			oc.occluder = poly
			oc.position.y = y
			root.add_child(oc)
	return root


## 分层的背景：远景 / 中远景 / 中景 / 前景各一张（tools/import_scenes_v4.py 出的图）。
## 远景和前景是虚的（移轴景深），中景是清楚的；各层滚动速度不同（视差，见 BgPlanes）。
## 中景比远景高 60 层（落在 -40）：校园一角的无人机（-50）夹在远景和中景之间飞。
## 背景各层跟着镜头走的速度（中景和人物是 1.0）：远的慢、近的快，差得越多视差越明显。
## 策划 11/28 看了对比视频定的这一档（原来是 0.9 / 0.95 / 1.05，试玩反馈说门外的景和前景长椅动得太少）。
var plane_rates := {"far": 0.75, "midfar": 0.87, "fg": 1.15}


## 一层背景画着东西的那一段的中心 x（只画了一小块的层，比如石板街拱门外那栋楼）；整幅画满的返回 NAN。
var _focus := {}


func _focus_x(path: String, t: Texture2D) -> float:
	if not _focus.has(path):
		var used := t.get_image().get_used_rect()
		_focus[path] = NAN if used.size.x >= t.get_width() * 0.75 else used.get_center().x
	return _focus[path]


func _add_planes(root: Node2D, id: String, y: float, mid_mat: ShaderMaterial, lamp_lit := false) -> void:
	var planes := BgPlanes.new()
	planes.name = "Planes"
	root.add_child(planes)
	var has_midfar := ResourceLoader.exists("res://art/bg/bg_%s_midfar.png" % id)
	for layer: Array in [
			["far", 0.75, Vector2(8.5, 11.5) if has_midfar else Vector2(6.5, 11.5), 0],
			["midfar", 0.87, Vector2(3.2, 5.0), 1],
			["mid", 1.0, Vector2.ZERO, 60],
			["fg", 1.15, Vector2(1.6, 9.0), FG_Z]]:
		var path := "res://art/bg/bg_%s_%s.png" % [id, layer[0]]
		if not ResourceLoader.exists(path):
			continue
		var sp := Sprite2D.new()
		sp.name = layer[0]
		sp.texture = load(path)
		sp.centered = false
		sp.position = Vector2(0, y)
		sp.z_index = layer[3]
		if layer[0] == "mid":
			sp.material = mid_mat
			planes.world_w = sp.texture.get_width()
		else:
			var m := ShaderMaterial.new()
			m.shader = PLANE_SHADER
			m.set_shader_parameter(&"sigma", layer[2])
			m.set_shader_parameter(&"edge_x", sp.texture.get_width() <= 768)
			sp.material = m
			if lamp_lit and layer[0] != "fg":
				# 窗外的远景不吃室内的灯
				sp.light_mask = 0
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		planes.add_child(sp)
		planes.add_plane(sp, plane_rates.get(layer[0], layer[1]), layer[0] == "midfar", _focus_x(path, sp.texture) if layer[0] == "midfar" else NAN)


## 小人在某个世界里的样子；这个世界里没有它的素材就返回 null。
func make_char(id: String, world: StringName) -> CharSprite:
	var custom: Dictionary = cfg.get("ch", {}).get(id, {})
	var prefix: String
	if custom.is_empty():
		prefix = "ch_%s_%s" % [id, world]
	elif custom.has(String(world)):
		prefix = custom[String(world)]
	else:
		return null
	var anims := {}
	for key: String in sprites:
		if key.begins_with(prefix + "_"):
			var anim := key.substr(prefix.length() + 1)
			if not anim.contains("_"):
				anims[anim] = sprites[key]
	if anims.is_empty():
		return null
	var sp := CharSprite.new()
	# 新交付的小人自己带放大倍数；旧占位小人用统一的 ch_scale。
	var s := float((anims.values()[0] as Dictionary).get("scale", cfg.get("ch_scale", 1.0)))
	sp.scale = Vector2(s, s)
	sp.setup(anims, cfg.get("static_anims", []))
	if rich_light:
		# 小人只吃“照人的那一组灯”（第 2 层），自己的轮廓去挡“照背景的那一组灯”
		sp.light_mask = 2
		var oc := LightOccluder2D.new()
		var poly := OccluderPolygon2D.new()
		# 身体的大致轮廓（原图像素，脚底中点是原点）：一个上窄下宽的柱子
		poly.polygon = PackedVector2Array([Vector2(-6, -40), Vector2(6, -40), Vector2(9, -24), Vector2(8, -1), Vector2(-8, -1), Vector2(-9, -24)])
		oc.occluder = poly
		oc.occluder_light_mask = 1
		sp.add_child(oc)
	return sp


## 脚下的影子：美术交付的着色器，贴地的一小团暗影加一条往背光方向拖的投影（见 ActorShadow）。
func make_shadow(_width := 44.0) -> ActorShadow:
	return ActorShadow.new()


## 物件：art/ob/ob_<名字>.png，原点在底边中点。
func make_ob(id: String) -> Sprite2D:
	var t := tex("ob/ob_%s.png" % id)
	if t == null:
		return null
	var sp := Sprite2D.new()
	sp.texture = t
	sp.centered = false
	sp.offset = Vector2(-t.get_width() * 0.5, -t.get_height())
	sp.material = new_material()
	return sp


## 小头像（耳机通讯条、对话框里的耳机台词用）：从立绘上把脸那一块真的裁成一张方图。没有立绘返回 null。
func face(who: String, mood := "") -> Texture2D:
	var pt := portrait(who, mood)
	if pt.is_empty():
		return null
	var key := "%s|%s|%s" % [who, mood, (pt["tex"] as Texture2D).resource_path]
	if not _face.has(key):
		var img: Image = (pt["tex"] as Texture2D).get_image()
		var r: Rect2 = pt["face"]
		var crop := img.get_region(Rect2i(r).intersection(Rect2i(0, 0, img.get_width(), img.get_height())))
		_face[key] = ImageTexture.create_from_image(crop)
	return _face[key]


## 人物图鉴的头像：从这个人的小人待机图上把头那一块裁成一张方图。没有小人返回 null。
func head(person_id: String) -> Texture2D:
	var who := person_id.trim_prefix("person_")
	if _head.has(who):
		return _head[who]
	var out: Texture2D = null
	var e: Dictionary = cfg.get("ch", {}).get(who, {})
	var sp: Dictionary = sprites.get(String(e.get("real", e.get("mind", ""))) + "_idle", {})
	var src: Texture2D = tex(sp["file"]) if sp.has("file") else null
	if src:
		var img := src.get_image()
		if img.is_compressed():
			img.decompress()
		var frame := img.get_region(Rect2i(0, 0, int(sp["frame_w"]), int(sp["frame_h"])))
		var used := frame.get_used_rect()
		if used.size.x > 0:
			# 头在最上面；横向对着头那几行的中间（披风、手里的东西不算）
			var band := frame.get_region(Rect2i(0, used.position.y + 3, frame.get_width(), 12)).get_used_rect()
			var cx := band.position.x + band.size.x / 2 if band.size.x > 0 else used.position.x + used.size.x / 2
			var side := HEAD_SIDE
			var x := clampi(cx - side / 2, 0, frame.get_width() - side)
			var y := clampi(used.position.y - 1, 0, frame.get_height() - side)
			# 戴高帽子的（魔女）从最上面裁只裁得到帽子：在 art_config.json 的 head_at 里单独写裁哪一块
			var at: Array = cfg.get("head_at", {}).get(who, [])
			if at.size() == 2:
				x = clampi(int(at[0]), 0, frame.get_width() - side)
				y = clampi(int(at[1]), 0, frame.get_height() - side)
			out = ImageTexture.create_from_image(frame.get_region(Rect2i(x, y, side, side)))
	_head[who] = out
	return out


## 立绘：{tex, face, height}；没有立绘返回空字典（对话框只显示名字）。
## mood 是表情（neutral / serious / angry……），空着用配置里的默认表情。
## 文案表里写的表情（平常 / 认真 / 动摇……）对应哪个文件后缀；没写或者认不出来返回 ""（用平常的）。
func mood_file(mood: String) -> String:
	return String(cfg.get("moods", {}).get(mood.strip_edges(), ""))


func portrait(who: String, mood := "") -> Dictionary:
	var e: Dictionary = cfg.get("pt", {}).get(pt_override.get(who, who), {})
	if e.is_empty():
		return {}
	var base: String = e["base"]
	if (Game.world == Game.MIND or pt_mind_always) and e.has("base_mind"):
		base = e["base_mind"]
	var file := "pt/%s_%s.png" % [base, mood if mood != "" else e["mood"]]
	if not ResourceLoader.exists("res://art/" + file):
		file = "pt/%s_%s.png" % [base, e["mood"]]
	# 像素立绘：原样用，不做平滑。
	var t := tex(file)
	if t == null:
		return {}
	var f: Array = e.get("face", cfg.get("pt_face", [0, 0, t.get_width(), t.get_width()]))
	# 向左加宽过的立绘（补长发，11/29）：左边多出 pad 个像素，裁头像的框跟着右移，对话框把图往左挪同样多
	var pad := float(cfg.get("pt_pad_left", {}).get(file.get_file().get_basename(), 0))
	return {"tex": t, "face": Rect2(f[0] + pad, f[1], f[2], f[3]), "height": float(cfg.get("pt_height", 320)), "pad": pad}


## 高清立绘缩小显示，要带 mipmap 才不会有锯齿。
func _mipmapped(file: String) -> Texture2D:
	if _mip.has(file):
		return _mip[file]
	var t := tex(file)
	if t != null:
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		t = ImageTexture.create_from_image(img)
	_mip[file] = t
	return t


## 说话人的打字音（audio/sfx/ 里的名字，可以有几条）。没有就是空的。
## 每个人都有：名字完全对上的用它的；名字里带着某个人的（“幻影艾琳”“碎片三（阿斯塔）”）用那个人的；
## 其余的人和旁白用通用的打字音。
func voice(who: String) -> Array:
	var table: Dictionary = cfg.get("voice", {})
	if table.has(who):
		return table[who]
	if who != "":
		for key: String in table:
			if who.contains(key):
				return table[key]
	return cfg.get("voice_default", ["type"])


## 收集物图标；没有就是 null（界面上画一张通用的纸）。
func icon(item_id: String, locked := false) -> Texture2D:
	var base: String = cfg.get("it", {}).get(item_id, "")
	if locked:
		base = cfg.get("it_locked", {}).get(item_id, base)
	return tex("it/%s.png" % base) if base != "" else null


## 背景音乐：{real: 流, mind: 流或 null, loop}。
func bgm(id: String) -> Dictionary:
	var e: Dictionary = cfg.get("bgm", {}).get(id, {})
	var out := {"loop": bool(e.get("loop", true))}
	for w in ["real", "mind"]:
		var p := "res://audio/" + String(e.get(w, ""))
		out[w] = load(p) if e.has(w) and ResourceLoader.exists(p) else null
	return out
