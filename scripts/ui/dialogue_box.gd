class_name DialogueBox
extends Control
## 对话框：文字框的位置、大小、字的起点永远不变；立绘站在框后面的左侧，下半截被框挡住。
## 名字牌压在框的左上角；耳机里的话在名字牌左边加一个圆头像，其余都一样。
## 两个世界两种样式：现实是冷银色的档案框，阿卡迪亚是鎏金加莓紫（美术的 UI 切件，见 ui_skin.gd）。跟着主角实际所在的世界走。
## 字一个一个出，每个人都有打字音；一句太长自动分页。

signal _key(what: StringName)

## 文字框：固定在这里，不管有没有立绘。
const BOX := Rect2(44, 338, 680, 84)
const TEXT_PAD := Vector2(24, 14)
## 立绘左边缘的 x。
const PORTRAIT_X := 30.0
## 耳机头像的直径。
const AVATAR := 40.0
const MAX_LINES := 2
## 所有对话：同一个框里点一下接着出下一句，不清屏；一框最多攒这么多行，满了才换下一框。
const ACC_LINES := 3
## 哪几类话这样出（say 说话 / comm 耳机 / narr 旁白 / mono 独白）。想让某一类改回“一句一框”，从这里拿掉。
const ACC_KINDS := ["say", "comm", "narr", "mono"]
## 点一下只出一句话。省略号前面至少有这么多字，才把它当成一句的结尾。
const ELLIPSIS_MIN := 10
## 行距（像素字 12 高，行间留 5）。
const LINE_GAP := 5
const CHARS_PER_SEC := 24.0
## 英文：同一句话的字符数大约是中文的三倍，出字快这么多倍、每隔这么多个字符出一声打字音，
## 一句话打完的时间和打字音的疏密才和中文差不多。自动播放每个字符等的时间乘 EN_AUTO。
const EN_SPEED := 2.5
const EN_VOICE_EVERY := 5
const EN_AUTO := 0.4
const COLOR_SAY := Color(0.94, 0.94, 0.96)
const COLOR_MONO := Color(0.72, 0.8, 0.9)
const COLOR_NARR := Color(0.93, 0.88, 0.76)
## 一页在这些标点后面断开。
const BREAK_AFTER := "。！？…\n"
## 这些符号不能出现在一页的开头。
const NO_HEAD := "”’」』）。！？…，、—"
## 这些字符不出打字音。
## 台词里的 [停]：说到这里顿这么久再接着出字。分页之前先换成一个不显示的记号。
const PAUSE_TAG := "[停]"
## 口误：台词里写 {我>她}，先出一个红色的“我”，顿一下，再变成“她”（她嘴里说出了别人的人称，又改口）。
# 用私用区的字符，不能用控制字符：分页时会去掉每页开头的空白，控制字符会被一起去掉，页首的口误就丢了
const SLIP_MARK := "\uE002"
const SLIP_RED := Color(1.0, 0.3, 0.26)
## 口误的字亮多久才改口（秒）。
const SLIP_HOLD := 0.25
## 崩溃时乱跳：多久换一次。
const CHAOS_STEP := 0.07
## 乱跳用的字符。
const GARBLE := "▓▒░█▚▞◆◇※＃％＆？！§¤øÞ¿縺繧譁蝣"
## 英文里盖在 I 上面乱跳的字符：都是窄的，不会压到旁边的字母。
const GARBLE_EN := "#%&?!$@§¿ø"
## 会被乱跳盖掉的人称。
const PRONOUNS := "我她他你"
const PAUSE_MARK := "\u0001"
const PAUSE_TIME := 0.5
## 快进时每一页停多久（秒）。
const SKIP_STEP := 0.07
## 自动播放：一页出完以后等 基础时间 + 每个字的时间，再乘设置里的速度。
const AUTO_BASE := 1.1
const AUTO_PER_CHAR := 0.085
const SILENT := " \n，。！？…、—“”‘’（）「」.,!?;:'\"()-"
## 英文：这些缩写后面的句点不是一句的结尾。
const EN_ABBR := ["Mr.", "Mrs.", "Ms.", "Dr.", "St."]
## 英文：省略号（...）后面要另起一句，前面至少得说了这么多个字符。
const EN_ELLIPSIS_MIN := 40

