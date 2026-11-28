extends Level
## 第六段·旧图书馆大厅（现实）↔ 教堂法庭（阿卡迪亚）。法庭辩论 d0–d7，四句口令（s6_09），阿卡迪亚崩溃。
##
## 台词按文案表「法庭辩论版」的顺序一句一句往下播。表里“要出示的证物”那一格有东西的句子，
## 播之前要玩家按 Tab 从收集物或人物图鉴里选出来；选错了只被说一句（x_wrong），没有惩罚，再选。
## 哪一句配什么演出、切哪段音乐，都写在 _before / _after / _special 里，按台词编号找。
## 音乐用《南方尘埃》切好的几段（audio/README.md）。

## 人物在原生图上的位置 ×2（法庭这张图是 2 倍，别的场景是 3 倍）。
const WREN_X := 272.0
const LAPLACE_POS := Vector2(674, 228)
const DESK_TOP := 196.0
const WINDOW_X := 356.0
## 幻象里广场的背景往左挪多少，让教授像和喷泉落在画面中间。
const PLAZA_X := -321.0
## 幻象里她站在维恩右边多远。
## 空洞最后停在哪：高台前面的空地上，离地一点。
const VOID_REST := Vector2(674, 274)
## 这些句子自己有一套播法，不走普通对话框。
const SPECIAL := ["d5_28", "s6_09"]
## 红字：维恩需要反驳的论点句。要加别的句子，把编号写进 _has_before 和 _before 里照 d2_09 的写法加。
const CLAIM_RED := Color(1.0, 0.25, 0.22)

var _cracks: Array[Sprite2D] = []
var _music := ""
## 音乐停掉以后的风声（见 _wind_on）。
const WIND_DB := -14.0
var _wind: AudioStreamPlayer
## 还在响的权杖光线声。
var _shimmers: Array[AudioStreamPlayer] = []
## 黑暗：一张盖住全场的液体着色器（shaders/darkness.gdshader）。
var _dark: ColorRect
## 黑暗漫了多远。
var _dark_r := 0.0:
	set(v):
		_dark_r = v
		_dark_param(&"spread", v)
## 光照多远、在哪。光到哪里，黑暗退到哪里；照不到的地方一直是黑的。
var _light_r := 0.0:
	set(v):
		_light_r = v
		_dark_param(&"light_r", v)
var _light_pos := Vector2.ZERO:
	set(v):
		_light_pos = v
		_dark_param(&"light", v)
## 光跟着会长走（她出现在窗口、跳下来的这一段）。
var _light_follow := false
## 黑暗被权杖压住以后的大小（会微微挣动）；0 = 没被压住。
var _held_r := 0.0
var _mouse_was_down := false
## 魔女被权杖的光压住，发抖。
var _pinned := false
## 第一刀往哪边斜（每次进法庭随机）。
var _slash_sign := 1.0 if randf() < 0.5 else -1.0
var _presented := {}
## 出过红字了、还没提示过“红字是要反驳的论点”。
var _claim_hint := false
## 红字（整句变红、关键论点飘到半空、被反驳时击碎）：2026-11-24 取消了。想要回来把这里改成 true，
## 并且把红字说明 ui.claim_hint 重新加回 tools/ui_strings.csv（清理没用的文字时删掉了）。
const CLAIMS_ON := false
## 飘在半空的红字论点（等着被反驳击碎）。
var _claim_node: Label
var _projection: Node2D
var _haze: ColorRect
## 现在等玩家出示的是哪一件（自检脚本读它）。
var wanted := ""


func _ready() -> void:
	Game.set_world(Game.MIND)
	Game.switch_disabled = true
	# 法庭上不显示头顶的名字，只留小人。
	show_names = false
	super()
	Story.line_started.connect(_on_line)
	var w := entity("laplace")
	w.position = LAPLACE_POS
	# 她站在高台长案后面：下半身被案沿挡住。
	for c in w.get_children():
		if c is CharSprite:
			c.hide_bottom((LAPLACE_POS.y - DESK_TOP) / char_factor)
		elif c is Polygon2D:
			c.visible = false
	entity("asta").enabled = false
	if Game.flag("court_done"):
		_to_reality()
		var v := VoidHole.new()
		v.position = VOID_REST
		v.z_index = 5
		add_child(v)
		_falling_fragments()
		_add_void_door()


## 第一次进来是从上面掉下来的：先别亮，等人已经在半空了再亮（不然会先看到他站在地上）。
func keep_black(_spawn: String) -> bool:
	return not Game.flag("court_done")


func enter(_spawn: String) -> void:
	if Game.flag("court_done"):
		return
	hero.frozen = true
	hero.face(1)
	# 从广播室掉下来：落在大厅中央。一落地，辩论的音乐就起（《南方尘埃》第一段主体，不放那段慢速开头）。
	hero.drop_from(330.0)
	Game.main.fade_in(0.15)
	await get_tree().create_timer(0.75).timeout
	Game.sfx("president_land", -3.0)
	Game.main.shake(6.0, 0.4)
	_cut("judgment_a")
	await get_tree().create_timer(1.2).timeout
	await _run()


## 她消失的地方剩下的那个空洞：走过去按交互键，进到她的内心（第七段）。
func _add_void_door() -> void:
	if has_node(^"VoidDoor"):
		return
	var e := Entity.new()
	e.name = "VoidDoor"
	e.id = "void"
	e.kind = "ob"
	e.prompt = "ui.enter"
	e.reach = 70.0
	e.marker_height = 110.0
	e.position = Vector2(VOID_REST.x - 60.0, floor_y())
	add_child(e)


func interact(e: Entity) -> void:
	if e.id == "void":
		go("memory:start", false)


# ---------------------------------------------------------------- 主流程

func _run() -> void:
	var batch: Array = []
	for id: String in Story.court:
		var need: String = Story.lines[id].get("need", "")
		if id in SPECIAL:
			await _flush(batch)
			if need != "":
				await _demand(need)
			await _special(id)
			Game.set_flag("seen." + id)
			continue
		if need != "" or _has_before(id):
			await _flush(batch)
			await _before(id)
			if need != "":
				await _demand(need)
				# 出示了白手套，他才把手套扔出去（策划 11/27：原来出示之前就扔了）
				if id == "d0_07":
					_glove_throw()
		batch.append(id)
		if _has_after(id):
			await _flush(batch)
			await _after(id)
	await _flush(batch)
	_finish()


func _flush(batch: Array) -> void:
	if not batch.is_empty():
		await Story.play_ids(batch.duplicate())
		batch.clear()


