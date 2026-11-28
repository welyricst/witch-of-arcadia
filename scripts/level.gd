class_name Level
extends Node2D
## 一个场景。挂现实和黄金乡两套背景，切换世界时一起换；里面的人和物件是 Entity 节点。
## 每个场景自己的剧情写在继承它的脚本里（interact / enter / world_switched）。

## 场景宽度，768 的倍数。
@export var width := 768
## 现实版背景：art/bg/bg_<名字>_back.png 里的名字。
@export var bg_real := ""
## 黄金乡版背景。空着 = 这个场景只有现实版，切换键在这里没反应。
@export var bg_mind := ""
## 整个场景的环境色（程序压暗用，比如没开灯）。白色 = 不压。
@export var ambient_real := Color.WHITE
@export var ambient_mind := Color.WHITE
## 小人身上压的一层场景色调。白色 = 不压。
@export var char_tint_real := Color.WHITE
@export var char_tint_mind := Color.WHITE
## 脚底线：主角和小人的脚踩在画面的哪个 y 上。0 = 用素材规格里的地面线（376）。
## 规格线画在墙根，人站上去像贴着墙；按每张背景的透视往下挪到地板中间。
@export var feet_y := 0.0
## 场景最左 / 最右通向哪：写成 “场景名:出生点”，空着 = 这一头没有路。那一头会出现“前往某地”的交互点。
@export var exit_left := ""
@export var exit_right := ""
## 出口的交互点放在哪个 x（0 = 贴着场景那一头）。楼梯口这类地方用：交互点在楼梯上，再往后走不过去。
@export var exit_left_x := 0.0
@export var exit_right_x := 0.0
## 这一头堵死：主角最远只能走到这个 x（0 = 不堵）。
@export var wall_left := 0.0
@export var wall_right := 0.0
## 背景音乐（art_config.json 的 bgm 里的名字）。
@export var bgm := ""
## 环境音：audio/sfx/ 里循环音效的名字，进场景就循环播，离开场景就停。
## 走 Music 总线，所以切换世界时会和音乐一起被压闷、切断。
@export var ambience: Array[String] = []
## 每条环境音的音量（dB），和上面一一对应；少写的按 0。
@export var ambience_db: Array[float] = []
## 地面是什么材质，决定脚步声：stone（石板、水泥、地砖）/ wood（木地板）/ carpet（地毯）/ grass（草地）。
@export var ground := "stone"
## 阿卡迪亚那一版地面不一样的话写在这里；空着 = 和现实一样。
@export var ground_mind := ""
## 地上有积水（屋外下雨的场景自动算有）：脚步带水声，人在地上有倒影。
@export var wet := false
## 人物整体再乘多少。法庭的背景是原生图放大 2 倍（别的场景 3 倍），人物要跟着小一档，写 0.667。
@export var char_factor := 1.0
## 这个场景在下雨（屋外的场景勾上）：画面上有斜着落的雨丝。雨声在 ambience 里配。
@export var rain := false
## 第一次进来时砸出来的大字（翻译 key）。空着 = 没有。
@export var title_key := ""

## “前往某地”的交互点离场景两头多远。
const EXIT_INSET := 36.0

## 这个场景里显不显示人物头顶的名字（法庭不显示）。
var show_names := true
var _name_h := 0.0
var _name_h_frame := -1

var hero: Hero
var _bg := {}
var _bg_id := {}
var _leaving := false
var _ambient: CanvasModulate