var _portrait: TextureRect
var _avatar: TextureRect
## 耳机头像外面的一圈边框（试玩反馈 11/28：圆头像连个包边都没有）：外层深色、里层跟着对话框换现实银 / 阿卡迪亚金。
var _ring: Control
var _panel: Panel
var _name_bg: Panel
var _name: Label
var _text: Label
var _measure: Label
## 一页出完以后右下角一跳一跳的小记号（现实是三角，阿卡迪亚是星）：四帧，每帧 0.16 秒。
var _arrow: TextureRect
var _arrow_frames := {}
## 按钮栏现在用的是哪个世界的皮。
var _bar_world: StringName = &""
var _hint: Label
var _typing := false
var _shown := 0.0
var _can_present := false
var _t := 0.0
var _name_styles := {}
var _accent := Color.WHITE
## 下面三个只管接下来的一句，用完自动清掉（法庭的演出用）：
## 整句的颜色（红字断言）、打字音（她说着说着变成了别人的声音）、换一段文字（只说这一句的前半截 / 后半截）。
var tint_once := Color(0, 0, 0, 0)
## 下一句：名字牌和台词里的人称全部变成乱跳的乱码（她彻底崩溃了）。
var chaos_once := false
## 这一句里每次口误，名字牌同时闪成这个名字，改口时一起变回来（法庭上她说出别人的记忆）。
var slip_name_once := ""
var _slip_name := ""
var _slips_live := 0
var _chaos := false
var _chaos_left := 0.0
## 盖在台词上的小字：[{label, bg, pos, to, state, left}]。
var _marks: Array[Dictionary] = []
## 这一句里每个口误要改成什么字（按出现顺序）。
var _slip_to: Array[String] = []
## 口误说错的那个词（和 _slip_to 一一对应）。
var _slip_from: Array[String] = []
var _real_name := ""
var _name_real := ""
var voice_once: Array = []
var text_once := ""
var _voice: Array = []
var _voice_i := 0
var _voiced := 0
## 第几句了：每说一句加一。给还没跑完的演出用来判断“这一句是不是已经过去了”。
var _serial := 0
var _pauses: Array[int] = []
var _pause_left := 0.0
var _voice_db := -9.0
## 右上角的一排按钮：回顾 / 自动 / 快进 / 设置。
var _bar: HBoxContainer
var _btn_auto: Button
var _btn_skip: Button
## 自动播放：一句出完，等一会儿自己翻到下一句。
var auto := false
## 快进：读过的话飞快地翻过去（设置里可以改成没读过的也快进）。也可以按住 Ctrl。
var skip := false
var _cur_key := ""
## 这一页已经摆出来、在等玩家（或者自动 / 快进）翻页。
var _waiting := false
var _idle := 0.0
var _closed_at := 0
## 这一下要出到第几个字为止（同一框里后面的句子先不出）；从第几个字开始出的。
var _stop_at := 0
var _from_at := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	for w: StringName in [Game.REAL, Game.MIND]:
		_name_styles[w] = UiSkin.nameplate(w)
		_arrow_frames[w] = []
		for i in 4:
			_arrow_frames[w].append(UiSkin.frame("ui_dialog_next_%s_sheet" % UiSkin.key(w), i))

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)

	_panel = Panel.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_avatar = TextureRect.new()
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_SCALE
	_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_avatar.material = _portrait_material()
	(_avatar.material as ShaderMaterial).set_shader_parameter(&"circle", 1.0)
	_avatar.size = Vector2(AVATAR, AVATAR)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.size = _avatar.size
	_ring.draw.connect(_draw_ring)
	_avatar.add_child(_ring)

	_name_bg = Panel.new()
	_name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_bg)
	_name = Label.new()
	_name.add_theme_font_size_override(&"font_size", 12)
	add_child(_name)
	# 耳机头像盖在名字牌左边，最后加，画在最上面。
	add_child(_avatar)

	_text = _make_text()
	add_child(_text)
	_measure = _make_text()
	_measure.modulate.a = 0.0
	add_child(_measure)

	_arrow = TextureRect.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_arrow.size = Vector2(10, 10)
	add_child(_arrow)

	_hint = Label.new()
	_hint.add_theme_font_size_override(&"font_size", 12)
	_hint.add_theme_color_override(&"font_outline_color", Color(0.03, 0.03, 0.05))
	_hint.add_theme_constant_override(&"outline_size", 6)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.size = Vector2(200, 18)
	add_child(_hint)

	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override(&"separation", 4)
	add_child(_bar)
	var b_log := make_button("log", tr(&"ui.log"))
	b_log.pressed.connect(func() -> void: Game.main.backlog.open())
	_bar.add_child(b_log)
	_btn_auto = make_button("auto", tr(&"ui.auto"), true)
	_btn_auto.toggled.connect(func(on: bool) -> void: auto = on)
	_bar.add_child(_btn_auto)
	_btn_skip = make_button("skip", tr(&"ui.skip"), true)
	_btn_skip.toggled.connect(func(on: bool) -> void: skip = on)
	_bar.add_child(_btn_skip)
	var b_set := make_button("settings", tr(&"ui.settings"))
	b_set.pressed.connect(func() -> void: Game.main.menu.open_settings())
	_bar.add_child(b_set)
	_bar.reset_size()
	# 按钮栏整排坐在框的上沿外面（和左边的名字牌一样，只搭进去 2 像素），不压框角的花
	_bar.position = Vector2(BOX.end.x - 14.0 - _bar.size.x, BOX.position.y - _bar.size.y + 2.0)