## 等玩家出示 need（收集物编号或人物编号）。选错了被说一句，再来；错两次以后正确的那件微微发亮。
func _demand(need: String) -> void:
	# need 里用 | 隔开几个编号 = 出示其中哪一个都算对（米娅或艾琳）
	var options := need.split("|")
	var first: String = options[0]
	wanted = first
	# 同一件东西已经出示过：不用再选一次，维恩自己亮出来。
	if _presented.has(need):
		await _auto_present(first)
		await _impact()
		_break_claim()
		return
	_presented[need] = true
	Game.demanding = true
	# 正常玩到这里一定有；用开发菜单直接跳进法庭的话可能没有，补上，免得卡死。
	for o in options:
		if o.begins_with("person_"):
			var unlock: String = Game.person_defs.get(o, {}).get("unlock", "")
			if unlock != "":
				Game.set_flag("seen." + unlock)
		elif not Game.has_item(o):
			Game.add_item(o, true)
	var wrong := 0
	while true:
		if _claim_hint:
			# 红字之后第一次出示：告诉玩家红字是要反驳的论点
			_claim_hint = false
			Game.main.show_hint("ui.claim_hint")
		else:
			Game.main.show_hint("ui.present_person_hint" if first.begins_with("person_") else "ui.present_item_hint")
		# 回顾开着的时候按的 Tab 不算（不然图鉴会在回顾底下打开）
		while not Input.is_action_just_pressed(&"inventory") or Game.main.backlog.visible:
			await get_tree().process_frame
		Game.main.clear_hint()
		Game.main.inventory.glow_item = first if wrong >= 2 else ""
		var got: String = await Game.main.inventory.choose()
		if got in options:
			break
		if got != "":
			Game.sfx("court_wrong", -4.0)
			# 最后念停机指令（s6_09）之前选错：魔女已经垮了，换会长催一句（策划 11/28）
			if first == "item_05":
				await Story.play_ids(["x_wrong_asta"])
			else:
				await Story.play_ids([["x_wrong", "x_wrong_2", "x_wrong_3", "x_wrong_4"][wrong % 4]])
			wrong += 1
	Game.main.inventory.glow_item = ""
	Game.demanding = false
	Game.sfx("court_present", -2.0)
	Game.main.flash(Color.WHITE, 0.25, 0.5)
	await _impact()
	_break_claim()


## 出示对了：随着出示那一声，镜头往前猛推一下再弹回，带一下轻震。
## （试玩反馈 11/28 说出示没有打击感；策划定：只做动效，不叠横带、横幅这类特效。）
func _impact() -> void:
	Game.main.shake(4.0, 0.3)
	var tw := create_tween()
	tw.tween_property(Game.main, ^"cam_punch", 0.06, 0.05).set_ease(Tween.EASE_OUT)
	tw.tween_property(Game.main, ^"cam_punch", 0.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await tw.finished


# ---------------------------------------------------------------- 红字论点飘在半空

func _exit_tree() -> void:
	if Story.line_started.is_connected(_on_line):
		Story.line_started.disconnect(_on_line)
	if is_instance_valid(_claim_node):
		_claim_node.queue_free()


func _on_line(id: String) -> void:
	if id == "d5_09":
		# 三级决堤：画面一阵一阵发红。这一句翻过去了（或者别的界面盖上来了）就不再闪
		var box := Game.main.dialogue
		for i in 3:
			get_tree().create_timer(1.5 + i * 2.2).timeout.connect(func() -> void:
				if box.is_open() and box.current_key() == "d5_09" and not Game.main.inventory.visible \
						and not Game.main.backlog.visible:
					Game.main.flash(Color(0.6, 0.02, 0.02), 1.4, 0.35))
	if CLAIMS_ON and Story.lines.has(id) and Story.lines[id].get("claim", false):
		_float_claim(id)


## 红字台词里哪半句是关键论点：文案表里用【】括起来的那一段；没括就取最后一个完整的句子。
func _claim_key(id: String) -> String:
	var t := tr(id).replace(DialogueBox.PAUSE_TAG, "")
	var a := t.find("【")
	var b := t.find("】")
	if a >= 0 and b > a:
		return t.substr(a + 1, b - a - 1)
	var parts: Array[String] = []
	var cur := ""
	for ch in t:
		cur += ch
		if "。！？".contains(ch):
			parts.append(cur.strip_edges())
			cur = ""
	if cur.strip_edges() != "":
		parts.append(cur.strip_edges())
	for i in range(parts.size() - 1, -1, -1):
		if parts[i].length() >= 8:
			return parts[i]
	return t


func _claim_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", 24)
	l.add_theme_color_override(&"font_color", CLAIM_RED)
	l.add_theme_color_override(&"font_outline_color", Color(0.07, 0.0, 0.02))
	l.add_theme_constant_override(&"outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 她说出红字：关键的那半句从对话框升到半空，悬在那里，等着被反驳。
func _float_claim(id: String) -> void:
	if is_instance_valid(_claim_node):
		_claim_node.queue_free()
	# 等她说到那半句（对话框里出到这几个字）才飘起来
	var key := _claim_key(id)
	var box := Game.main.dialogue
	await get_tree().process_frame
	while box.current_key() == id and box.is_open() and not box.shown_text().contains(key.left(4)):
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	var l := _claim_label(key)
	l.autowrap_mode = Main.wrap_mode()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(600.0, 0.0)
	var ui := Game.main.ui_root()
	ui.add_child(l)
	ui.move_child(l, 0)
	l.reset_size()
	var rest := Vector2((Main.VIEW.x - l.size.x) * 0.5, 62.0)
	l.position = rest + Vector2(0.0, 170.0)
	l.modulate.a = 0.0
	_claim_node = l
	Game.sfx("court_tension", -14.0)
	var up := l.create_tween().set_parallel(true)
	up.tween_property(l, ^"position", rest, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	up.tween_property(l, ^"modulate:a", 1.0, 0.5)
	await up.finished
	if not is_instance_valid(l):
		return
	var bob := l.create_tween().set_loops()
	bob.tween_property(l, ^"position:y", rest.y + 5.0, 1.5).set_trans(Tween.TRANS_SINE)
	bob.tween_property(l, ^"position:y", rest.y, 1.5).set_trans(Tween.TRANS_SINE)


## 反驳成功：半空的红字被击碎，一个字一个字飞散。
func _break_claim() -> void:
	if not is_instance_valid(_claim_node):
		return
	var l := _claim_node
	_claim_node = null
	Game.main.play_sfx("glass_shatter", -8.0, 1.5)
	var ui := l.get_parent()
	for i in l.text.length():
		var r := l.get_character_bounds(i)
		if r.size.x <= 0.0:
			continue
		var c := _claim_label(l.text[i])
		ui.add_child(c)
		ui.move_child(c, 0)
		c.position = l.position + r.position
		var dir := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 0.3)).normalized()
		var tw := c.create_tween().set_parallel(true)
		tw.tween_property(c, ^"position", c.position + dir * randf_range(40.0, 130.0) + Vector2(0.0, 50.0), 0.75).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, ^"rotation", randf_range(-1.6, 1.6), 0.75)
		tw.tween_property(c, ^"modulate:a", 0.0, 0.75).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(c.queue_free)
	l.queue_free()


