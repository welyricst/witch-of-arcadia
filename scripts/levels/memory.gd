extends Level
## 第七段·她的内心（阿卡迪亚的底层碎片）。
## 一进来先放四段回忆：
##   前三段是三幕“小戏”：几个小人站在一个场景里，自己走位、做动作，台词用平常的对话框一句句出；一幕演完黑一下，换下一幕。
##   （2026-11-24 改的：原来是三张 CG 全屏放、字叠在画上。）
##   第四段没有画：黑屏，中间是她的白色剪影，四周是越来越密的低语；无数文字一条条拍在整个画面上，
##   但只有落在剪影里的部分看得见——这些别人的记忆把她填满，重新拼成了“魔女”。填满以后整个画面碎掉。
## 碎掉以后是实验室——也只是一块大一点的碎片：只剩较完整的一角，边缘是断口和裂纹，外面是虚空，边上还在一点点崩落。
## 会长讲完来龙去脉（s7_11–12），走到窗边（s7_13），和她谈（s7_14–24），最后再碰她一下（s7_25）就是结局。

## 前三幕。小人是 2026-11-26 交的回忆专用那几套（教授、学生时期和研究员时期的她、当年的阿斯塔）；
## 场景是 11/27 场景终版包里的回忆专用三张（午后共鸣实验室、雨夜科研控制室、阴天决裂实验室）。这张表：
##   bg = 用哪张背景；tint = 盖在整个画面上的一层颜色（暖 / 深夜 / 发冷），用来把三幕区分开；
##   cast = 这一幕有谁：名字 → [小人素材, 站在哪（x）, 朝向（1 右 / -1 左）, 脚比地面线低多少（不写是 0）,
##          站在桌子后面的话台面以下切掉多少（不写是 0）]；ids = 这一幕的台词；
##   front = 盖在人前面的那一层（桌子和桌上的东西，从背景里抠出来的，art/fx/memory/<名字>.png），人就站在桌子后面；
##   look = 镜头一开始对着哪（场景里的 x）；floor = 地面线落在画面多高（不写用 STAGE_FLOOR_Y；第三幕人站得低，镜头要抬高些）。
const ACTS := [
	{
		# 午后的实验室：浑天仪那张小桌在 300~450
		"bg": "mem_lab_afternoon", "tint": Color(1.0, 0.72, 0.38, 0.08),
		"cast": {"prof": ["samuel", 425.0, -1], "laplace": ["laplace_student", 330.0, 1], "asta": ["asta_past", 244.0, 1]},
		"look": 340.0,
		"ids": ["s7_02", "s7_03"],
	},
	{
		# 雨夜的控制室：示波器和按钮在 300~470，她站在控制台前
		"bg": "mem_control_night", "tint": Color(0.04, 0.06, 0.2, 0.25),
		# 贴着控制台右端站。（这几张回忆背景的桌子按小人比例偏高，台面在小人眼睛的高度：站桌后会被挡住脸，只能站在桌前）
		"cast": {"laplace": ["laplace_researcher", 478.0, -1]},
		"look": 380.0,
		"ids": ["s7_04", "s7_05"],
	},
	{
		# 阴天的实验室：两人隔着放蜡封信函的那张桌子（300~465），阿斯塔在左边拍公函
		"bg": "mem_lab_split", "tint": Color(0.3, 0.45, 0.8, 0.08),
		# 两人贴着桌子一左一右站在桌前，信函露在中间
		"cast": {"asta": ["asta_past", 318.0, 1], "laplace": ["laplace_researcher", 452.0, -1]},
		"look": 400.0,
		"ids": ["s7_06", "s7_07", "s7_08", "s7_09"],
	},
]
## 三幕小戏的取景：镜头推近这么多倍；地面线落在画面的这个高度（对话框上沿再往上一点，人的身子和手上的动作才看得见）；
## 镜头对着的那个点落在画面的这个 x（左边要留给立绘）。推近以后背景盖不到的上下两条用黑边收住。
const STAGE_ZOOM := 1.5
const STAGE_FLOOR_Y := 330.0
const STAGE_LOOK_X := 510.0
## 第三幕：站到前景实验台后面，脚比地面线低多少（场景像素）。（11/27 换场景以后不用了）
const BENCH_DROP := 38.0
## 站在桌子后面：小人头大身子短，手在脚上面 15 个原像素左右。人整个抬高 DESK_RAISE（脚被桌子挡着，看不出来），
## 手正好落在台面（1 倍原图 y=101 → 场景 y=303）上；台面以下切掉 DESK_HIDE。
const DESK_RAISE := -24.0
const DESK_HIDE := 45.0
## 一共拍多少条。
const STAMPS := 380  # （11/27 起改成按覆盖率拍，见 _fourth，这个数不用了）
## 结局：按住切换键多久触发（秒）、聚焦到多少（平时按满是 1）。
const FINAL_HOLD := 0.9
const FINAL_FOCUS := 0.3
var _hold := 0.0
var _hold_hint := false
## 谈完以后多久没去按切换键：满 HINT_AFTER 秒才给那行“按住 Shift”的字（之前只有怀表和键帽在催）。
var _idle := 0.0
const HINT_AFTER := 15.0
var _ending_on := false
const WITCH_X := 690.0
## 实验室这块碎片的轮廓（顺时针）。轮廓以外是虚空。地面那一条基本完整，左上角和上沿崩掉了。
## （11/27 起背景换成场景终版包的“晨光实验室残角”：断口、裂纹、外面的虚空都画在图里了。）
## 这里只留画里那条断口的走向（从右上沿着上沿往左，再顺着左边往下到地面），小块从这条线上脱落。
const ROOM: Array[Vector2] = [
	Vector2(745, 22), Vector2(690, 28), Vector2(640, 20), Vector2(590, 32), Vector2(540, 38), Vector2(490, 48),
	Vector2(452, 70), Vector2(425, 100), Vector2(400, 135), Vector2(372, 165), Vector2(345, 205), Vector2(322, 240),
	Vector2(308, 280), Vector2(298, 320), Vector2(292, 360),
]
const VOID := Color(0.018, 0.018, 0.034)