## 界面上的小按钮：左边一个图标（art/ui/ui_btn_名字.png，12×12，白色，程序染色），右边两个字。
## toggle = 按下去会保持（自动、快进）。对话框、剧情回顾共用，保证长得一样。
## 底板和颜色见 UiSkin.small_button：先按阿卡迪亚的金色做，对话框里的那一排跟着世界换。
static func make_button(icon_name: String, text: String, toggle := false) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = Art.tex("ui/ui_btn_%s.png" % icon_name)
	b.toggle_mode = toggle
	# 按下去那一刻就生效：快进时对话框会一闪一闪，等松开才算的话根本点不掉
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", 12)
	b.add_theme_constant_override(&"h_separation", 3)
	UiSkin.small_button(b, Game.MIND)
	return b


func _set_skip(on: bool) -> void:
	skip = on
	_btn_skip.set_pressed_no_signal(on)


## 现在别的界面盖在上面（收集图鉴、设置、剧情回顾）：对话框不收按键，自动和快进也停着。
func _blocked() -> bool:
	return Game.main.inventory.visible or Game.main.menu.visible or Game.main.backlog.visible


## 这一句现在能不能快进：开着快进（或者按住 Ctrl），并且这句读过（或者设置里允许快进没读过的）。
func _fast() -> bool:
	return (skip or Input.is_key_pressed(KEY_CTRL)) and (Menu.skip_unread or Backlog.is_read(_cur_key))


func _next() -> void:
	_waiting = false
	_key.emit(&"next")


func _draw_ring() -> void:
	var c := Vector2(AVATAR, AVATAR) * 0.5
	_ring.draw_arc(c, AVATAR * 0.5 + 1.5, 0.0, TAU, 64, Color(0.05, 0.04, 0.07), 3.0, false)
	_ring.draw_arc(c, AVATAR * 0.5 + 0.5, 0.0, TAU, 64, _accent, 1.5, false)


func _portrait_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/portrait.gdshader")
	return m


func _make_text() -> Label:
	var l := Label.new()
	l.autowrap_mode = Main.wrap_mode()
	l.add_theme_font_size_override(&"font_size", 12)
	l.add_theme_constant_override(&"line_spacing", LINE_GAP)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = false
	return l


## 现在框里已经露出来的字、正在说的是哪一句（法庭用它卡“红字说到那半句才飘起来”）。
func shown_text() -> String:
	if not visible:
		return ""
	var n := _text.visible_characters
	return _text.text if n < 0 else _text.text.left(n)


func current_key() -> String:
	return _cur_key


## 这一句打到第几成了（0~1，打完是 1）：演出要跟着字走的时候用（回忆第二幕：字打到“手指停在启动键上”时按钮亮）。
func typed_ratio() -> float:
	# 按已经显示出来的字数算（句中在标点处停住等玩家点的时候也不算打完）
	var n := _text.get_total_character_count()
	if n == 0 or _text.visible_characters < 0:
		return 1.0
	return float(_text.visible_characters) / float(n)


func is_open() -> bool:
	return visible


func close() -> void:
	visible = false
	_waiting = false
	_closed_at = Time.get_ticks_msec()
	Backlog.save_read()
	_chaos = false
	_clear_marks()


## 中止正在显示的这一句（对话中途切换世界）。
func cancel() -> void:
	_typing = false
	_key.emit(&"abort")