## 已经出示过的东西再用到：头顶冒一句“出示：某某”，响一声，不用玩家再选。
func _auto_present(need: String) -> void:
	var defs: Dictionary = Game.person_defs if need.begins_with("person_") else Game.item_defs
	var item_name: String = tr(defs[need]["name"]) if defs.has(need) else ""
	Game.sfx("court_present", -2.0)
	Game.main.flash(Color.WHITE, 0.25, 0.4)
	Game.main.bubble(hero, tr("ui.presenting") + "：" + item_name, 2.2, 100.0)
	await get_tree().create_timer(0.7).timeout


## 换音乐：等现在这一段播完再接（硬切用 _cut）。
func _bgm(id: String) -> void:
	_music = id
	if id != "":
		_wind_off()
	Game.main.queue_bgm(id)


## 音乐停了以后空荡荡的大厅里那一点风声（audio/sfx/wind_hall.wav，tools/sfx/wind_build.py 合成的）。
## 循环播：公用的那份声音资源不能改，先复制一份再设循环。音乐一回来就淡掉。
func _wind_on() -> void:
	if _wind != null:
		return
	var s := Sfx.stream("wind_hall")
	if s == null:
		return
	s = s.duplicate()
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	_wind = AudioStreamPlayer.new()
	_wind.stream = s
	_wind.volume_db = -50.0
	add_child(_wind)
	_wind.play()
	create_tween().tween_property(_wind, ^"volume_db", WIND_DB, 2.0)


func _wind_off() -> void:
	if _wind == null:
		return
	var w := _wind
	_wind = null
	var tw := create_tween()
	tw.tween_property(w, ^"volume_db", -50.0, 1.5)
	tw.tween_callback(w.queue_free)


## 音乐骤停，或者马上换成另一段。
func _cut(id := "") -> void:
	_music = id
	if id != "":
		_wind_off()
	Game.main.play_bgm(id)


# ---------------------------------------------------------------- 每一句的演出

func _has_before(id: String) -> bool:
	return Story.lines[id].get("claim", false) or id in ["d0_01", "d0_13", "d1_01", "d2_09", "d3_22", "d4_09", "d4_16", "d5_09", "d6_16", "d7_01", "d7_04", "d7_07", "d7_11"]


func _has_after(id: String) -> bool:
	return id in ["d0_16", "d2_02", "d2_09", "d4_04", "d4_13", "d5_10", "d5_21", "d5_25", "d6_01", "d6_05", "d7_01", "d7_04", "s6_11"]


func _before(id: String) -> void:
	var box := Game.main.dialogue
	# 文案表里标了“红字”的句子：整句是红的
	if CLAIMS_ON and Story.lines[id].get("claim", false):
		box.tint_once = CLAIM_RED
		_claim_hint = not Game.flag("hint.claim")
		Game.set_flag("hint.claim")
	match id:
		"d0_01":
			_bgm("judgment_a")
		"d0_13":
			# 白手套悬空飞起，落进她掌心
			_glove_rise()
		"d1_01":
			# 传单不用玩家选：维恩自己亮出来开场。
			await _auto_present("item_02")
		"d2_09":
			# 哪句是红字看文案表（现在是 d2_10），这里只管震一下。
			Game.main.shake(2.0, 0.4)
		"d3_22":
			# 一级微漏：她说着说着，打字音变成了帕特的铅笔声。
			box.voice_once = Art.voice("帕特")
		"d4_09":
			# 二级显形：名字牌闪成“米娅”，打字音也变了。
			# 名字牌和话里的人称同一刻变、同一刻变回去
			box.voice_once = Art.voice("米娅")
			box.slip_name_once = tr(Story.lines["s3_32"]["name"])
		"d4_16":
			_bgm("judgment_b")
		"d5_09":
			# 三级决堤：名字牌在她和“诺亚”之间乱跳，画面一阵一阵发红。
			box.voice_once = Art.voice("诺亚")
			box.slip_name_once = tr(Story.lines["s3_45"]["name"])
			# 画面发红在 _on_line 里：等这一句真的开始说了才闪
		"d6_16":
			# 彻底崩溃：名字牌和她嘴里的人称全都乱跳。音乐一刀切掉，大厅里只剩一点风声
			box.chaos_once = true
			_cut()
			_wind_on()
		"d7_01":
			box.chaos_once = true
		"d7_04":
			await _window_breaks()
		"d7_07":
			await _raise_scepter()
		"d7_11":
			_scepter_rays()


## 白手套（美术总包 OB25，11/27）：出示以后，d0_07“他抽出白手套向前一掷”的时候扔出去，落在高台前的石阶上；
## d0_13“白手套悬空飞起，落进她掌心”的时候飞进拉普拉斯手里。
## 扔出去的时候一路翻着飞（伸直、掌心翻过来、手指收拢三帧轮着），落地换“落下”那一帧，留在石阶上。
var _glove: Sprite2D
const GLOVE_FRAMES := ["extended_flight", "palm_roll", "folded_fingers"]


func _glove_throw() -> void:
	if _glove != null:
		return
	_glove = Sprite2D.new()
	_glove.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glove.scale = Vector2(2, 2)
	_glove.z_index = 20
	add_child(_glove)
	var from := hero.position + Vector2(10.0 * (1.0 if hero.position.x < LAPLACE_POS.x else -1.0), -60.0)
	var to := Vector2(LAPLACE_POS.x - 46.0, floor_y() - 8.0)
	Game.sfx("glove_throw", -6.0)
	var dur := 0.75
	var t := 0.0
	while t < dur and is_instance_valid(_glove):
		var k := t / dur
		_glove.position = from.lerp(to, k) + Vector2(0, -90.0 * 4.0 * k * (1.0 - k))
		_glove.texture = Art.tex("fx/court/glove_%s.png" % GLOVE_FRAMES[int(t * 14.0) % 3])
		_glove.rotation = k * TAU * 1.5
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(_glove):
		_glove.position = to
		_glove.rotation = 0.0
		_glove.texture = Art.tex("fx/court/glove_landed.png")
		Game.main.play_sfx("cloth_rise", -10.0, 0.8)


func _glove_rise() -> void:
	if _glove == null:
		return
	var g := _glove
	_glove = null
	var palm := LAPLACE_POS + Vector2(-22.0, -40.0)
	var tw := create_tween()
	# 先从石阶上慢慢飘起，再一下子射进她手里
	tw.tween_property(g, ^"position:y", g.position.y - 30.0, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: g.texture = Art.tex("fx/court/glove_extended_flight.png"))
	tw.tween_property(g, ^"position", palm, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		g.texture = Art.tex("fx/court/glove_folded_fingers.png")
		Game.main.shake(1.5, 0.12))
	tw.tween_property(g, ^"modulate:a", 0.0, 0.35).set_delay(0.25)
	tw.tween_callback(g.queue_free)