var _t := 0.0
## 正在演的那一幕：台子、台上的人（名字 → 节点）、第几幕。
var _stage: Node2D
## 台子里被镜头推近的那一层（背景和人都在它里面）。
var _set: Node2D
## 这一幕地面线落在画面多高。
var _stage_floor := STAGE_FLOOR_Y
var _cast := {}
var _act_n := 0
## 第三幕结尾阿斯塔正在往外走（走完才收幕）。
var _leaving_act := false
## 正在崩落的小块：[{node, vel, spin, life}]。
var _chunks: Array[Dictionary] = []
var _next_chunk := 0.0


func _ready() -> void:
	super()
	Game.segment = 7
	Game.switch_disabled = true
	Art.pt_override["会长"] = "执法者"
	Art.pt_mind_always = true
	_sit(true)
	# 还没走到窗边（s7_13 之前）：她倒在窗下（11/28 定稿文案“倒在窗下……撑起身体靠坐在墙边”）
	if not Game.seen("s7_13"):
		entity("laplace").set_art("laplace_sit_despair")
	_refresh()


func _refresh() -> void:
	var w := entity("laplace")
	# 谈完（s7_24）以后不用再和她交互：收尾是按住切换键（见 _process）
	w.talk_real = Game.seen("s7_13") and not Game.seen("s7_24")
	# 主角身上是阿卡迪亚的样子（见 apply_world），两边都要同样设
	w.talk_mind = w.talk_real


## 这里是她的意识内部：会长是执法者的样子，主角也穿阿卡迪亚那一身（场景本身只有一版）。
func apply_world(w: StringName) -> void:
	super(w)
	if hero:
		hero.apply_world(Game.MIND, char_tint_real)


## 第一次进来要先放回忆，先别亮。
func keep_black(_spawn: String) -> bool:
	return not Game.seen("s7_10")


func enter(_spawn: String) -> void:
	if not Game.seen("s7_10"):
		await _play_frames()
	if not Game.seen("s7_12"):
		hero.frozen = true
		await get_tree().create_timer(1.6).timeout
		# s7_01 写的是“半空悬浮着四帧影像碎片”，和现在的设计对不上，先不显示，等文案改
		Game.set_flag("seen.s7_01")
		await Story.play("s7_11")
		hero.frozen = false


## 谈完了，等玩家按住切换键收尾。
func switch_ready() -> bool:
	# 不能用 hero.controllable()：一开始聚焦它就算“不能操作”了，会把自己按到一半的进度打断
	return Game.seen("s7_24") and not Game.flag("ended") and hero != null and not hero.frozen and not Story.busy \
			and (Game.main.player_free() or _hold > 0.0)


func _process(delta: float) -> void:
	_t += delta
	_crumble(delta)
	_final_hold(delta)
	# 走向窗边：看见她（s7_13）
	if hero and not hero.frozen and Game.seen("s7_12") and not Game.seen("s7_13") and not Story.busy and hero.position.x > 430.0:
		_approach()


func _approach() -> void:
	hero.frozen = true
	Game.set_flag("seen.s7_13")
	_sit_up_when_typed()
	await Story.play("s7_13")
	# 字被快进跳过了也要坐起来
	if entity("laplace").art != "laplace_sit":
		_sit(true)
	hero.frozen = false
	entity("asta").walk_to(WITCH_X - 150.0)
	_refresh()


## s7_13：字打到“撑起”（英文 prop）的时候，她从倒在地上换成靠墙坐（淡出去一点、换姿势、再淡回来）。
func _sit_up_when_typed() -> void:
	var box := Game.main.dialogue
	var wait := 0.0
	while box.current_key() != "s7_13" and wait < 2.0:
		await get_tree().process_frame
		wait += get_process_delta_time()
	while box.is_open() and box.current_key() == "s7_13" 			and not box.shown_text().contains("撑起") and not box.shown_text().to_lower().contains("prop"):
		await get_tree().process_frame
	var w := entity("laplace")
	if w.art == "laplace_sit":
		return
	await create_tween().tween_property(w, ^"modulate:a", 0.35, 0.25).finished
	_sit(true)
	Game.sfx("cloth_rise", -10.0)
	create_tween().tween_property(w, ^"modulate:a", 1.0, 0.45)


func interact(e: Entity) -> void:
	if e.id != "laplace":
		return
	if not Game.seen("s7_24"):
		await Story.play("s7_14")
		_refresh()


# ---------------------------------------------------------------- 四段回忆