## 显示一句。allow_present：这一句可以按 Tab 出示收集物。instant：不再一个字一个字出。
## 返回 &"next"（玩家按了继续）或 &"present"（玩家按了 Tab）。
func say(key: String, line: Dictionary, allow_present := false, instant := false) -> StringName:
	var kind: String = line["kind"]
	var who: String = line["who"]
	# 快进只管当前这一段对话：对话框关掉以后隔了一小会儿才来的下一段，不再接着快进
	if skip and not visible and Time.get_ticks_msec() - _closed_at > 600:
		_set_skip(false)
	visible = true
	_serial += 1
	_cur_key = key
	# 快进到一句没读过的：停下来
	if skip and not _fast():
		_set_skip(false)

	# 立绘站在框后面的左侧；耳机里的话不出立绘，在名字牌左边出圆头像。
	# 这一句指定了表情（文案表的“表情”一列）就换那一张立绘；那个人没有这个表情就用平常的
	var pt := Art.portrait(who, Art.mood_file(line.get("mood", ""))) if who != "" else {}
	var as_comm := kind == "comm"
	_portrait.visible = not pt.is_empty() and not as_comm
	_avatar.visible = not pt.is_empty() and as_comm
	if _portrait.visible:
		var t: Texture2D = pt["tex"]
		var h: float = pt["height"]
		_portrait.texture = t
		_portrait.size = Vector2(h * t.get_width() / float(t.get_height()), h)
		# 立绘的底边对齐文字框的底边，不从框下面露出来。向左加宽过的立绘往左挪多出来的那块，人还站在原处。
		_portrait.position = Vector2(PORTRAIT_X - float(pt.get("pad", 0.0)) * h / float(t.get_height()), BOX.end.y - h)
	if _avatar.visible:
		_avatar.texture = Art.face(who)
		_ring.queue_redraw()

	# 框：位置、大小固定，只有样式跟着主角实际所在的世界换
	_accent = UiSkin.color(Game.world, "name")
	_panel.add_theme_stylebox_override(&"panel", UiSkin.dialog(Game.world))
	_panel.position = BOX.position
	_panel.size = BOX.size
	if _bar_world != Game.world:
		_bar_world = Game.world
		for b: Button in _bar.get_children():
			UiSkin.small_button(b, Game.world)
	_arrow.position = BOX.position + Vector2(BOX.size.x - 30, BOX.size.y - 24)
	_hint.add_theme_color_override(&"font_color", _accent)
	_hint.position = BOX.position + Vector2(BOX.size.x - 210, -42)

	# 名字牌：固定在框的左上角；有耳机头像时头像在最左、名字牌接在它右边
	_name.visible = who != ""
	_name_bg.visible = _name.visible
	_name.text = tr(line["name"]) + (Main.comm_suffix() if as_comm else "")
	_name.add_theme_color_override(&"font_color", _accent)
	_name.reset_size()
	var plate_x := BOX.position.x + 14.0
	if _avatar.visible:
		_avatar.position = Vector2(plate_x, BOX.position.y - AVATAR * 0.5 - 14.0)
		plate_x += AVATAR - 8.0
	_name_bg.add_theme_stylebox_override(&"panel", _name_styles[Game.world])
	# 名字牌坐在框的上沿外面，只搭进去 2 像素（美术效果图的摆法）
	_name_bg.position = Vector2(plate_x, BOX.position.y - 22.0)
	_name_bg.size = Vector2(_name.size.x + 26.0 + (8.0 if _avatar.visible else 0.0), 24)
	_name.position = _name_bg.position + Vector2(13.0 + (8.0 if _avatar.visible else 0.0), (24 - _name.size.y) * 0.5)

	# 字：永远从同一个位置开始
	for l: Label in [_text, _measure]:
		l.position = BOX.position + TEXT_PAD
		l.size = Vector2(BOX.size.x - TEXT_PAD.x * 2 - 8.0, BOX.size.y - TEXT_PAD.y * 2)
	_text.add_theme_color_override(&"font_color",
			COLOR_MONO if kind == "mono" else (COLOR_NARR if kind == "narr" else COLOR_SAY))
	_voice_db = -9.0 if who != "" else -15.0
	if tint_once.a > 0.0:
		_text.add_theme_color_override(&"font_color", tint_once)
		tint_once = Color(0, 0, 0, 0)
	_voice = Art.voice(who)
	if not voice_once.is_empty():
		_voice = voice_once
		voice_once = []
	var content := tr(key)
	# 红字台词里用【】标出关键论点（给法庭飘在半空的那句用），对话框里不显示括号
	if line.get("claim", false):
		content = content.replace("【", "").replace("】", "")
	if text_once != "":
		content = text_once
		text_once = ""

	# 口误 {我>她}：正文里留下“我”，前面放一个记号；要改成的字按顺序记下来
	# 两边都是一个字（中文）：正文里留错的那个字，改口时在上面盖对的。
	# 长短不一样（英文 {I>she}）：正文里排改口以后的词，先在上面盖错的，到点把盖的撤掉——这样不用重新排版。
	_slip_to.clear()
	_slip_from.clear()
	var slip := RegEx.create_from_string("\\{([^>{}]+)>([^>{}]+)\\}")
	var built := ""
	var slip_end := 0
	for m in slip.search_all(content):
		var wrong := m.get_string(1)
		var right := m.get_string(2)
		_slip_from.append(wrong)
		_slip_to.append(right)
		built += content.substr(slip_end, m.get_start() - slip_end) + SLIP_MARK \
				+ (wrong if wrong.length() == 1 and right.length() == 1 else right)
		slip_end = m.get_end()
	content = built + content.substr(slip_end)
	_chaos = chaos_once
	chaos_once = false
	_slip_name = slip_name_once
	slip_name_once = ""
	_slips_live = 0
	if not instant:
		Backlog.add("▓▒░" if _chaos and who != "" else (_name.text if who != "" else ""), content, kind)
	_name_real = _name.text
	if _chaos:
		# 名字牌留够四个字的宽度，乱跳的时候不来回伸缩
		_name_bg.size.x = 12.0 * 4 + 26.0
	var slip_i := 0

	var screens := _screens(content.replace(PAUSE_TAG, PAUSE_MARK), kind in ACC_KINDS, key)
	var result: StringName = &"next"
	for si in screens.size():
		# 一框里的几句话：字一次排好，每点一下多露出一句
		var parts: PackedStringArray = screens[si]
		_pauses.clear()
		_clear_marks()
		var clean := ""
		var slips: Array = []
		var stops: Array[int] = []
		for part in parts:
			for ch in part:
				if ch == PAUSE_MARK:
					_pauses.append(clean.length())
				elif ch == SLIP_MARK:
					slips.append(clean.length())
				else:
					clean += ch
			stops.append(clean.length())
		_text.text = clean
		for at: int in slips:
			if slip_i < _slip_to.size():
				# 口误：出字的时候就是错的那个（红的），不停顿；过一会儿自己快速变回去
				_add_mark(at, _slip_to[slip_i], "slip", _slip_from[slip_i])
				slip_i += 1
		_pauses.sort()
		if _chaos:
			for at in clean.length():
				if clean[at] == "我" or (clean[at] == "I" and Main.english() and _alone(clean, at)):
					_add_mark(at, "", "chaos")
		for k in stops.size():
			var last := si == screens.size() - 1 and k == stops.size() - 1
			_stop_at = stops[k]
			_from_at = 0 if k == 0 else stops[k - 1]
			_can_present = allow_present and last
			_hint.text = tr(&"ui.present_hint") if _can_present else ""
			_idle = 0.0
			if instant and last:
				_show_to_stop()
			elif instant:
				continue
			elif _fast():
				_show_to_stop()
			else:
				_shown = float(_from_at)
				_voiced = _from_at
				_text.visible_characters = _from_at
				_typing = true
			_waiting = true
			result = await _key
			_waiting = false
			if result == &"present" or result == &"abort":
				break
		if result == &"present" or result == &"abort":
			break
	_can_present = false
	if result == &"next":
		Backlog.mark_read(key)
	return result