func _after(id: String) -> void:
	match id:
		"d0_16":
			# 白手套接下了：上下压黑边，法庭正式开始。
			Game.main.letterbox(true)
			Game.sfx("glove_throw", -2.0)
		"d2_09":
			_bgm("judgment_b")
		"d2_02":
			_project_plaza()
		"d4_04":
			_shake_projection()
		"d4_13":
			# 被她反杀：音乐压下来。
			_bgm("judgment_break")
		"d5_10":
			Game.main.flash(Color.WHITE, 0.3, 0.4)
		"d5_21":
			# 世界裂了一下：裂纹闪出来，一两秒后退掉（不一直挡着画面）；墙上的投影也灭了。
			# 先裂开，幻象才跟着没掉
			await _crack(1)
			Game.main.flash(Color.WHITE, 0.5, 0.35)
			_end_projection()
			for c in _cracks:
				var tw := create_tween()
				tw.tween_interval(1.2)
				tw.tween_property(c, ^"modulate:a", 0.0, 1.0)
				tw.tween_callback(c.queue_free)
			_cracks.clear()
		"d5_25":
			# 诛心之问之前：音乐一刀切掉。
			_cut()
		"d6_01":
			_bgm("judgment_a")
		"d6_05":
			_bgm("judgment_break")
		"d7_01":
			# 她崩溃了：黑影从高台后面漫开，吞掉石砖和月光，把维恩往里拖。
			_darkness_spreads()
		"d7_04":
			await _asta_lands()
			# 落地以后，会长的立绘换成执法者的样子（原来挂在 d7_05 上，那一句文案里删了）
			Art.pt_override["会长"] = "执法者"
		"s6_11":
			pass


func _special(id: String) -> void:
	match id:
		"d5_28":
			await _the_question()
		"s6_09":
			await _the_spell()


# ---------------------------------------------------------------- 广场投影（d2_02）

## 拉普拉斯抬手：大厅的墙上映出阿卡迪亚晴朗的广场。像一束投影打在墙上，半透明，微微闪。
func _project_plaza() -> void:
	if _projection != null or Art.tex("bg/bg_plaza_back.png") == null:
		return
	# 整个大厅变成阿卡迪亚的广场：广场的背景盖在大厅上面（地面线对齐到大厅的地面），
	# 两边的黑袍人全部消失，只剩维恩和飘在半空的她。
	var k := floor_y() / Art.ground_y
	_projection = Art.make_bg("plaza", 1536.0, true, false)
	_projection.scale = Vector2(k, k)
	_projection.position = Vector2(PLAZA_X, 0.0)
	_projection.z_index = -95
	# 地面还是大厅自己的地面：广场只盖地面线以上。（背景是分层的，图在 Planes 下面。）
	var order := {&"far": -34, &"midfar": -33, &"mid": -32}
	for sp: Sprite2D in _projection.find_children("*", "Sprite2D", true, false):
		if sp.name == &"fg":
			# 广场的虚化前景会挡在人前面：幻象里不要
			sp.visible = false
			continue
		# 广场的每一层都排在大厅的远景、中景上面（不然广场的拱窗里会透出大厅的彩窗），人物下面
		sp.z_as_relative = false
		sp.z_index = order.get(sp.name, -32)
		sp.region_enabled = true
		sp.region_rect = Rect2(0, 0, sp.texture.get_width(), Art.ground_y - sp.position.y)
	_projection.modulate.a = 0.0
	add_child(_projection)
	# 四周一圈幻象式的模糊和暖雾
	_haze = ColorRect.new()
	_haze.size = Vector2(Main.VIEW.x, floor_y() + 22.0)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 盖在广场的中景上面、人物下面
	_haze.z_index = -31
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://shaders/illusion.gdshader")
	hm.set_shader_parameter(&"amount", 0.0)
	_haze.material = hm
	add_child(_haze)
	Game.sfx("bell_mind", -8.0)
	Game.main.flash(Color(1.0, 0.95, 0.8), 0.9, 0.55)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_projection, ^"modulate:a", 1.0, 0.9)
	tw.tween_property(hm, ^"shader_parameter/amount", 1.0, 0.9)
	for e in _crowd():
		tw.tween_property(e, ^"modulate:a", 0.0, 0.6)
	_show_witch_whole(true)
	_court_lamps(false)
	await tw.finished


## 大厅自己的灯（彩窗的光）：幻象里关掉，免得照到广场的墙上。大厅的背景不藏，地面要留着。
func _court_lamps(on: bool) -> void:
	for c in _bg[Game.MIND].get_children():
		if c is Lamp:
			c.visible = on


## 两边的黑袍人。
func _crowd() -> Array:
	return entities().filter(func(e: Entity) -> bool: return e.id.begins_with("crowd_"))


## 幻象里没有高台：她直接站在维恩面前；幻象破了再回到长案后面。
func _show_witch_whole(on: bool) -> void:
	var w := entity("laplace")
	for c in w.get_children():
		if c is CharSprite:
			c.hide_bottom(0.0 if on else (LAPLACE_POS.y - DESK_TOP) / char_factor)
	# 对决：她和维恩关于画面正中对称站。
	w.position = Vector2(width - WREN_X, floor_y()) if on else LAPLACE_POS
	w.face(-1)


## 幻象不稳了：像信号不良，广场忽然变得半透明、左右错开一点，抖几下又稳住。画面不来回切。
func _shake_projection() -> void:
	if _projection == null:
		return
	Game.main.shake(2.0, 0.4)
	Game.sfx("signal_glitch", -8.0)
	var hm := _haze.material as ShaderMaterial
	var home := _projection.position.x
	for i in 14:
		var a := randf_range(0.42, 0.9)
		_projection.modulate.a = a
		_projection.position.x = home + randf_range(-3.0, 3.0)
		hm.set_shader_parameter(&"amount", a)
		await get_tree().create_timer(randf_range(0.04, 0.09)).timeout
		if _projection == null:
			return
	_projection.position.x = home
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_projection, ^"modulate:a", 1.0, 0.25)
	tw.tween_property(hm, ^"shader_parameter/amount", 1.0, 0.25)


## 幻象被打破：广场一下子没了，回到大厅，黑袍人还站在原地。
func _end_projection() -> void:
	if _projection == null:
		return
	var p := _projection
	_projection = null
	_court_lamps(true)
	Game.sfx("glass_shatter", -12.0)
	p.queue_free()
	if _haze:
		_haze.queue_free()
		_haze = null
	_show_witch_whole(false)
	for e in _crowd():
		e.modulate.a = 1.0


## 过一会儿让名字牌闪成另一个人的名字（name_from：借哪一句台词的说话人名字）。
func _glitch_name_later(name_from: String, delay: float, times: int) -> void:
	var key: String = Story.lines[name_from]["name"]
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		Game.main.dialogue.glitch_name(tr(key), times))


# ---------------------------------------------------------------- 裂纹

## 世界裂了一下：正中闪出几道细裂纹，随即退掉。
func _crack(_n: int) -> void:
	var fx := Shatter.new()
	Game.main.ui_root().add_child(fx)
	Game.main.play_sfx("crack_small", -10.0, 0.85)
	Game.main.shake(2.5, 0.3)
	await fx.grow(0.4, 0.5)
	fx.fade_lines(1.6)
	await get_tree().create_timer(0.5).timeout


# ---------------------------------------------------------------- 诛心之问（d5_28）