func _ready() -> void:
	_add_exit_points()
	for w: StringName in [Game.REAL, Game.MIND]:
		var id := bg_real if w == Game.REAL else bg_mind
		if id != "":
			var node := Art.make_bg(id, width, w == Game.MIND)
			node.z_index = -100
			add_child(node)
			move_child(node, 0)
			_bg[w] = node
			_bg_id[w] = id
	_ambient = CanvasModulate.new()
	add_child(_ambient)
	# 人走过画里的阳光时身上跟着亮、暗（哪些场景有，见 scripts/fx/ground_shade.gd）
	var shade := GroundShade.new()
	shade.level = self
	add_child(shade)
	if Art.fx_on:
		# 人经过灯的明暗、湿地面倒影：哪些背景有、要多少，看那张背景的光影设定（Art.fx_of）
		var lamp_tint := LampTint.new()
		lamp_tint.level = self
		add_child(lamp_tint)
		var wet_fx := WetFloor.new()
		wet_fx.level = self
		add_child(wet_fx)
	if rain:
		_add_rain()
	_start_ambience()
	for e in entities():
		if e.kind == "ch":
			e.position.y = (floor_y() if e.stands() else wall_y()) - e.depth
			e.scale = Vector2.ONE * char_factor * e.depth_scale
			e.set_reflect(old_mirror())


func _start_ambience() -> void:
	for i in ambience.size():
		var s := Sfx.stream(ambience[i])
		if s == null:
			continue
		# 必须复制一份再设循环：Sfx 里的声音是公用的，直接改会让别处“只放一次”的同一条声音永远停不下来
		# （2026-11-24 的“一直有底噪”就是这么来的）。
		s = s.duplicate()
		if s is AudioStreamOggVorbis:
			s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = &"Music"
		p.volume_db = ambience_db[i] if i < ambience_db.size() else 0.0
		add_child(p)
		p.play()


## 雨丝：细长的半透明短线，斜着从上往下落，铺满整个场景的宽度。
func _add_rain() -> void:
	var img := Image.create(1, 9, false, Image.FORMAT_RGBA8)
	for y in 9:
		img.set_pixel(0, y, Color(1, 1, 1, 0.25 + 0.75 * y / 8.0))
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.amount = int(110 * width / 768.0)
	p.lifetime = 0.75
	p.preprocess = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.5 + 80.0, 4.0)
	p.position = Vector2(width * 0.5 + 60.0, -20.0)
	p.direction = Vector2(-0.22, 1.0)
	p.spread = 1.5
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 560.0
	p.initial_velocity_max = 680.0
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.4
	p.color = Color(0.74, 0.82, 0.95, 0.3)
	p.z_index = 30
	add_child(p)


## 场景两头的出口不是“走到头自动换场景”，而是一个交互点：走过去显示“前往某地”，按交互键才走。
func _add_exit_points() -> void:
	for side: String in ["left", "right"]:
		var dest := exit_left if side == "left" else exit_right
		if dest == "":
			continue
		var e := Entity.new()
		e.name = "Exit" + side.capitalize()
		e.id = "exit_" + side
		e.kind = "ob"
		e.prompt = "ui.go_to"
		e.prompt_arg = "place." + dest.split(":")[0]
		e.reach = 46.0
		e.marker_height = 96.0
		var x := EXIT_INSET if side == "left" else width - EXIT_INSET
		if side == "left" and exit_left_x > 0.0:
			x = exit_left_x
		elif side == "right" and exit_right_x > 0.0:
			x = exit_right_x
		e.position = Vector2(x, floor_y())
		add_child(e)


## 现在脚下是什么材质。
func ground_now() -> String:
	return ground_mind if Game.world == Game.MIND and ground_mind != "" else ground


func is_wet() -> bool:
	return wet or rain


## 要不要用老办法给人贴倒影（把小人倒过来贴在脚下）：积水的场景才要；
## 已经有湿地面设定的背景不要（那边人的倒影由投影着色器管，再贴一份就重了）。
func old_mirror() -> bool:
	return is_wet() and WetFloor.wet_now(self).is_empty()


## 站在地上的人脚底的 y：比墙脚线靠前一点，人不站在墙和地的交界线上。
func floor_y() -> float:
	return feet_y if feet_y > 0.0 else Art.stand_y


## 墙脚线的 y：坐着的、站在桌子后面的、贴墙放的东西在这条线上。
func wall_y() -> float:
	return feet_y - (Art.stand_y - Art.ground_y) if feet_y > 0.0 else Art.ground_y


func has_mind() -> bool:
	return bg_mind != ""