func _play_frames() -> void:
	Game.busy_cutscene = true
	hero.frozen = true
	var ui := Game.main.ui_root()
	# 界面最上面的一块黑幕：幕与幕之间黑一下用它
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Main.VIEW
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	Game.main.fade_in(0.0)
	Story.line_started.connect(_on_act_line)

	await get_tree().create_timer(0.8).timeout
	for n in ACTS.size():
		_act_n = n
		_build_stage(ACTS[n])
		Game.sfx("tape_click_%d" % (n + 1), -4.0)
		await create_tween().tween_property(black, ^"color:a", 0.0, 0.8).finished
		await _act_open(n)
		await Story.play_ids(ACTS[n]["ids"])
		await _act_close(n)
		await create_tween().tween_property(black, ^"color:a", 1.0, 0.7).finished
		_stage.queue_free()
		_stage = null
		_cast.clear()
		await get_tree().create_timer(0.5).timeout
	Story.line_started.disconnect(_on_act_line)

	await _fourth(ui, black)
	Game.set_flag("seen.s7_10")
	Game.busy_cutscene = false


## 搭一幕的台子：盖住整个画面的一层（背景 + 小人 + 一层颜色），原来的实验室和主角都压在它下面。
func _build_stage(act: Dictionary) -> void:
	_stage = Node2D.new()
	_stage.z_index = 300
	add_child(_stage)
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.size = Main.VIEW
	_stage.add_child(back)
	_set = Node2D.new()
	_set.scale = Vector2(STAGE_ZOOM, STAGE_ZOOM)
	_stage.add_child(_set)
	_stage_floor = float(act.get("floor", STAGE_FLOOR_Y))
	_look_at(float(act.get("look", Main.VIEW.x * 0.5)))
	var bg := Art.make_bg(act["bg"], Main.VIEW.x, false, false)
	_set.add_child(bg)
	# 前景那一层平时是虚的（景深）；这里人就站在它后面演，拍桌子的落点要看得清
	var fg := bg.get_node_or_null("Planes/fg") as Sprite2D
	if fg:
		fg.material = null
		fg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 桌子盖在人前面（人站在桌子后面的地上，腿从桌腿之间露出来）
	if act.has("front"):
		var front := Sprite2D.new()
		front.texture = Art.tex("fx/memory/%s.png" % act["front"])
		front.centered = false
		front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		front.scale = Vector2(3, 3)
		front.z_index = Art.FG_Z - 10
		_set.add_child(front)
	# 场景里会动的小东西（美术总包 11/27）：第一幕的浑天仪在转；第二幕的监护仪屏幕、启动键（演到那一句才变）
	_props.clear()
	match _act_n:
		0:
			_add_prop("resonator", ["resonator_0", "resonator_1", "resonator_2", "resonator_3"], Vector2(112, 70), 5.0)
		1:
			_add_prop("monitor", ["monitor_flat"], Vector2(104, 86), 0.0, false)
			_add_prop("button", ["button_lit"], Vector2(139, 86), 0.0, false)
	var cast: Dictionary = act["cast"]
	for who: String in cast:
		var a: Array = cast[who]
		var holder := Node2D.new()
		holder.position = Vector2(a[1], floor_y() + (float(a[3]) if a.size() > 3 else 0.0))
		holder.set_meta(&"feet", holder.position.y)
		holder.scale = Vector2(a[2], 1.0) * float(act.get("cast_scale", 1.0))
		# 背景是分层的（中景在第 60 层、前景在 Art.FG_Z）：人站在中景前面、前景后面，不然整个被中景盖住
		holder.z_index = Art.FG_Z - 20
		var hide := float(a[4]) if a.size() > 4 else 0.0
		var body := Art.make_char(a[0], Game.REAL)
		if hide <= 0.0:
			holder.add_child(Art.make_shadow())
		holder.add_child(body)
		# 回忆里站桩对话（策划 11/27）：人定格不动，进场渐入、退场渐隐，不走路、不做动作——回忆本来就是失真的
		if body:
			body.hold_frame(0)
		# 开场人就在（只有中途离场的人渐隐，见 s7_09）
		if hide > 0.0 and body:
			body.hide_bottom(hide)
		_set.add_child(holder)
		_cast[who] = holder
	var tint := ColorRect.new()
	tint.color = act["tint"]
	tint.size = Main.VIEW
	tint.z_index = Art.FG_Z + 1
	_stage.add_child(tint)
	# 回忆的胶片质感（策划 11/27）：盖在整幕上面（对话框在界面层，不受影响）
	var film := ColorRect.new()
	film.size = Main.VIEW
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.z_index = Art.FG_Z + 3
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/old_film.gdshader")
	film.material = fm
	_stage.add_child(film)
	# 上下黑边：推近以后背景的下沿到不了画面底，用一条黑边收住；上面配一条一样高的
	var under := (Main.VIEW.y - floor_y()) * STAGE_ZOOM
	var top_h := Main.VIEW.y - (STAGE_FLOOR_Y + under)
	var bottom_y := _stage_floor + under
	for r: Rect2 in [Rect2(0, 0, Main.VIEW.x, top_h), Rect2(0, bottom_y, Main.VIEW.x, Main.VIEW.y - bottom_y)]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.position = r.position
		bar.size = r.size
		bar.z_index = Art.FG_Z + 2
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(bar)