## 破折号之前的话照常说；破折号一过，全场掉进纯黑，三拍弹字，停一秒，碎屏。
func _the_question() -> void:
	# 停顿记号只给对话框用，黑屏上不能露出来
	var text := tr("d5_28").replace(DialogueBox.PAUSE_TAG, "")
	var cut := text.find("——")
	var lead := text.substr(0, cut + 2) if cut >= 0 else ""
	var ask := text.substr(cut + 2) if cut >= 0 else text
	# 英文没有这些标点和字：台词里用竖线标出在哪里断。第一段照常在对话框里说，后面每段是黑屏上的一拍
	var segs := text.split("|", false) if text.contains("|") else PackedStringArray()
	if not segs.is_empty():
		lead = segs[0].strip_edges()
	if lead != "":
		Game.main.dialogue.text_once = lead
		await Story.play_ids(["d5_28"])
	# 三拍：称呼 / 前半句 / 后半句
	var beats: Array[String] = []
	var comma := ask.find("，")
	if comma >= 0:
		beats.append(ask.substr(0, comma + 1))
		ask = ask.substr(comma + 1)
	var mid := ask.find("自己")
	if mid <= 0:
		mid = ask.length() / 2
	beats.append(_spaced(ask.substr(0, mid)))
	beats.append(_spaced(ask.substr(mid)))
	if not segs.is_empty():
		beats.clear()
		for i in range(1, segs.size()):
			beats.append(segs[i].strip_edges())

	Game.busy_cutscene = true
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	Game.main.ui_root().add_child(black)
	Game.sfx("tinnitus", -14.0)
	var holds := [0.6, 0.8, 1.2]
	var label: Label = null
	for i in beats.size():
		await get_tree().create_timer(0.35).timeout
		if label:
			label.queue_free()
		label = Label.new()
		label.text = beats[i]
		label.add_theme_font_size_override(&"font_size", 24 if i < beats.size() - 1 else 36)
		label.add_theme_color_override(&"font_color", Color(0.95, 0.95, 0.97) if i < beats.size() - 1 else Color(1.0, 0.9, 0.88))
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		black.add_child(label)
		Game.sfx("heartbeat_one", -4.0 + i * 2.0)
		await get_tree().create_timer(holds[mini(i, holds.size() - 1)]).timeout
	# 最后一问之后锁住一秒，什么都按不了
	await get_tree().create_timer(1.0).timeout
	# 碎屏
	Game.sfx("glass_shatter", 0.0)
	Game.sfx("shatter_heavy", -2.0)
	Game.main.flash(Color.WHITE, 0.7, 1.0)
	Game.main.shake(10.0, 0.8)
	black.queue_free()
	Game.busy_cutscene = false
	_cut("judgment_b")
	await get_tree().create_timer(0.5).timeout


func _spaced(s: String) -> String:
	var out := ""
	for i in s.length():
		out += s[i] + (" " if i < s.length() - 1 else "")
	return out


# ---------------------------------------------------------------- 黑影（d7_01–03）

## 黑影从高台漫开：一大团边缘翻涌的黑，越涨越大，几道触手伸向维恩，把他一点点拖过去；大厅里别的人都被吞没。
func _darkness_spreads() -> void:
	_dark = ColorRect.new()
	_dark.size = Main.VIEW
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.z_index = 45
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/darkness.gdshader")
	m.set_shader_parameter(&"src", LAPLACE_POS + Vector2(0, -10))
	_dark.material = m
	add_child(_dark)
	_dark_r = 0.0
	_light_r = 0.0
	# 她崩溃、黑暗漫开：音乐停掉，只剩黑影的声音
	_cut()
	Game.sfx("shadow_surge", 0.0)
	Game.main.shake(5.0, 1.2)
	# 她自己留在黑暗深处，只剩一个轮廓
	var w := entity("laplace")
	w.z_index = 47
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, ^"_dark_r", 860.0, 5.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_ambient, ^"color", Color(0.5, 0.45, 0.62), 3.0)
	tw.tween_property(w, ^"modulate", Color(0.34, 0.27, 0.46), 2.0)
	# 维恩站在原地被黑暗吞进去（不往前滑，策划 11/27）
	tw.tween_property(hero, ^"modulate", Color(0.45, 0.42, 0.55), 3.0).set_delay(1.0)


func _dark_param(key: StringName, v: Variant) -> void:
	if _dark:
		(_dark.material as ShaderMaterial).set_shader_parameter(key, v)


func _process(_delta: float) -> void:
	if has_node(^"ScepterRays"):
		get_node(^"ScepterRays").queue_redraw()
	# 会长出现在窗口、跳下来：光一直罩着她
	if _light_follow:
		_light_pos = entity("asta").position + Vector2(0, -52.0)
	# 被压住的黑暗在光里一下一下地挣
	if _held_r > 0.0:
		var t := Time.get_ticks_msec() / 1000.0
		_dark_r = _held_r + sin(t * 5.0) * 4.0 + sin(t * 13.0) * 2.0
	if _pinned:
		entity("laplace").position = LAPLACE_POS + Vector2(randf_range(-1.0, 1.0), 0.0)


# ---------------------------------------------------------------- 破窗和会长入场（d7_04–05）

## 玻璃爆裂：一道冷光劈开黑暗，碎玻璃往下掉，干扰器砸在地上；黑影被切开一道口子。
func _window_breaks() -> void:
	_cut()
	await get_tree().create_timer(0.6).timeout
	Game.sfx("glass_shatter", 3.0)
	Game.sfx("shatter_heavy", 1.0)
	Game.main.flash(Color(0.85, 0.92, 1.0), 1.0, 1.0)
	Game.main.shake(11.0, 1.0)
	set_bg(Game.MIND, "court_broken")
	_glass_shards()
	# 破窗灌进来的冷光把黑暗切开一道口子：光柱罩住窗下那一块，别处还是黑的
	_light_pos = Vector2(WINDOW_X, 98.0)
	_dark_param(&"light_col", Color(0.7, 0.85, 1.0))
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, ^"_light_r", 84.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_ambient, ^"color", Color(0.62, 0.7, 0.92), 0.5)
	tw.tween_property(hero, ^"modulate", Color.WHITE, 0.6)
	await get_tree().create_timer(0.5).timeout
	Game.sfx("jammer_arc", -2.0)
	Game.main.shake(4.0, 0.3)
	await get_tree().create_timer(0.8).timeout