## 这个场景现在是不是在等玩家按住切换键（不是真的换世界，是场景自己的演出；左下角的切换图标据此亮起）。
func switch_ready() -> bool:
	return false


## 现在显示的是哪张背景。
func bg_id_now() -> String:
	return _bg_id.get(Game.world, "")


## 换掉某个世界的背景（开灯以后、天晴以后）。
func set_bg(w: StringName, bg_id: String) -> void:
	if _bg.has(w):
		_bg[w].queue_free()
	var node := Art.make_bg(bg_id, width, w == Game.MIND)
	node.z_index = -100
	add_child(node)
	move_child(node, 0)
	node.visible = w == Game.world
	_bg[w] = node
	_bg_id[w] = bg_id
	_update_glow()
	# 换了背景（比如合闸开灯），环境光要跟着重算
	if w == Game.world:
		_apply_ambient(w)


## 第一次到一个大地方时砸出大字，只砸一次。
func title_once(key: String) -> void:
	if not Game.flag("title." + key):
		Game.set_flag("title." + key)
		await Game.main.slam_title(key)


## 这个场景里所有的人和物件。
func entities() -> Array[Entity]:
	var out: Array[Entity] = []
	for n in find_children("*", "Node2D", true, false):
		if n is Entity:
			out.append(n)
	return out


## 头顶名字的高度：同一个场景里所有人用同一个高度（按现在在场的人里最高的那个算）。
func name_height() -> float:
	var f := Engine.get_process_frames()
	if f != _name_h_frame:
		_name_h_frame = f
		_name_h = 0.0
		for e in entities():
			if e.has_name() and e.visible:
				_name_h = maxf(_name_h, e.head_height())
	return _name_h


func entity(id: String) -> Entity:
	for e in entities():
		if e.id == id:
			return e
	return null


## 出生点：Spawns 下面叫这个名字的 Marker2D；没有的话 left / right 就是场景两头。
func spawn_point(spawn: String) -> Vector2:
	var m := get_node_or_null("Spawns/" + spawn) as Node2D
	var x := 96.0
	if m:
		x = m.position.x
	elif spawn == "right":
		x = width - 44.0
	elif spawn == "left":
		x = 44.0
	# 没有对应的出生点时用的是默认位置，可能落在堵死的那一段里（比如楼梯口往里）：拉回能走的范围
	if m == null and (wall_left > 0.0 or wall_right > 0.0):
		x = clampf(x, left_limit() + 24.0 if wall_left > 0.0 else x, right_limit() - 24.0 if wall_right > 0.0 else x)
	return Vector2(x, floor_y())


## 去另一个场景。dest 写成 “场景名:出生点”。
## 主角最左 / 最右能走到哪。
func left_limit() -> float:
	if wall_left > 0.0:
		return wall_left
	return exit_left_x - 12.0 if exit_left_x > 0.0 else Hero.MARGIN


func right_limit() -> float:
	if wall_right > 0.0:
		return wall_right
	return exit_right_x + 12.0 if exit_right_x > 0.0 else width - Hero.MARGIN


## door = 这是一扇门（响一声开门）；走到场景尽头、拱门、楼梯这些传 false。
func go(dest: String, door := true) -> void:
	if door:
		Game.sfx("door_wood_open", -6.0)
	var parts := dest.split(":")
	Game.main.change_level("res://scenes/levels/%s.tscn" % parts[0], parts[1] if parts.size() > 1 else "start")


## 主角走到了场景的一头。
func try_exit(side: String) -> void:
	var dest := exit_left if side == "left" else exit_right
	if dest == "" or _leaving:
		return
	_leaving = true
	if await allow_exit(side):
		go(dest, false)
	else:
		_leaving = false