## 这一下该出的字全部露出来（不再一个个打）。
func _show_to_stop() -> void:
	_text.visible_characters = _stop_at if _stop_at < _text.text.length() else -1
	_typing = false
	_pause_left = 0.0
	while not _pauses.is_empty() and _pauses[0] <= _stop_at:
		_pauses.pop_front()


## 把一段台词排成几框，每框里是几句（点一下出一句）。
## 按句意翻页（策划 11/28）：一句说完了就翻到新的一框；话还没说完（破折号、分号断开的半句，
## 太长硬切开的，括号引号还没合上的，data/page_keep.json 里列出来的省略号、感叹号）下一句留在同一框里接着出。
## accumulate = false 的那几类话每句自己一框。
func _screens(text: String, accumulate: bool, key := "") -> Array:
	var out: Array = []
	var cur := PackedStringArray()
	var joined := ""
	var pages := _paginate(text)
	var depths := _bracket_depths(pages)
	for i in pages.size():
		var p := pages[i]
		# 英文：接在同一框里的句子前面要留一个空格（分页时每句两头的空白都去掉了）
		# （前一句是断在破折号上的就不留：破折号两边本来没有空格）
		var q := (" " + p) if Main.english() and not joined.ends_with("—") else p
		if accumulate and joined != "" and _continues(pages[i - 1], depths[i - 1], key) \
				and _line_count(joined + q) <= ACC_LINES:
			cur.append(q)
			joined += q
			continue
		if not cur.is_empty():
			out.append(cur)
		cur = PackedStringArray([p])
		joined = p
	if not cur.is_empty():
		out.append(cur)
	return out


## data/page_keep.json：哪些句子说完了还没完、哪些半句已经完整（只读一次）。
static var _keep_table := {}


## prev 这一句（页）出完以后，下一句要不要留在同一框里。depth = 这一句末尾还有几层括号 / 引号没合上。
func _continues(prev: String, depth: int, key: String) -> bool:
	if _keep_table.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/page_keep.json"))
		_keep_table = parsed if parsed is Dictionary else {"_": true}
	var lang := "en" if Main.english() else "zh"
	var said := prev.replace(PAUSE_MARK, "").replace(SLIP_MARK, "").strip_edges()
	for tail: String in _keep_table.get(lang + "_break", {}).get(key, []):
		if said.ends_with(tail):
			return false
	for tail: String in _keep_table.get(lang, {}).get(key, []):
		if said.ends_with(tail):
			return true
	if depth > 0:
		return true
	# 句末标点（后面可以跟着收尾的引号、括号）= 这一句说完了；破折号、分号、硬切开的地方 = 没说完
	var e := said.rstrip("”’」』）\"')")
	return not (e.ends_with("。") or e.ends_with("！") or e.ends_with("？") or e.ends_with("…")
			or e.ends_with(".") or e.ends_with("!") or e.ends_with("?"))


## 每一页末尾还有几层括号、引号没合上。整句外面包着的那一对（独白的括号、回忆里的引语）不算。
func _bracket_depths(pages: PackedStringArray) -> Array[int]:
	var all := "".join(pages).strip_edges()
	var en := Main.english()
	var wrap := 0
	if all.length() > 1:
		var first := all[0]
		var last := all[all.length() - 1]
		if en:
			if (first == "\"" and last == "\"" and all.count("\"") == 2) or (first == "(" and last == ")" and all.count("(") == 1):
				wrap = 1
		elif "（「“『".find(first) >= 0 and "）」”』".find(last) == "（「“『".find(first):
			# 第一个括号是在最后一个字才合上的，才算整句包着
			var d := 0
			wrap = 1
			for ci in all.length() - 1:
				if "（「“『".contains(all[ci]):
					d += 1
				elif "）」”』".contains(all[ci]):
					d -= 1
					if d == 0:
						wrap = 0
						break
	var out: Array[int] = []
	var depth := 0
	for p in pages:
		for ch in p:
			if en:
				if ch == "(":
					depth += 1
				elif ch == ")":
					depth = maxi(0, depth - 1)
				elif ch == "\"":
					# 直引号不分左右：用奇偶判断（这里只关心有没有合上）
					depth += 1 if depth % 2 == 0 else -1
			elif "（「“『".contains(ch):
				depth += 1
			elif "）」”』".contains(ch):
				depth = maxi(0, depth - 1)
		out.append(maxi(0, depth - wrap))
	return out