## 碎玻璃：从第三扇窗往下撒。
func _glass_shards() -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(WINDOW_X, 96.0)
	p.amount = 70
	p.lifetime = 1.6
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector2(-0.3, -0.4)
	p.spread = 70.0
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 240.0
	p.gravity = Vector2(0, 520.0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.5
	p.color = Color(0.8, 0.9, 1.0, 0.9)
	p.z_index = 50
	add_child(p)
	p.emitting = true
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


## 会长入场：先是窗口里一个背光的身影，停一拍；然后纵身跃下，落在大厅中央，一圈尘土，黑影被彻底震散。
## 停几秒，等玻璃声落下，带脚步声的那段音乐才进。
func _asta_lands() -> void:
	var a := entity("asta")
	var from := Vector2(WINDOW_X, 150.0)
	a.enabled = true
	a.position = from
	a.z_index = 46
	a.face(-1)
	# 背光的剪影：站在破窗口，风雨从身后灌进来
	a.modulate = Color(0.08, 0.1, 0.16, 0.0)
	create_tween().tween_property(a, ^"modulate:a", 1.0, 0.5)
	# 她一出现，光就跟着她：先是窗口那一圈金色
	_dark_param(&"light_col", Color(1.0, 0.8, 0.4))
	_light_follow = true
	create_tween().tween_property(self, ^"_light_r", 96.0, 0.5)
	Game.sfx("thunder", -8.0)
	Game.main.flash(Color(0.85, 0.92, 1.0), 0.5, 0.45)
	await get_tree().create_timer(1.8).timeout
	# 跃下：先微微下蹲蓄力，再沿一道弧线落下来
	var squat := create_tween()
	squat.tween_property(a, ^"scale:y", char_factor * 0.82, 0.18)
	squat.tween_property(a, ^"scale:y", char_factor, 0.08)
	await squat.finished
	Game.sfx("whoosh", -10.0)
	var land := Vector2(WINDOW_X - 36.0, floor_y())
	var fall := create_tween().set_parallel(true)
	fall.tween_property(a, ^"position:x", land.x, 0.95)
	fall.tween_property(a, ^"position:y", from.y - 34.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(a, ^"position:y", land.y, 0.65).set_delay(0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(a, ^"modulate", Color.WHITE, 0.9)
	await fall.finished
	# 落地：压低身子，尘土一圈，大厅一震。光跟到她的权杖上：一小圈金色的光，罩住她和维恩
	a.z_index = 0
	Game.sfx("president_land", 3.0)
	Game.main.shake(10.0, 0.6)
	Game.main.flash(Color.WHITE, 0.4, 0.5)
	_dust(land)
	var crouch := create_tween()
	crouch.tween_property(a, ^"scale:y", char_factor * 0.7, 0.06)
	crouch.tween_interval(0.5)
	crouch.tween_property(a, ^"scale:y", char_factor, 0.35)
	var clear := create_tween().set_parallel(true)
	# 落地的一瞬间，光猛地撑开，把维恩周围的黑暗清空
	_light_follow = false
	clear.tween_property(self, ^"_light_pos", Vector2((land.x + WREN_X) * 0.5, floor_y() - 62.0), 0.35)
	clear.tween_property(self, ^"_light_r", 196.0, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	clear.tween_property(_ambient, ^"color", Color(0.7, 0.68, 0.78), 0.7)
	clear.tween_property(hero, ^"modulate", Color.WHITE, 1.0)
	await crouch.finished
	a.face(1)
	await get_tree().create_timer(2.2).timeout
	_cut("judgment_entrance")


## 权杖顶端（天平那一头）在场景里的位置。
func _scepter_tip() -> Vector2:
	return entity("asta").position + Vector2(-28.0, -112.0)


## d7_07：她把权杖高高举起。漫了满场的黑暗被光箍住，一路压回高台那边，缩成魔女身边的一团。
func _raise_scepter() -> void:
	var a := entity("asta")
	var lift := create_tween()
	lift.tween_property(a, ^"position:y", floor_y() - 7.0, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await lift.finished
	Game.sfx("lock_engage", 2.0)
	_shimmer()
	Game.main.flash(Color(1.0, 0.86, 0.45), 0.35, 0.4)
	Game.main.shake(4.0, 0.3)
	_gold_ring(_scepter_tip() + Vector2(0, -7.0))
	_star(true)
	var press := create_tween().set_parallel(true)
	press.tween_method(func(v: float) -> void: _dark_param(&"held", v), 0.0, 1.0, 0.35)
	press.tween_property(self, ^"_dark_r", 205.0, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	press.tween_property(_ambient, ^"color", Color(0.92, 0.9, 0.86), 1.2)
	for e in entities():
		if e.id.begins_with("crowd_"):
			press.tween_property(e, ^"modulate:a", 1.0, 1.2)
	await press.finished
	await create_tween().tween_property(a, ^"position:y", floor_y(), 0.4).finished
	_held_r = _dark_r


## 权杖的光线声。这条声音有 30 秒长，记下来，念口令的时候要掐掉（见 _shimmer_off）。
func _shimmer() -> void:
	var p := Game.main.play_sfx("mind_shimmer", -6.0)
	if p:
		_shimmers.append(p)


func _shimmer_off() -> void:
	for p in _shimmers:
		if is_instance_valid(p):
			var tw := p.create_tween()
			tw.tween_property(p, ^"volume_db", -60.0, 0.6)
			tw.tween_callback(p.queue_free)
	_shimmers.clear()


## 从某一点荡开的一圈金色的环。
func _gold_ring(at: Vector2) -> void:
	var ring := Node2D.new()
	ring.position = at
	ring.z_index = 50
	var state := {"r": 4.0, "a": 1.0}
	ring.draw.connect(func() -> void:
		ring.draw_arc(Vector2.ZERO, state["r"], 0.0, TAU, 64, Color(1.0, 0.85, 0.45, state["a"]), 2.0))
	add_child(ring)
	var tw := create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void:
		state["r"] = v
		ring.queue_redraw(), 4.0, 420.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(v: float) -> void: state["a"] = v, 1.0, 0.0, 0.9)
	tw.chain().tween_callback(ring.queue_free)


## 权杖顶上的那一点光：一颗慢慢转的星芒；压制魔女的时候，从它上面伸出几道细细的光，钉在那团黑暗上。
func _star(on: bool) -> void:
	if has_node(^"ScepterRays"):
		if not on:
			get_node(^"ScepterRays").queue_free()
		return
	if not on:
		return
	var rays := Node2D.new()
	rays.name = "ScepterRays"
	rays.position = _scepter_tip()
	rays.z_index = 48
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	rays.material = m
	rays.draw.connect(func() -> void:
		var t := Time.get_ticks_msec() / 1000.0
		var k := 1.0 + (0.5 if _pinned else 0.0)
		for i in 8:
			var ang := TAU * i / 8.0 + t * 0.3
			var len := (22.0 if i % 2 == 0 else 12.0) * k + 4.0 * sin(t * 3.0 + i * 1.7)
			var d := Vector2.from_angle(ang)
			var n := d.orthogonal() * 1.6
			rays.draw_colored_polygon(PackedVector2Array([n, d * len, -n]), Color(1.0, 0.84, 0.45, 0.7))
		rays.draw_circle(Vector2.ZERO, 3.5 + sin(t * 6.0) * 0.8, Color(1.0, 0.96, 0.8, 0.95))
		if _pinned:
			# 几道光钉在黑暗的表面上：从杖顶到那团黑暗朝这边的一侧
			var core := LAPLACE_POS + Vector2(0, -10) - rays.position
			for j in 4:
				var aim := core + Vector2(0, (j - 1.5) * 34.0)
				var hit := aim - aim.normalized() * (_dark_r * 0.82)
				rays.draw_line(Vector2.ZERO, hit, Color(1.0, 0.82, 0.42, 0.28 + 0.12 * sin(t * 7.0 + j)), 1.0)
				rays.draw_circle(hit, 2.0 + sin(t * 9.0 + j * 2.0), Color(1.0, 0.92, 0.7, 0.9)))
	add_child(rays)
	rays.add_child(Lamp.make({"x": 0, "y": 0, "r": 80, "color": [1.0, 0.82, 0.45], "power": 0.9}, 1.0, false))


## d7_11：权杖的光越收越紧，把那团黑暗又压小一圈；她被困在里面，动弹不得。
func _scepter_rays() -> void:
	_star(true)
	get_node(^"ScepterRays").position = _scepter_tip()
	_shimmer()
	Game.main.flash(Color(1.0, 0.86, 0.45), 0.3, 0.3)
	_pinned = true
	if _dark:
		var from := _held_r if _held_r > 0.0 else _dark_r
		_held_r = 0.0
		_dark_r = from
		await create_tween().tween_property(self, ^"_dark_r", 132.0, 1.6).set_ease(Tween.EASE_OUT).finished
		_held_r = 132.0


## 落地扬起的一圈尘土。
func _dust(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = 36
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector2(0, -0.25)
	p.spread = 85.0
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 150.0
	p.gravity = Vector2(0, 60.0)
	p.damping_min = 120.0
	p.damping_max = 200.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 5.0
	p.color = Color(0.8, 0.82, 0.9, 0.5)
	p.z_index = 20
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- 四句口令（s6_09）

## 先黑屏。口令一句一句打在屏幕正中，玩家点那行字（或者按 E）：每点一句，斜着劈下一刀，四句四个方向，刀痕留在画面上。
## 四句念完是最后一句，拆成两段：“……幻想剧——”打完停住，再点一下，才出“到此为止”，
## 两个感叹号一砸出来，不用再点：黑幕退掉，裂纹从正中爬满画面，整个画面碎成一片片掉下去，露出现实。
func _the_spell() -> void:
	var text := tr("s6_09")
	# 英文一句有二十来个字母，中文一句三四个字：出字的间隔按比例缩短，每句用的时间才差不多
	var pace := 0.22 if Main.english() else 1.0
	var cut := text.find("——")
	var chant := text.substr(0, cut) if cut >= 0 else text
	var rest := text.substr(cut + 2) if cut >= 0 else ""
	var parts: Array[String] = []
	for p in chant.replace("。", "").split("，", false):
		parts.append(p.strip_edges())
	# 收尾那一句拆成前后两段；感叹号最后一起砸出来
	var comma := rest.find("，")
	var first := rest.substr(0, comma) + "——" if comma >= 0 else ""
	var second := rest.substr(comma + 1) if comma >= 0 else rest
	if text.contains("|"):
		# 英文没有这些标点：台词里用竖线标出在哪里断。最后两段是收尾那一句的前后两半，前面每段是一句口令
		var segs := text.split("|", false)
		parts.clear()
		for i in maxi(segs.size() - 2, 0):
			parts.append(segs[i].strip_edges())
		first = segs[segs.size() - 2].strip_edges() + "—" if segs.size() >= 2 else ""
		second = segs[segs.size() - 1].strip_edges() if segs.size() >= 1 else ""
	var marks := ""
	while second.ends_with("！") or second.ends_with("!"):
		marks += second.right(1)
		second = second.left(-1)
	Game.busy_cutscene = true
	_cut()
	_shimmer_off()
	var ui := Game.main.ui_root()
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	await create_tween().tween_property(black, ^"color:a", 1.0, 0.8).finished
	# 全黑以后先静一秒，字再出来
	await get_tree().create_timer(1.0).timeout
	var label := Label.new()
	label.add_theme_font_size_override(&"font_size", 36)
	label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.84))
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(label)
	# 刀痕画在字的上面
	var cuts: Array = []
	var slashes := Control.new()
	slashes.set_anchors_preset(Control.PRESET_FULL_RECT)
	slashes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 劈完不留痕迹：只画划过去的那一道光
	slashes.draw.connect(func() -> void:
		for c: Dictionary in cuts:
			var tip: Vector2 = (c["a"] as Vector2).lerp(c["b"], c["p"])
			var g: float = c["glow"]
			if g > 0.0:
				slashes.draw_line(c["a"], tip, Color(0.8, 0.9, 1.0, 0.22 * g), 11.0)
				slashes.draw_line(c["a"], tip, Color(1, 1, 1, g), 3.0))
	ui.add_child(slashes)
	for i in parts.size():
		await _type_center(label, parts[i], 0.2 * pace, true)
		await get_tree().create_timer(0.5).timeout
		await _wait_chant(ui, parts[i].length() * 36.0)
		# 一刀
		_slash(slashes, cuts, i)
		Game.main.play_sfx("blade_swing", -2.0, 0.94 + i * 0.04)
		Game.sfx("spell_bell_%d" % (i + 1), -13.0)
		Game.main.shake(1.5, 0.15)
		await get_tree().create_timer(1.3).timeout
		await create_tween().tween_property(label, ^"modulate:a", 0.0, 0.6).finished
		# 句与句之间留一段安静，越往后越长
		await get_tree().create_timer(0.6 + i * 0.25).timeout
	# 最后一句：拆成两段
	if second != "":
		label.add_theme_font_size_override(&"font_size", 24)
		await get_tree().create_timer(1.0).timeout
		if first != "":
			await _type_center(label, first, 0.16 * pace, true)
			await get_tree().create_timer(0.4).timeout
			await _wait_chant(ui, first.length() * 24.0)
			await create_tween().tween_property(label, ^"modulate:a", 0.0, 0.35).finished
			await get_tree().create_timer(0.7).timeout
		label.add_theme_font_size_override(&"font_size", 36)
		await _type_center(label, second, 0.22 * pace, true)
		await get_tree().create_timer(0.35).timeout
		# 两个感叹号一起砸出来
		label.text = second + marks
		label.visible_ratio = 1.0
		Game.sfx("slam", -8.0)
		Game.main.shake(3.5, 0.25)
		await get_tree().create_timer(0.7).timeout
	# 不用再点：字退掉，黑幕退掉，阿卡迪亚的大厅还在眼前……
	create_tween().tween_property(label, ^"modulate:a", 0.0, 0.3)
	await create_tween().tween_property(black, ^"color:a", 0.0, 0.5).finished
	label.queue_free()
	black.queue_free()
	slashes.queue_free()
	await get_tree().create_timer(0.4).timeout
	# ……刚才劈过的那几刀的位置，重新裂开
	var fx := Shatter.new()
	# 碎得细：几刀切出来的大块再裂成一百多片
	fx.minor = 110
	for c: Dictionary in cuts:
		fx.cuts.append([c["a"], c["b"]])
	ui.add_child(fx)
	Game.main.play_sfx("crack_big", -8.0, 0.9)
	await fx.grow(1.2, 1.0)
	await get_tree().create_timer(0.7).timeout
	# 把这一刻的画面（连同裂纹）拍下来贴在碎块上，底下换成现实；碎块垂直、缓慢地落下去，没有声音
	await fx.capture()
	_to_reality()
	_falling_fragments()
	Game.sfx("glass_shatter", -8.0)
	await fx.burst(5.5)
	Game.busy_cutscene = false
	await _void_falls()
	# 碎掉以后不放音乐：一直静到走进她的内心（回忆场景自己的音乐）
	Game.set_flag("seen.s6_09")


## 世界碎成碎片的声音：不是一声炸响，是一片片细碎的玻璃陆续松脱、落下去。
func _shard_sounds(seconds: float) -> void:
	Game.main.play_sfx("glass_shatter", -9.0, 1.3)
	for i in 26:
		var at := 0.3 + seconds * pow(randf(), 0.8)
		var snd := "fragment_break" if i % 3 else "glass_shatter"
		var pitch := randf_range(1.35, 2.1)
		var db := randf_range(-24.0, -15.0)
		get_tree().create_timer(at).timeout.connect(func() -> void:
			Game.main.play_sfx(snd, db, pitch))


## 等玩家点一下鼠标（画面上哪里都行），或者按 E / 空格 / 回车。
func _wait_chant(_ui: Control, _text_w: float) -> void:
	while true:
		await get_tree().process_frame
		if Input.is_action_just_pressed(&"interact") or Input.is_action_just_pressed(&"jump") \
				or Input.is_action_just_pressed(&"advance") or Input.is_action_just_pressed(&"ui_accept"):
			break
		var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if down and not _mouse_was_down:
			_mouse_was_down = true
			break
		_mouse_was_down = down
	Game.main.clear_hint()


## 斜着劈一刀：一道白光从屏幕一头划到另一头，亮一下就没了，不留痕迹。
## 角度每次随机（不横不竖，和上一刀方向相反），位置在画面中间附近、但不都过正中。
func _slash(layer: Control, cuts: Array, n: int) -> void:
	var deg := randf_range(22.0, 68.0) * (1.0 if n % 2 == 0 else -1.0) * _slash_sign
	var dir := Vector2.from_angle(deg_to_rad(deg))
	var mid := Main.VIEW * 0.5 + Vector2(randf_range(-110.0, 110.0), randf_range(-55.0, 55.0))
	var c := {"a": mid - dir * 620.0, "b": mid + dir * 620.0, "p": 0.0, "glow": 1.0}
	if randf() < 0.5:
		c = {"a": c["b"], "b": c["a"], "p": 0.0, "glow": 1.0}
	cuts.append(c)
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		c["p"] = v
		if is_instance_valid(layer):
			layer.queue_redraw(), 0.0, 1.0, 0.1)
	tw.tween_method(func(v: float) -> void:
		c["glow"] = v
		if is_instance_valid(layer):
			layer.queue_redraw(), 1.0, 0.0, 0.55)


## 在屏幕正中一个字一个字打出来。
## chorus = 口令：每个字是好几个人的声音错开一点一起响（被她吞下去的那些人一起在念），底下垫一声沉的。
func _type_center(label: Label, text: String, per_char: float, chorus := false) -> void:
	label.text = text
	label.visible_characters = 0
	label.modulate.a = 1.0
	for c in text.length():
		label.visible_characters = c + 1
		# chorus = 最后的咒语：不出打字音，安静地出字
		if not chorus:
			Game.sfx("type", -8.0)
		await get_tree().create_timer(per_char).timeout
	label.visible_ratio = 1.0


## 口令的一个字：几个人的打字音各自晚一点点、音高各不相同，不整齐，但是一起的。
func _chorus_hit() -> void:
	Game.main.play_sfx("stamp_%d" % randi_range(1, 4), -9.0, 0.55)
	for who: String in ["维恩", "帕特", "米娅", "诺亚", "艾琳", "会长"]:
		var v: Array = Art.voice(who)
		if v.is_empty():
			continue
		var snd: String = v[randi() % v.size()]
		var pitch := randf_range(0.72, 0.96)
		get_tree().create_timer(randf_range(0.0, 0.11)).timeout.connect(func() -> void:
			Game.main.play_sfx(snd, -13.0, pitch))


## 世界的碎片：阿卡迪亚碎掉以后，细小的碎片像雨一样慢慢往下落，落很久。
func _falling_fragments() -> void:
	if has_node(^"Fragments"):
		return
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var p := CPUParticles2D.new()
	p.name = "Fragments"
	p.texture = ImageTexture.create_from_image(img)
	p.amount = 90
	p.lifetime = 11.0
	p.preprocess = 0.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(width * 0.5 + 40.0, 6.0)
	p.position = Vector2(width * 0.5, -12.0)
	p.direction = Vector2(0.0, 1.0)
	p.spread = 0.0
	p.gravity = Vector2(0, 3.0)
	p.initial_velocity_min = 26.0
	p.initial_velocity_max = 58.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.5
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.93, 0.7, 0.0))
	grad.add_point(0.1, Color(1.0, 0.93, 0.7, 0.85))
	grad.add_point(0.6, Color(0.8, 0.88, 1.0, 0.6))
	grad.set_color(grad.get_point_count() - 1, Color(0.8, 0.88, 1.0, 0.0))
	p.color_ramp = grad
	p.z_index = 30
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)