## 背景越暗，主角身上的淡光越亮（亮度 0.3 以上不亮，0.18 以下最亮）。
func _update_glow(w: StringName = Game.world) -> void:
	if hero == null:
		return
	# 没有灯的室内（光影设定里写了 "glow"）：环境压暗，主角身上带一点微光，写的数就是这点光多亮
	var prof := Art.fx_of(_bg_id.get(w, ""))
	if prof.has("glow"):
		hero.set_glow(1.0, float(prof["glow"]))
		return
	var b := Art.brightness(_bg_id.get(w, ""))
	hero.set_glow((0.3 - b) / 0.12)


## 这张背景的光影设定里环境光压到多少（没有设定就是不压）。
func ambient_fx(w: StringName = Game.world) -> Color:
	var a: Array = Art.fx_of(_bg_id.get(w, "")).get("ambient", [])
	return Color(float(a[0]), float(a[1]), float(a[2])) if a.size() == 3 else Color.WHITE


## 环境色。由灯来照亮的场景（光影设定里写了 ambient）：环境光压暗，亮由灯给；
## 这种场景里照场景的灯不直接照人（按明暗算的凹凸会把脸照花），人身上的明暗归 LampTint 管。
## 现在的环境色（整个场景乘上去的那层颜色）。
func ambient_color() -> Color:
	return _ambient.color if _ambient else Color.WHITE


func _apply_ambient(w: StringName) -> void:
	_ambient.color = (ambient_real if w == Game.REAL else ambient_mind) * ambient_fx(w)
	# 泛光要画面开高动态范围（灯可以亮到“过曝”）。它会让别的东西的颜色也有一点变化，
	# 所以只在“由灯来照亮”的场景里开（两个世界里有一个是就开，免得切换世界时画面跳一下）；
	# 别的场景（没设定的、只有湿地面倒影的）和以前一模一样。截图工具靠项目设置里这一项判断要不要把颜色换算回来。
	if not Art.rich_light:
		var hdr := false
		for k: StringName in _bg_id:
			if Art.fx_of(_bg_id[k]).has("ambient"):
				hdr = true
		get_viewport().use_hdr_2d = hdr
		ProjectSettings.set_setting("rendering/viewport/hdr_2d", hdr)
	var mask := 2 if Art.fx_of(_bg_id.get(w, "")).has("ambient") else 1
	var who: Array[Node] = []
	who.assign(entities())
	if hero:
		who.append(hero)
	for n in who:
		for c in n.get_children():
			if c is CharSprite:
				(c as CharSprite).light_mask = mask


## 把场景换成某个世界的样子（背景、环境色、所有人和物件）。
func apply_world(w: StringName) -> void:
	for k: StringName in _bg:
		_bg[k].visible = k == w
	_apply_ambient(w)
	# 光影加强版：有灯的场景把四周压暗一点，灯下才显得亮
	if Art.rich_light and not (Art.lights.get(_bg_id.get(w, ""), []) as Array).is_empty():
		_ambient.color = _ambient.color * Color(0.38, 0.4, 0.5)
		# 后期照《换乘》的配方：暗部偏冷、四角压暗、加一点颗粒
		Game.main.rich_post()
	var tint := char_tint_real if w == Game.REAL else char_tint_mind
	for e in entities():
		e.apply_world(w, tint)
	if hero:
		hero.apply_world(w, tint)
	_update_glow(w)


# ---------------------------------------------------------------- 各场景自己改写的

## 进这个场景时要不要先黑着不亮（开场要先出日期卡）。返回 true 的话，enter 里要自己调 Game.main.fade_in()。
func keep_black(_spawn: String) -> bool:
	return false


## 进场（黑场淡入之后）。
func enter(_spawn: String) -> void:
	pass


## 主角对着某个人或物件按了交互键。门（Entity 的 door_to 不为空）默认直接进。
func interact(e: Entity) -> void:
	if e.door_to != "":
		go(e.door_to)


## 能不能从这一头走出去（可以在这里播一句“好像还漏了什么东西”再返回 false）。
func allow_exit(_side: String) -> bool:
	return true


## 刚切换完世界。
func world_switched() -> void:
	pass


## 现在能不能切换（比如第六段只有在广播设备前才行）。
func can_switch() -> bool:
	return true