## 把一段台词按句子切开，一句一页（点一下出一句）；单独一句超过 MAX_LINES 行的再硬切。
func _paginate(text: String) -> PackedStringArray:
	if Main.english():
		return _pages_of(_sentences_en(text))
	var pieces := PackedStringArray()
	var cur := ""
	for i in text.length():
		var ch := text[i]
		cur += ch
		var next := text[i + 1] if i + 1 < text.length() else ""
		# 句号、问号、感叹号后面紧跟省略号，而且省略号后面还有话：省略号归下一句开头，不留在这一句末尾
		if "。！？".contains(ch) and next == "…" and text.substr(i + 1).lstrip("…").strip_edges() != "":
			pieces.append(cur)
			cur = ""
			continue
		if BREAK_AFTER.contains(ch) and next != "" and not NO_HEAD.contains(next) and not BREAK_AFTER.contains(next):
			# 省略号不一定是一句的结尾（“我……不知道”）：前面已经说了一段才算断句
			if ch == "…" and cur.strip_edges().length() < ELLIPSIS_MIN:
				continue
			pieces.append(cur)
			cur = ""
	if cur != "":
		pieces.append(cur)
	return _pages_of(pieces)


## 英文分句：句号、问号、感叹号（连同后面的引号、括号）后面是空格、再后面另起一句的地方断开。
## 省略号（...）多半还在同一句里（“You... you don't”），前面说了一长段、后面又是大写开头才算断句。
func _sentences_en(text: String) -> PackedStringArray:
	var pieces := PackedStringArray()
	var cur := ""
	var n := text.length()
	for i in n:
		var ch := text[i]
		cur += ch
		if ch == "\n" and i + 1 < n:
			pieces.append(cur)
			cur = ""
			continue
		# 只在后面是空格的地方看；这个字符得是句末标点，或者紧跟在句末标点后面的引号、括号（."  !')）
		if i + 1 >= n or text[i + 1] != " " or not ".!?\"')".contains(ch):
			continue
		var b := i
		while b >= 0 and "\"')".contains(text[b]):
			b -= 1
		if b < 0 or not ".!?".contains(text[b]):
			continue
		var k := i + 1
		while k < n and text[k] == " ":
			k += 1
		if k >= n:
			continue
		var head := text[k]
		var starts := head == head.to_upper() and head != head.to_lower() or "\"'(.0123456789—".contains(head) \
				or head == SLIP_MARK or head == PAUSE_MARK
		if not starts:
			continue
		var said := cur.strip_edges()
		var abbr := false
		for a: String in EN_ABBR:
			if said.ends_with(a):
				abbr = true
		if abbr:
			continue
		if text[b] == "." and b > 0 and text[b - 1] == "." and (said.length() < EN_ELLIPSIS_MIN or head == "."):
			continue
		pieces.append(cur)
		cur = ""
	if cur != "":
		pieces.append(cur)
	return pieces


## 分好的句子排成页：一句一页；单独一句超过 MAX_LINES 行的再硬切。
func _pages_of(pieces: PackedStringArray) -> PackedStringArray:
	# 长句再细分：破折号、分号后面断一下（逗号不断）
	_quote_depth = 0
	var fine := PackedStringArray()
	for p in pieces:
		fine.append_array(_split_dash(p))
	pieces = fine

	var pages := PackedStringArray()
	var page := ""
	for p in pieces:
		# 点一下只出一句：上一句自己占一页
		if page.strip_edges() != "":
			pages.append(page.strip_edges())
			page = ""
		page += p.strip_edges() if Main.english() else p
		# 单独一句就超过一页：硬切。
		while _line_count(page) > MAX_LINES:
			var n := page.length()
			while n > 1 and _line_count(page.substr(0, n)) > MAX_LINES:
				n -= 1
			if Main.english():
				# 英文不能切在单词中间：退到最近的空格
				var sp := page.rfind(" ", n)
				if sp > 0:
					n = sp
			pages.append(page.substr(0, n))
			page = page.substr(n).strip_edges() if Main.english() else page.substr(n)
	if page.strip_edges() != "":
		pages.append(page.strip_edges())
	return pages


## 破折号（——）、分号后面还有话：在它后面断开。两边都得有点长度，不然不值得单独点一下。
## 写在引号里面的（铭文、信件、署名）不断。_quote_depth 跨句子记着现在在第几层引号里。
var _quote_depth := 0