## 魔女站过的高台上剩下一个世界的空洞，它从台上落下来，停在大厅的地面上方。
func _void_falls() -> void:
	var v := VoidHole.new()
	v.name = "VoidHole"
	v.position = LAPLACE_POS + Vector2(0, -30)
	v.scale = Vector2(0.2, 0.2)
	v.z_index = 5
	add_child(v)
	var tw := create_tween()
	tw.tween_property(v, ^"scale", Vector2.ONE, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	# 垂直、缓慢地落下去，没有声音
	tw.tween_property(v, ^"position:y", VOID_REST.y, 2.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	await tw.finished
	await get_tree().create_timer(0.8).timeout


## 回到现实的大厅：破了窗的旧图书馆，高台上的人不见了。
func _to_reality() -> void:
	for c in _cracks:
		c.queue_free()
	_cracks.clear()
	set_bg(Game.REAL, "hall_real_broken")
	Game.set_world(Game.REAL)
	apply_world(Game.REAL)
	_ambient.color = Color.WHITE
	_pinned = false
	_held_r = 0.0
	_light_follow = false
	_star(false)
	if _dark:
		_dark.queue_free()
		_dark = null
	entity("laplace").enabled = false
	# 回到现实：会长也换回校服（小人和立绘一起换）
	entity("asta").set_art("asta")
	Art.pt_override.erase("会长")
	Game.main.letterbox(false)


func _finish() -> void:
	Game.set_flag("court_done")
	_add_void_door()
	Art.pt_override.erase("会长")
	Game.segment = 7
	hero.frozen = false
	# 自动存档平时只在换场景时写：这里补一次，不然打完法庭就退出的话，“继续”要从法庭开头重打
	Game.main.autosave()