## 镜头对着场景里的 x（seconds > 0 就慢慢摇过去）。两头夹住，不露出背景以外的地方。
func _look_at(x: float, seconds := 0.0) -> void:
	var half := Main.VIEW.x * 0.5 / STAGE_ZOOM
	var lo := STAGE_LOOK_X / STAGE_ZOOM
	var hi := Main.VIEW.x - (Main.VIEW.x - STAGE_LOOK_X) / STAGE_ZOOM
	x = clampf(x, lo, hi) if half > 0.0 else x
	var to := Vector2(STAGE_LOOK_X - x * STAGE_ZOOM, _stage_floor - floor_y() * STAGE_ZOOM)
	if seconds <= 0.0:
		_set.position = to
	else:
		create_tween().tween_property(_set, ^"position", to, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 让某个人走到 x（朝走的方向），走完停住。
func _go(who: String, x: float, speed := 70.0) -> void:
	var h: Node2D = _cast[who]
	if absf(x - h.position.x) < 1.0:
		return
	h.scale.x = signf(x - h.position.x) * absf(h.scale.y)
	var t := absf(x - h.position.x) / speed
	var steps := create_tween().set_loops(maxi(1, int(t / 0.32)))
	steps.tween_callback(func() -> void: Game.sfx("step_wood_%d" % randi_range(1, 5), -14.0))
	steps.tween_interval(0.32)
	# 走路时上下轻轻颠（小人只有一帧待机）
	var bob := create_tween().set_loops(maxi(1, int(t / 0.16)))
	var feet: float = h.get_meta(&"feet", floor_y())
	bob.tween_property(h, ^"position:y", feet - 2.0, 0.08)
	bob.tween_property(h, ^"position:y", feet, 0.08)
	await create_tween().tween_property(h, ^"position:x", x, t).finished
	bob.kill()
	# 这一幕已经收了（玩家翻得快）：人已经不在了
	if is_instance_valid(h):
		h.position.y = feet


func _face(who: String, dir: int) -> void:
	var h := _cast[who] as Node2D
	h.scale.x = dir * absf(h.scale.y)


## 换一个姿势（美术给回忆里的人画的几个小动作：讲解、侧耳听、手悬在按键上、抱臂转身、拍公函）；没有这个动作就还是站着。
func _pose(who: String, anim: String) -> void:
	if not _cast.has(who):
		return
	for c in (_cast[who] as Node2D).get_children():
		if c is CharSprite:
			(c as CharSprite).play(anim)


## 回忆场景里的小道具：贴在背景上（1 倍原图坐标 native），多帧的按 fps 循环；visible=false 的等剧情点亮。
var _props := {}


func _add_prop(id: String, files: Array, native: Vector2, fps: float, on := true) -> void:
	var sf := SpriteFrames.new()
	sf.set_animation_loop(&"default", true)
	sf.set_animation_speed(&"default", maxf(fps, 1.0))
	for f: String in files:
		sf.add_frame(&"default", Art.tex("fx/memory/%s.png" % f))
	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = sf
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(3, 3)
	sp.position = native * 3.0
	# 贴在背景上、人后面（策划 11/27：原来排在人前面，浑天仪盖住了塞缪尔的脸）
	sp.z_index = Art.FG_Z - 30
	sp.visible = on
	if fps > 0.0:
		sp.play()
	_set.add_child(sp)
	_props[id] = sp


func _prop_on(id: String) -> void:
	if _props.has(id) and is_instance_valid(_props[id]):
		(_props[id] as Node2D).visible = true


## 原地一顿：往前探一下再回来（说话带动作、拍桌子）。
func _lunge(who: String, px := 8.0, seconds := 0.22) -> void:
	var h: Node2D = _cast[who]
	var x := h.position.x
	var tw := create_tween()
	tw.tween_property(h, ^"position:x", x + px * signf(h.scale.x), seconds * 0.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(h, ^"position:x", x, seconds * 0.6)
	await tw.finished


## 每一幕台词开始之前先演的那一小段。
func _act_open(n: int) -> void:
	# 场景一打开人就在（不走位、不渐入）
	match n:
		1:
			# 深夜的控制台（长鸣、直线、按钮亮跟着 s7_04 那句旁白走，见 _on_act_line）
			await get_tree().create_timer(0.8).timeout
		_:
			await get_tree().create_timer(1.0).timeout


## 这一幕所有人一起渐入 / 渐隐。
func _fade_cast(to: float, seconds: float) -> void:
	for who: String in _cast:
		var h := _cast[who] as Node2D
		if h.visible:
			create_tween().tween_property(h, ^"modulate:a", to, seconds)


## 说到某一句时配的音效、道具变化（人不做动作，台词照常出）。
func _on_act_line(id: String) -> void:
	if _stage == null:
		return
	match id:
		"s7_04":
			# “……独自站在控制台前调试着设备，最后长出一口气，将手指停在启动键上。”跟着字走（11/28 定稿文案）：
			# 打“调试着设备”的时候控制台轻轻响几下；字打到“手指”（英文 finger）时启动键亮起。
			# （旧文案里的监护仪长鸣、合上日志都没了，变直线和合书声一起去掉）
			var box := Game.main.dialogue
			# 这一句开始的信号比对话框切到这一句早一点：先等它真的显示出来
			var wait := 0.0
			while _stage != null and box.current_key() != "s7_04" and wait < 2.0:
				await get_tree().process_frame
				wait += get_process_delta_time()
			# 调试设备：字打到“长出一口气”（英文 breath）之前，控制台隔一会儿轻响一下
			var beep := 0.3
			while _stage != null and box.is_open() and box.current_key() == "s7_04" 					and not box.shown_text().contains("长出") and not box.shown_text().to_lower().contains("breath"):
				beep -= get_process_delta_time()
				if beep <= 0.0:
					beep = randf_range(0.45, 0.8)
					Game.main.play_sfx("terminal_beep", -24.0, randf_range(0.85, 1.25))
				await get_tree().process_frame
			# 等字打到“手指”（英文 finger）那里
			while _stage != null and box.is_open() and box.current_key() == "s7_04" 					and not box.shown_text().contains("手指") and not box.shown_text().to_lower().contains("finger"):
				await get_tree().process_frame
			if _stage != null:
				_prop_on("button")
				Game.sfx("terminal_beep", -14.0)
		"s7_06":
			# 销毁公函拍在桌上
			await get_tree().create_timer(0.3).timeout
			if _stage == null:
				return
			Game.sfx("stamp_1", -2.0)
			Game.main.shake(3.0, 0.2)
		"s7_08":
			await get_tree().create_timer(0.3).timeout
			if _stage != null:
				Game.main.shake(2.0, 0.15)
		"s7_09":
			# 她拔出密钥离开：渐隐，门在身后关上
			_leaving_act = true
			Game.sfx("lock_engage", -6.0)
			await get_tree().create_timer(0.7).timeout
			if _stage != null:
				var h := _cast["asta"] as Node2D
				await create_tween().tween_property(h, ^"modulate:a", 0.0, 0.9).finished
			if _stage != null:
				(_cast["asta"] as Node2D).visible = false
				Game.sfx("door_open", -3.0)
				Game.main.shake(2.5, 0.2)
			_leaving_act = false


## 每一幕台词说完以后收尾的那一小段：人渐隐。
func _act_close(n: int) -> void:
	match n:
		1:
			# 按下去
			Game.sfx("terminal_beep", -6.0)
			await get_tree().create_timer(0.6).timeout
		2:
			# 等阿斯塔走掉、门关上；只剩她一个人对着桌子
			while _leaving_act:
				await get_tree().process_frame
			await get_tree().create_timer(0.8).timeout
	# 人和场景一起切走（幕间黑场）
	await get_tree().create_timer(0.5).timeout


## 第四段（s7_10 是演出说明，不显示）：黑屏，她的白色剪影，低语；文字一条条拍上来，只有落在剪影里的看得见，直到把她填满。
func _fourth(ui: Control, black: ColorRect) -> void:
	# 底：黑的。（变量名还叫 white，是原来白屏时留下的。）
	var white := ColorRect.new()
	white.color = Color(0.02, 0.015, 0.03, 0.0)
	white.size = Main.VIEW
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(white)
	await create_tween().tween_property(white, ^"color:a", 1.0, 0.8).finished
	# 剪影：拉普拉斯立绘（高傲）抠出来的半身剪影，按立绘原生像素放在 384×216 一整屏里、整数 2 倍铺满（策划 11/28：
	# 原来美术那张 FX19 形状太怪）。它的孩子（那些文字）只在它不透明的地方画得出来。
	var tex := Art.tex("fx/memory/witch_silhouette_pt.png")
	var sil := TextureRect.new()
	sil.texture = tex
	sil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sil.stretch_mode = TextureRect.STRETCH_SCALE
	sil.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sil.size = Main.VIEW
	sil.position = Vector2.ZERO
	# 涂白不能靠调色（调色是乘上去的，乘白等于没涂）：用一小段着色器，只留立绘的形状
	var flat := Shader.new()
	flat.code = "shader_type canvas_item;\nuniform vec4 tint : source_color = vec4(1.0);\nuniform float alpha = 1.0;\nvoid fragment() {\n\tCOLOR = vec4(tint.rgb, texture(TEXTURE, UV).a * alpha);\n}\n"
	var sm := ShaderMaterial.new()
	sm.shader = flat
	sm.set_shader_parameter(&"tint", Color(0.96, 0.95, 0.93))
	sm.set_shader_parameter(&"alpha", 0.0)
	sil.material = sm
	sil.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 剪影连同上面的字先画在一张游戏原始分辨率（768×432）的画布上，再整数放大显示：
	# 字歪着摆也是按游戏像素格画出来的（边是一格一格的），不会被画成平滑的斜字（策划 11/28 晚：要东倒西歪，也要像素）。
	var canvas := SubViewport.new()
	canvas.size = Vector2i(Main.VIEW)
	canvas.transparent_bg = true
	canvas.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ui.add_child(canvas)
	canvas.add_child(sil)
	var view := TextureRect.new()
	view.texture = canvas.get_texture()
	view.size = Main.VIEW
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(view)
	await create_tween().tween_property(sm, ^"shader_parameter/alpha", 1.0, 0.9).finished
	await get_tree().create_timer(0.4).timeout

	# 低语：几层人声叠在一起，音高不同（男女老少），慢慢变响
	var voices: Array[AudioStreamPlayer] = []
	for pitch: float in [0.8, 0.92, 1.0, 1.1, 1.25]:
		# 低语：三条 CC0 录音混成的一条（来源见 audio/CREDITS.md）
		var bed := "whispers"
		var p := Game.main.play_sfx(bed, -34.0, pitch)
		if p:
			voices.append(p)
			create_tween().tween_property(p, ^"volume_db", -9.0, 7.0)

	var words: Array[String] = []
	# 所有人的痛苦和不甘：一批短句（界面文字表 mem.whispers，用 | 隔开）。
	for bit in tr(&"mem.whispers").split("|", false):
		words.append(bit.strip_edges())
	# 字体：游戏本来的像素字（策划 11/28 晚：手写体“龙藏”试玩者觉得不好，换回像素字）。
	# 像素字只有 12 的整数倍字号笔画才完整，所以字号只用 12/24/36/48。
	var pixel: Font = load(Main.FONT_PATH)
	# 句子不重复：洗一副牌，轮完一遍再洗
	var deck: Array[String] = []
	# 字落在白剪影上：深色（黑、黑、深琥珀、深紫、深红、深蓝）
	var tints := [Color(0.05, 0.04, 0.07), Color(0.05, 0.04, 0.07), Color(0.5, 0.3, 0.04), Color(0.32, 0.14, 0.46), Color(0.72, 0.1, 0.08), Color(0.1, 0.24, 0.52)]
	# 剪影的形状（1 倍图上不透明的像素）：记下哪些格子还白着，新字总落在还没被盖住的地方，直到几乎盖满
	var img := tex.get_image()
	var k := sil.size / Vector2(tex.get_size())
	var blank := {}
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.5:
				blank[Vector2i(x, y)] = true
	var total := float(blank.size())
	var keys: Array = blank.keys()
	# 节奏（策划 11/27）：每秒拍的字数从 RATE0 线性加到 RATE1（RAMP 秒），之后保持最快，直到盖满 COVER
	const RATE0 := 1.5
	const RATE1 := 40.0
	const RAMP := 10.0
	const COVER := 0.995
	var t := 0.0
	var placed := 0
	var last_sfx := -1.0
	# 加速走完以后最多再拍 1.5 秒：剩下零星几个白点画面上已经看不出来，不干等
	while float(blank.size()) / total > 1.0 - COVER and placed < 3000 and t < RAMP + 1.5:
		await get_tree().process_frame
		t += get_process_delta_time()
		var tt := minf(t, RAMP)
		var want := RATE0 * tt + (RATE1 - RATE0) * tt * tt / (2.0 * RAMP) + (t - tt) * RATE1
		var p := clampf(t / RAMP, 0.0, 1.0)
		while placed < int(want) and not blank.is_empty():
			if deck.is_empty():
				deck = words.duplicate()
				deck.shuffle()
			var l := Label.new()
			l.text = deck.pop_back()
			# 第一轮每句都大一点（看得清），之后小号铺满
			var fs: int = ([24, 36, 36, 48] if placed < words.size() else [12, 12, 24, 24])[randi() % 4]
			l.add_theme_font_override(&"font", pixel)
			l.add_theme_font_size_override(&"font_size", fs)
			var ink: Color = tints[randi() % tints.size()]
			l.add_theme_color_override(&"font_color", ink)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sil.add_child(l)
			l.reset_size()
			# 落在一块还白着的地方
			var at: Vector2i = keys[randi() % keys.size()]
			while not blank.has(at):
				at = keys[randi() % keys.size()]
			var mid := (Vector2(at) + Vector2(0.5, 0.5)) * k
			l.position = (mid - l.size * 0.5).round()
			l.pivot_offset = l.size * 0.5
			l.rotation = randf_range(-0.42, 0.42)
			# 这个字算盖住的格子：只算框中间那一半（字形是镂空的，框里还透白，要拍得更密才盖得满）
			var r := Rect2(l.position + l.size * 0.25, l.size * 0.5)
			for yy in range(int(r.position.y / k.y), int(r.end.y / k.y) + 1):
				for xx in range(int(r.position.x / k.x), int(r.end.x / k.x) + 1):
					blank.erase(Vector2i(xx, yy))
			l.scale = Vector2.ONE * 3.0
			l.modulate.a = 0.0
			var slap := create_tween().set_parallel(true)
			slap.tween_property(l, ^"scale", Vector2.ONE, 0.09).set_ease(Tween.EASE_IN)
			slap.tween_property(l, ^"modulate:a", 1.0, 0.05)
			placed += 1
			# 盖章声限频（越往后越密，不然连成一片）
			if t - last_sfx > lerpf(0.08, 0.05, p):
				last_sfx = t
				Game.main.play_sfx("stamp_%d" % randi_range(1, 4), -20.0 + p * 10.0, randf_range(0.7, 1.4))
			if placed % 8 == 0:
				Game.main.shake(1.0 + p * 6.0, 0.14)
		# 盖过一半以后，剪影底色跟着变暗：笔画缝里漏出来的不再是白的（策划：几乎盖满所有白色）
		var covered := 1.0 - float(blank.size()) / total
		sm.set_shader_parameter(&"tint", Color(0.96, 0.95, 0.93).lerp(Color(0.1, 0.08, 0.12), clampf((covered - 0.5) / 0.45, 0.0, 1.0)))
		# 剩下的白格子越来越少：抽样表定期重建，免得一直抽到已经盖住的
		if keys.size() > blank.size() * 3 + 50:
			keys = blank.keys()
	create_tween().tween_property(sm, ^"shader_parameter/tint", Color(0.1, 0.08, 0.12), 0.3)
	await get_tree().create_timer(0.8).timeout
	for p in voices:
		if is_instance_valid(p):
			create_tween().tween_property(p, ^"volume_db", -60.0, 0.5)

	# 填满了：停一下，整个画面碎掉（原来先亮一双眼睛，策划 11/28：不需要，删掉）
	Game.sfx("shadow_freeze", -8.0)
	await get_tree().create_timer(0.95).timeout
	# 填满了：整个画面碎掉，底下是实验室的那一角
	var fx := Shatter.new()
	ui.add_child(fx)
	Game.main.play_sfx("crack_big", -8.0, 0.9)
	await fx.grow(0.5, 1.0)
	await get_tree().create_timer(0.35).timeout
	await fx.capture()
	canvas.queue_free()
	view.queue_free()
	white.queue_free()
	black.queue_free()
	Game.main.fade_in(0.05)
	Game.sfx("glass_shatter", -8.0)
	await fx.burst(2.4)


# ---------------------------------------------------------------- 实验室：一块濒临毁坏的碎片

## 只剩较完整的一角：轮廓以外涂成虚空，断口描一道亮边，从边上往里爬几道裂纹。
func _broken_room() -> void:
	var void_cover := Polygon2D.new()
	void_cover.polygon = PackedVector2Array(ROOM)
	void_cover.invert_enabled = true
	void_cover.invert_border = 1200.0
	void_cover.color = VOID
	void_cover.z_index = -60
	add_child(void_cover)
	var edge := Line2D.new()
	edge.points = PackedVector2Array(ROOM)
	edge.closed = true
	edge.width = 1.0
	edge.default_color = Color(0.82, 0.86, 0.95, 0.95)
	edge.z_index = -59
	add_child(edge)
	# 裂纹：从断口往屋里爬一小段，分一两个叉
	var centre := Vector2(420, 250)
	for i in ROOM.size():
		var from := ROOM[i]
		if from.x > 760.0 or from.y > 440.0:
			continue
		var dir := (centre - from).normalized()
		var pts := PackedVector2Array([from])
		var at := from
		for k in randi_range(3, 5):
			at += dir.rotated(randf_range(-0.7, 0.7)) * randf_range(10.0, 22.0)
			pts.append(at)
		_crack_line(pts)
		if pts.size() > 3:
			var branch := PackedVector2Array([pts[2]])
			var b := pts[2]
			for k in 2:
				b += dir.rotated(randf_range(0.6, 1.3) * (1.0 if i % 2 == 0 else -1.0)) * randf_range(8.0, 16.0)
				branch.append(b)
			_crack_line(branch)


func _crack_line(pts: PackedVector2Array) -> void:
	var l := Line2D.new()
	l.points = pts
	l.width = 1.0
	l.default_color = Color(0.2, 0.22, 0.3, 0.85)
	l.z_index = -58
	add_child(l)


## 边上不时有一小块脱落，慢慢飘进虚空里，转着、淡掉。
func _crumble(delta: float) -> void:
	_next_chunk -= delta
	if _next_chunk <= 0.0:
		_next_chunk = randf_range(1.2, 2.6)
		# 从画里那条断口上掉
		var i := randi() % (ROOM.size() - 1)
		var a := ROOM[i]
		var b := ROOM[i + 1]
		var at := a.lerp(b, randf())
		var out := (at - Vector2(600, 260)).normalized()
		var tex := Art.tex("bg/bg_mem_lab_corner_back.png")
		var poly := Polygon2D.new()
		var pts := PackedVector2Array()
		var r := randf_range(5.0, 11.0)
		for k in randi_range(3, 4):
			pts.append(Vector2.from_angle(TAU * k / 4.0 + randf_range(-0.5, 0.5)) * r * randf_range(0.6, 1.0))
		poly.polygon = pts
		poly.texture = tex
		var uv := PackedVector2Array()
		for q in pts:
			uv.append(at - out * 8.0 + q)
		poly.uv = uv
		poly.position = at
		poly.z_index = -57
		add_child(poly)
		_chunks.append({"node": poly, "vel": out * randf_range(5.0, 11.0) + Vector2(0, -3.0), "spin": randf_range(-0.6, 0.6), "life": 0.0})
	for c in _chunks:
		var node: Polygon2D = c["node"]
		c["life"] += delta
		node.position += c["vel"] * delta
		node.rotation += c["spin"] * delta
		node.modulate.a = clampf(1.0 - (c["life"] - 5.0) / 3.0, 0.0, 1.0)
	for c in _chunks.duplicate():
		if c["life"] > 8.0:
			c["node"].queue_free()
			_chunks.erase(c)


## 让她坐下 / 站起来。
func _sit(on: bool) -> void:
	var w := entity("laplace")
	w.set_art("laplace_sit" if on else "laplace_stand")
	w.own_name_height = on
	# 她靠窗坐在墙根（美术 README：BG18 靠窗坐姿的锚点在墙脚线上）；站起来以后和别人一样站到地上
	w.position = Vector2(WITCH_X, wall_y() if on else floor_y())


# ---------------------------------------------------------------- 结局

## 收尾的那一下：谈完以后按住切换键。画面只稍微聚焦一点（不黑、不换世界），按够了就进结局；松手退回去。
func _final_hold(delta: float) -> void:
	var main := Game.main
	if _ending_on:
		return
	if not switch_ready():
		if _hold > 0.0 or _hold_hint:
			_hold = 0.0
			main.focus_override = -1.0
			if _hold_hint:
				_hold_hint = false
				main.clear_hint()
		_urge(0.0, delta)
		return
	# 不直接写字（策划 11/27：别太直白）：右上角怀表像心跳一样亮、右下角 SHIFT 键帽跟着亮；
	# 一按表盘就往现实那面转，松手弹回去。15 秒都没去按才给那行字。
	_urge(1.0, delta)
	_idle += delta
	if _idle >= HINT_AFTER and not _hold_hint:
		_hold_hint = true
		main.show_hint("ui.hold_shift")
	if Input.is_action_pressed(&"switch_world"):
		_idle = 0.0
		_hold = minf(_hold + delta / FINAL_HOLD, 1.0)
	else:
		_hold = move_toward(_hold, 0.0, delta / 0.25)
	main.focus_override = _hold * FINAL_FOCUS if _hold > 0.0 else -1.0
	main.dial_turn = _hold if _hold > 0.0 else -1.0
	if _hold >= 1.0:
		_ending()


## 怀表的心跳、SHIFT 键帽的亮：慢慢起来、慢慢收掉。
func _urge(to: float, delta: float) -> void:
	var main := Game.main
	main.shift_glow = move_toward(main.shift_glow, to, delta * 1.5)
	if to == 0.0:
		main.dial_turn = -1.0


## 一道浅色的环从 at 荡开。
func _pulse(at: Vector2) -> void:
	var ring := Node2D.new()
	ring.position = at
	ring.z_index = 110
	var st := {"k": 0.0}
	ring.draw.connect(func() -> void:
		var k: float = st["k"]
		var r := lerpf(10.0, 620.0, k)
		ring.draw_arc(Vector2.ZERO, r, 0.0, TAU, 96, Color(1.0, 0.97, 0.88, (1.0 - k) * 0.85), lerpf(5.0, 14.0, k))
		ring.draw_arc(Vector2.ZERO, r * 0.94, 0.0, TAU, 96, Color(1.0, 0.97, 0.88, (1.0 - k) * 0.3), lerpf(9.0, 26.0, k)))
	add_child(ring)
	var tw := ring.create_tween()
	tw.tween_method(func(v: float) -> void:
		st["k"] = v
		ring.queue_redraw(), 0.0, 1.0, 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(ring.queue_free)


## 结局：一道浅色的环荡开，整个世界闪一下，然后慢慢白掉。变白的途中打出最后一句（s7_25），她扶着墙站起身。
## 全白以后是制作人员名单。
func _ending() -> void:
	_ending_on = true
	var main := Game.main
	hero.frozen = true
	Game.busy_cutscene = true
	Game.set_flag("ended")
	main.clear_hint()
	main.dial_turn = -1.0
	main.shift_glow = 0.0
	_refresh()
	_pulse(hero.position - Vector2(0, hero.height() * 0.55))
	main.flash(Color(1.0, 0.98, 0.92), 0.6, 0.7)
	# 原来的音乐慢慢收掉；片尾曲等切到片尾那一刻再起（策划 11/27：切换就播 ED，衔接得上）
	create_tween().tween_property(main, ^"bgm_gain", 0.0, 5.0)
	# 聚焦松开
	var ease_out := create_tween()
	ease_out.tween_method(func(v: float) -> void: main.focus_override = v, FINAL_FOCUS, 0.0, 0.6)
	ease_out.tween_callback(func() -> void: main.focus_override = -1.0)
	await get_tree().create_timer(0.7).timeout
	# 晨光：整个画面慢慢白掉
	var white := ColorRect.new()
	white.color = Color(1.0, 0.97, 0.9, 0.0)
	white.size = Main.VIEW
	white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.ui_root().add_child(white)
	# 最后一句：直接打在画面上（在白幕上面），不走对话框
	var text := tr("s7_25")
	# 逐字打完要多久（英文字多，每个字快一点）
	var type_time := text.length() * (0.045 if Main.english() else 0.07)
	# 画面 5 秒慢慢白掉；白到一大半（六成五）才开始打最后一句，字不压在人身上（策划 11/28）
	var whiten := white.create_tween()
	whiten.tween_property(white, ^"color:a", 1.0, 5.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	var last := Label.new()
	last.text = text
	last.autowrap_mode = Main.wrap_mode()
	last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last.add_theme_font_size_override(&"font_size", 16)
	last.add_theme_color_override(&"font_color", Color(0.2, 0.18, 0.2))
	last.add_theme_color_override(&"font_outline_color", Color(1.0, 0.98, 0.93, 0.9))
	last.add_theme_constant_override(&"outline_size", 6)
	last.size = Vector2(Main.VIEW.x - 160.0, 60.0)
	last.position = Vector2(80.0, Main.VIEW.y - 110.0)
	# 先按整句排好版再逐字显示，没打完的时候位置不跳
	last.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	last.visible_ratio = 0.0
	last.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.ui_root().add_child(last)
	# 她站起来之前，维恩面朝她往后退半步，让出位置（策划 11/28：原来她一起身就和维恩叠在一起）
	await get_tree().create_timer(0.4).timeout
	var w := entity("laplace")
	var side := -1.0 if hero.position.x <= w.position.x else 1.0
	hero.face(int(-side))
	var back_to := w.position.x + side * maxf(80.0, absf(hero.position.x - w.position.x))
	await create_tween().tween_property(hero, ^"position:x", back_to, 0.45).set_ease(Tween.EASE_OUT).finished
	# 她站起来：坐姿淡出去一点，换成站姿再淡回来
	await create_tween().tween_property(w, ^"modulate:a", 0.0, 0.6).finished
	_sit(false)
	Game.sfx("cloth_rise", -8.0)
	await create_tween().tween_property(w, ^"modulate:a", 1.0, 0.9).finished
	while white.color.a < 0.65:
		await get_tree().process_frame
	Backlog.add("", text, "narr")
	Game.set_flag("seen.s7_25")
	var typing := last.create_tween()
	typing.tween_property(last, ^"visible_ratio", 1.0, type_time)
	# 等最后一句完全打出来：整句停 4 秒 + 淡出 1 秒（一共 5 秒），全白再停 1 秒进片尾（策划 11/27 晚）
	if typing.is_running():
		await typing.finished
	await get_tree().create_timer(4.0).timeout
	if whiten.is_running():
		await whiten.finished
	await last.create_tween().tween_property(last, ^"modulate:a", 0.0, 1.0).finished
	last.queue_free()
	await get_tree().create_timer(1.0).timeout
	Art.pt_override.erase("会长")
	Art.pt_mind_always = false
	Game.busy_cutscene = false
	var out := white.create_tween()
	out.tween_property(white, ^"color:a", 0.0, 2.0)
	out.tween_callback(white.queue_free)
	main.bgm_gain = 1.0
	main.play_bgm("ending")
	main._snap_bgm()
	main.roll_credits()