func _split_dash(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	var cur := ""
	for i in text.length():
		cur += text[i]
		if "“「『".contains(text[i]):
			_quote_depth += 1
		elif "”」』".contains(text[i]):
			_quote_depth = maxi(0, _quote_depth - 1)
		elif text[i] == "\"" and Main.english():
			# 英文的直引号不分左右：碰到一个就进、再碰到一个就出
			_quote_depth = 0 if _quote_depth > 0 else 1
		if (text[i] != "—" and text[i] != "；") or i + 1 >= text.length() or _quote_depth > 0:
			continue
		var next := text[i + 1]
		if next == "—" or NO_HEAD.contains(next) or BREAK_AFTER.contains(next) or "”’」』）".contains(next):
			continue
		if cur.strip_edges().length() >= 4 and text.length() - i - 1 >= 4:
			out.append(cur)
			cur = ""
	if cur != "":
		out.append(cur)
	return out


## 在台词第 at 个字上面盖一个小字（底下垫一块和框一样颜色的底，把原来的字遮住）。
## from = 口误说错的那个词。它和 to 不是一个字换一个字的时候（英文），盖住的是 to 那么宽的一段，上面写 from。
func _add_mark(at: int, to: String, state: String, from := "") -> void:
	var wide := from != "" and not (from.length() == 1 and to.length() == 1)
	var bg := ColorRect.new()
	bg.color = UiSkin.color(Game.world, "bg")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.visible = false
	add_child(bg)
	var l := Label.new()
	l.add_theme_font_size_override(&"font_size", Main.FONT_SIZE)
	l.add_theme_color_override(&"font_color", SLIP_RED)
	l.text = from if wide else _text.text[at]
	l.visible = false
	add_child(l)
	_marks.append({"label": l, "bg": bg, "pos": at, "to": to, "state": state, "left": SLIP_HOLD, "placed": false,
			"wide": wide, "span": to.length() if wide else 1, "gone": false})


func _clear_marks() -> void:
	# 换下一框的时候还有口误没改口（刚出来就翻页了）：名字牌先变回来。
	# 不然计数一直不归零，名字牌要等整句说完才变回去（策划 11/27：英文版诺亚那段，英文分的框多更容易碰上）
	if _slips_live > 0:
		_slips_live = 0
		_name.text = _real_name
		_name.add_theme_color_override(&"font_color", _accent)
	for m in _marks:
		m["label"].queue_free()
		m["bg"].queue_free()
	_marks.clear()


## 每帧：把盖字摆到对应那个字的位置上，口误到点改口，崩溃时一直乱跳。
func _update_marks(delta: float) -> void:
	var tick := false
	if _chaos:
		_chaos_left -= delta
		if _chaos_left <= 0.0:
			_chaos_left = CHAOS_STEP
			tick = true
			if _name.visible:
				var s := ""
				for i in randi_range(2, 4):
					s += GARBLE[randi() % GARBLE.length()]
				_name.text = s
				_name.add_theme_color_override(&"font_color", SLIP_RED)
			if randf() < 0.12:
				Game.sfx("name_glitch", -16.0)
	for m in _marks:
		if m["gone"]:
			continue
		var l: Label = m["label"]
		var shown := _text.visible_characters < 0 or _text.visible_characters > int(m["pos"])
		l.visible = shown
		m["bg"].visible = shown
		if not shown:
			continue
		var r := _text.get_character_bounds(m["pos"])
		if r.size.x <= 0.0:
			# 排版还没好：先不盖，下一帧再来
			l.visible = false
			m["bg"].visible = false
			continue
		l.position = _text.position + r.position
		m["bg"].position = l.position
		m["bg"].size = r.size
		if m["wide"]:
			# 盖住底下那个词的全长（它不会被换行切开），至少也要有上面那个词那么宽
			var r2 := _text.get_character_bounds(int(m["pos"]) + int(m["span"]) - 1)
			if r2.size.x > 0.0 and is_equal_approx(r2.position.y, r.position.y):
				m["bg"].size.x = r2.end.x - r.position.x
			m["bg"].size.x = maxf(m["bg"].size.x, l.size.x)
		if m["state"] == "slip":
			if not m["placed"]:
				# 错的那个字刚出来：名字牌同一刻变成别人的名字
				m["placed"] = true
				if _slip_name != "" and _name.visible:
					if _slips_live == 0:
						_real_name = _name.text
					_slips_live += 1
					_name.text = _slip_name
					_name.add_theme_color_override(&"font_color", SLIP_RED)
					Game.sfx("name_glitch", -6.0)
			m["left"] -= delta
			if m["left"] <= 0.0:
				if _slip_name != "" and _slips_live > 0:
					_slips_live -= 1
					if _slips_live == 0:
						_name.text = _real_name
						_name.add_theme_color_override(&"font_color", _accent)
				# 改口：闪一下，变成正确的人称，颜色回到正常
				m["state"] = "done"
				if m["wide"]:
					# 底下排的就是改口以后的词：把盖的撤掉
					m["gone"] = true
					l.visible = false
					m["bg"].visible = false
				else:
					l.text = m["to"]
					l.add_theme_color_override(&"font_color", _text.get_theme_color(&"font_color"))
				Game.sfx("name_glitch", -12.0)
		elif m["state"] == "chaos" and tick:
			var set_ := GARBLE_EN if Main.english() else GARBLE
			l.text = set_[randi() % set_.length()]


## s 的第 at 个字符是不是单独的一个词（两边都不是字母）：英文里的 I、I'm 的 I。
func _alone(s: String, at: int) -> bool:
	var before := s[at - 1] if at > 0 else " "
	var after := s[at + 1] if at + 1 < s.length() else " "
	return before.to_upper() == before.to_lower() and after.to_upper() == after.to_lower()


func _line_count(s: String) -> int:
	_measure.text = s.strip_edges().replace(SLIP_MARK, "")
	return _measure.get_line_count()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var blocked := _blocked()
	if _typing and not blocked and _fast():
		_show_to_stop()
	if _waiting and not _typing and not blocked and not _can_present:
		# 快进：隔一小会儿翻一页；自动：按这一页的字数等一会儿再翻
		if _fast():
			_idle += delta
			if _idle >= SKIP_STEP:
				_next()
		elif auto:
			_idle += delta
			var per_char := AUTO_PER_CHAR * (EN_AUTO if Main.english() else 1.0)
			if _idle >= (AUTO_BASE + per_char * (_stop_at - _from_at)) * Menu.AUTO_SPEEDS[Menu.auto_speed]:
				_next()
	if _typing:
		# 语气停顿：出到那个字就停一下
		if _pause_left > 0.0:
			_pause_left -= delta
			return
		_shown += delta * CHARS_PER_SEC * (EN_SPEED if Main.english() else 1.0)
		if not _pauses.is_empty() and int(_shown) >= _pauses[0]:
			_shown = float(_pauses.pop_front())
			_pause_left = PAUSE_TIME
		_text.visible_characters = int(_shown)
		_type_sound()
		if _text.visible_characters >= _stop_at:
			_show_to_stop()
	_update_marks(delta)
	_arrow.visible = not _typing
	_arrow.texture = _arrow_frames[Game.world][int(_t / 0.16) % 4]
	_hint.visible = not _typing and _can_present


## 名字牌闪切：一瞬间变成另一个名字又跳回来，闪 times 次（她嘴里说出了别人的记忆）。
func glitch_name(alt: String, times := 1) -> void:
	if not visible or not _name.visible:
		return
	var real_name := _name.text
	var mine := _serial
	for i in times:
		# 对话已经换到下一句（或者关掉了）：不再动名字牌，免得把上一个人的名字写到下一个人头上
		if not visible or _serial != mine:
			return
		_name.text = alt
		_name.add_theme_color_override(&"font_color", Color(1.0, 0.35, 0.3))
		Game.sfx("name_glitch", -6.0)
		await get_tree().create_timer(0.25 if times == 1 else 0.12).timeout
		if _serial != mine:
			return
		_name.text = real_name
		_name.add_theme_color_override(&"font_color", _accent)
		if times > 1:
			await get_tree().create_timer(randf_range(0.15, 0.45)).timeout


## 打字音：每出两个字响一下，标点和空格不响；有几条的轮流用。
func _type_sound() -> void:
	if _voice.is_empty():
		return
	var n := mini(_text.visible_characters, _text.text.length())
	while _voiced < n:
		if _voiced % (EN_VOICE_EVERY if Main.english() else 2) == 0 and not SILENT.contains(_text.text[_voiced]):
			Game.sfx(_voice[_voice_i % _voice.size()], _voice_db)
			_voice_i += 1
		_voiced += 1


func _input(event: InputEvent) -> void:
	if not visible or _blocked():
		return
	var mb := event as InputEventMouseButton
	# 点在按钮栏上的不算“继续”，留给按钮自己
	if mb and _bar.get_global_rect().grow(2.0).has_point(mb.position):
		return
	# 右上角的图鉴按钮也一样
	if mb and Game.main.bag_rect().grow(2.0).has_point(mb.position):
		return
	if (mb and mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP) or Menu.is_key(event, [KEY_PAGEUP]):
		# 滚轮往上 / PageUp：打开剧情回顾
		get_viewport().set_input_as_handled()
		Game.main.backlog.open()
		return
	var click: bool = mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if event.is_action_pressed(&"advance") or click:
		get_viewport().set_input_as_handled()
		# 玩家自己点了：快进停下来
		if skip:
			_set_skip(false)
		if _typing:
			_show_to_stop()
		else:
			_next()
	elif event.is_action_pressed(&"inventory") and _can_present and not _typing:
		get_viewport().set_input_as_handled()
		_key.emit(&"present")
	elif event.is_action_pressed(&"inventory") and not _can_present and not Game.demanding and Game.main.bag_ready():
		# 对话中按 Tab：翻图鉴（对话停在这一句，关掉接着说）
		get_viewport().set_input_as_handled()
		Game.main.inventory.open.call_deferred()
