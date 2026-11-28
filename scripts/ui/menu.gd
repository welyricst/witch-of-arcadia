class_name Menu
extends Control
## 标题画面、暂停菜单、存档 / 读档、设置、制作人员名单，都在这一个界面里换着显示。
## 上下键（或 W / S）选，E / 回车确定，Esc 返回；也可以用鼠标点。

enum { TITLE, PAUSE, LOAD, SAVE, SETTINGS, CREDITS, CHAPTERS }

const ACCENT := Color(0.96, 0.76, 0.28)
const PLAIN := Color(0.86, 0.86, 0.82)
## 自检脚本在跑的时候用另一份，不碰玩家自己的设置。
static var SETTINGS_PATH := "user://test_settings.json" if OS.get_environment("DRIVE_SCRIPT") != "" else "user://settings.json"
const CREDITS_SPEED := 26.0

## 能选的语言，和设置里显示的名字（各自用自己的文字写，不翻译）。
const LANGS := ["en", "zh_CN"]
const LANG_NAMES := {"en": "English", "zh_CN": "中文"}
## 玩家选的语言（存进设置文件的那个；自检和启动参数强制指定的语言不算）。
static var lang := "en"
## 设置页里“语言”是第几行；这一页没有这一行就是 -1。
var _lang_row := -1

var mode := TITLE
## 从哪个界面进来的（Esc 回到那里）。
var _from := TITLE
var _bg: TextureRect
## 标题画面右边插画上慢慢往上飘的光尘（试玩反馈 11/28：标题太静、没有呼吸感）。
var _motes: CPUParticles2D
var _dim: ColorRect
var _head: Control
## 选中那一行左边的小星。
var _star: TextureRect
## 一行的高度和行距；标题画面的按钮宽度、左边缘（美术效果图的摆法）。
const ROW_H := 28.0
const ROW_STEP := 32.0
const TITLE_W := 218.0
const TITLE_X := 110.0
var _list: VBoxContainer
var _rows: Array[Button] = []
var _actions: Array[Callable] = []
var _sel := 0
## 鼠标点在“◀ 数值 ▶”的哪一边：-1 左边（减），1 右边（加），0 不是鼠标点的。
var _dir := 0
var _note: Label
var _credits: Label
var _credits_y := 0.0
## 名单开头的游戏名（大一号）和副标题（暗一点）：单独两行字，跟着名单一起往上走
var _credits_title: Label
var _credits_sub: Label
## 这次名单是结局放的（不是从标题点进来的）。
var _ending := false

static var volume := 0.8
static var fullscreen := false
## 快进时没读过的话也快进（默认只快进读过的）。
static var skip_unread := false
## 自动播放的速度：0 慢 / 1 中 / 2 快。AUTO_SPEEDS 是等待时间乘的倍数。
static var auto_speed := 1
const AUTO_SPEEDS := [1.6, 1.0, 0.6]
const AUTO_NAMES := [&"ui.speed_slow", &"ui.speed_mid", &"ui.speed_fast"]
## 设置是从对话框的按钮点进来的：返回时直接关掉，不回暂停菜单。
var _solo := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Main.VIEW
	visible = false
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.texture = Art.tex("ui/ui_title_backdrop_768x432.png")
	add_child(_bg)
	_bg.position = Vector2.ZERO
	_bg.size = Main.VIEW
	_motes = _make_motes()
	add_child(_motes)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0, 0, 0, 0.62)
	add_child(_dim)
	_dim.position = Vector2.ZERO
	_dim.size = Main.VIEW

	# 标题字是美术画好的图（主标题和副标题都在图里）：中文版放中文标题，英文版放英文标题。
	# （中文版右上角原来照效果图放了一块小的英文对照，策划 11/28 嫌重复，去掉。）
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_head)
	var english := TranslationServer.get_locale().begins_with("en")
	var logo := TextureRect.new()
	logo.texture = Art.tex("ui/ui_title_logo_%s.png" % ("en" if english else "zh"))
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.position = Vector2(15, 54)
	_head.add_child(logo)
	# 队名：左边菜单下面一行小字（策划 11/28）
	var team := Label.new()
	team.text = "© 2026 Witches Never Sleep"
	team.add_theme_font_size_override(&"font_size", 12)
	team.add_theme_color_override(&"font_color", Color(0.62, 0.55, 0.42))
	team.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	team.position = Vector2(110, 398)
	team.size = Vector2(216, 16)
	team.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.add_child(team)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", int(ROW_STEP - ROW_H))
	add_child(_list)
	_star = TextureRect.new()
	_star.texture = Art.tex("ui/ui_title_cursor_star.png")
	_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_star)

	_note = Label.new()
	_note.position = Vector2(0, Main.VIEW.y - 30)
	_note.size = Vector2(Main.VIEW.x, 20)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_color_override(&"font_color", Color(0.6, 0.62, 0.68))
	add_child(_note)

	_credits = Label.new()
	_credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits.size = Vector2(Main.VIEW.x, 10)
	_credits.add_theme_color_override(&"font_color", Color(0.9, 0.9, 0.86))
	_credits.add_theme_constant_override(&"line_spacing", 6)
	_credits.visible = false
	add_child(_credits)
	# 像素字只有 12px 一档：游戏名放大到正好两倍（24）才清楚；副标题保持 12、颜色压暗，就显得小一截
	_credits_title = Label.new()
	_credits_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_title.size = Vector2(Main.VIEW.x, 10)
	_credits_title.add_theme_font_size_override(&"font_size", 24)
	_credits_title.add_theme_color_override(&"font_color", Color(0.95, 0.9, 0.78))
	_credits.add_child(_credits_title)
	_credits_sub = Label.new()
	_credits_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_sub.size = Vector2(Main.VIEW.x, 10)
	_credits_sub.position = Vector2(0, 34)
	_credits_sub.add_theme_color_override(&"font_color", Color(0.66, 0.64, 0.6))
	_credits.add_child(_credits_sub)


# ---------------------------------------------------------------- 设置的保存

static func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if d is Dictionary:
			volume = clampf(float(d.get("volume", volume)), 0.0, 1.0)
			fullscreen = bool(d.get("fullscreen", fullscreen))
			skip_unread = bool(d.get("skip_unread", skip_unread))
			auto_speed = clampi(int(d.get("auto_speed", auto_speed)), 0, 2)
			chapters = maxi(int(d.get("chapters", chapters)), 0)
	apply_settings()


static func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


static func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"volume": volume, "fullscreen": fullscreen,
				"skip_unread": skip_unread, "auto_speed": auto_speed, "lang": lang, "chapters": chapters}))


## 章节目录：玩到哪一章才列出哪一章（策划 11/28：不要一开始就全给）。chapters = 已经到过的最后一章（0 = 只有第一章）。
## 每一章从看到它自己的第一句剧情算起（第二段 s2_……第七段法庭 d0_、她的内心 s7_）；记在设置文件里，不跟存档走。
const CHAPTER_START := ["", "s2_", "s3_", "s4_", "s5_", "s6_", "d0_", "s7_"]
static var chapters := 0


static func note_line(line_id: String) -> void:
	for n in range(CHAPTER_START.size() - 1, chapters, -1):
		if line_id.begins_with(CHAPTER_START[n]):
			chapters = n
			_save_settings()
			return


## 设置文件里存的语言；没存过就是英文。界面还没搭的时候就要知道，所以单独读。
static func saved_lang() -> String:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if d is Dictionary and String(d.get("lang", "")) in LANGS:
			return String(d["lang"])
	return "en"


# ---------------------------------------------------------------- 打开 / 关闭

## 光尘：1 个像素的暖金小点，从插画下半截慢慢往上飘、忽明忽暗，十来秒一颗，很淡。
func _make_motes() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	p.texture = ImageTexture.create_from_image(img)
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.amount = 40
	p.lifetime = 11.0
	p.preprocess = 11.0
	p.position = Vector2(600, 300)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(175, 140)
	p.direction = Vector2(0.15, -1.0)
	p.spread = 25.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 8.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.92, 0.7, 0.0), Color(1.0, 0.94, 0.76, 0.85), Color(1.0, 0.96, 0.85, 0.6), Color(1.0, 0.96, 0.85, 0.0)])
	p.color_ramp = ramp
	p.visible = false
	p.emitting = false
	return p


## 标题画面刚打开：从黑里慢慢亮起来（试玩反馈 11/28：一打开没有渐入）。
func fade_in(seconds := 1.2) -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, seconds).set_ease(Tween.EASE_OUT)


func open(m: int) -> void:
	if m != mode or not visible:
		if m in [TITLE, PAUSE]:
			_from = m
	if m != SETTINGS:
		_solo = false
	mode = m
	visible = true
	_sel = 0
	_build()


## 对话中途点“设置”：只开设置这一页，返回就回到对话。
func open_settings() -> void:
	_solo = true
	open(SETTINGS)


## 结局以后放名单：放完（或者按 Esc）回标题画面。
func roll_credits() -> void:
	_from = TITLE
	_ending = true
	open(CREDITS)


func close() -> void:
	visible = false


func _build() -> void:
	for r in _rows:
		# 先从列表里摘掉再删：不然这一帧它还占着宽度，新菜单会按旧行的宽度排版，整列偏到一边
		_list.remove_child(r)
		r.queue_free()
	_rows.clear()
	_actions.clear()
	_bg.visible = _from == TITLE and not _ending and not _solo
	_motes.visible = _bg.visible
	_motes.emitting = _bg.visible
	# 标题画面本身不压暗；从标题点进去的几页（章节、读取、设置）压暗一些，字才看得清
	_dim.color.a = (0.0 if mode == TITLE else 0.62) if _bg.visible else 0.72
	if mode == CREDITS:
		_dim.color.a = 0.86
	_head.visible = mode == TITLE
	_credits.visible = mode == CREDITS
	_note.text = ""
	match mode:
		TITLE:
			if Save.exists(0):
				_row(tr(&"ui.continue"), func() -> void: Game.main.load_game(0))
			_row(tr(&"ui.start"), func() -> void: Game.main.new_game())
			_row(tr(&"ui.chapters"), open.bind(CHAPTERS))
			_row(tr(&"ui.load"), open.bind(LOAD))
			_row(tr(&"ui.settings"), open.bind(SETTINGS))
			_row(tr(&"ui.credits"), open.bind(CREDITS))
			_row(tr(&"ui.quit"), func() -> void: get_tree().quit())
		PAUSE:
			_row(tr(&"ui.resume"), close)
			_row(tr(&"ui.save"), open.bind(SAVE))
			_row(tr(&"ui.load"), open.bind(LOAD))
			_row(tr(&"ui.log_title"), func() -> void:
				close()
				Game.main.backlog.open())
			_row(tr(&"ui.settings"), open.bind(SETTINGS))
			_row(tr(&"ui.to_title"), func() -> void: Game.main.to_title())
		CHAPTERS:
			# 章节目录：从某一章的开头开始
			for n in mini(chapters + 1, Main.CHAPTERS.size()):
				_row(tr(Main.CHAPTERS[n]["name"]), func() -> void: Game.main.start_chapter(n))
			_row(tr(&"ui.back"), _back)
			_note.text = tr(&"ui.chapters")
		LOAD, SAVE:
			for slot in range(0 if mode == LOAD else 1, Save.SLOTS + 1):
				var slot_name := tr(&"ui.autosave") if slot == 0 else tr(&"ui.save_slot") % slot
				var info := Save.label(slot)
				_row("%s　　%s" % [slot_name, info if info != "" else tr(&"ui.save_empty")], _slot.bind(slot))
			_row(tr(&"ui.back"), _back)
			_note.text = tr(&"ui.load") if mode == LOAD else tr(&"ui.save")
		SETTINGS:
			_row("", func() -> void: _volume(-0.1 if _dir < 0 else 0.1, _dir == 0))
			_row("", _toggle_fullscreen)
			_row("", _toggle_skip_unread)
			_row("", func() -> void: _auto_speed(-1 if _dir < 0 else 1))
			# 语言只在标题画面的设置里能改：界面上很多字是搭的时候就定好的，改完要整个重来一遍
			_lang_row = -1
			if _from == TITLE and not _solo and Game.main.level == null:
				_lang_row = _rows.size()
				_row("", _switch_lang)
			_row(tr(&"ui.back"), _back)
			_settings_text()
		CREDITS:
			_credits.text = _credits_text()
			_credits_y = Main.VIEW.y
			_credits.position = Vector2(0, _credits_y)
	# 标题画面：按钮竖着排在左边、标题字下面；别的页：竖着排在画面正中
	_paint()
	_list.reset_size()
	var w := TITLE_W
	for r in _rows:
		w = maxf(w, r.get_combined_minimum_size().x)
	var h := _rows.size() * ROW_STEP - (ROW_STEP - ROW_H)
	if mode == TITLE:
		# 有“继续游戏”时多一行：整体往上提一点，别压到下面的队名
		_list.position = Vector2(TITLE_X, 186.0 - (16.0 if _rows.size() > 6 else 0.0))
	else:
		_list.position = Vector2(roundf((Main.VIEW.x - w) * 0.5), roundf(maxf((Main.VIEW.y - h) * 0.5, 40.0)))
	_list.size = Vector2(w, h)
	_paint()


func _row(text: String, action: Callable) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.custom_minimum_size = Vector2(0, ROW_H)
	b.add_theme_font_size_override(&"font_size", 12)
	var i := _rows.size()
	b.mouse_entered.connect(func() -> void:
		_sel = i
		_paint())
	b.pressed.connect(func() -> void:
		_sel = i
		_dir = _side_of(b)
		_press()
		_dir = 0)
	_list.add_child(b)
	_rows.append(b)
	_actions.append(action)


func _paint() -> void:
	for i in _rows.size():
		var col := ACCENT if i == _sel else PLAIN
		for n: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
			_rows[i].add_theme_color_override(n, col)
		UiSkin.menu_row(_rows[i], i == _sel)
	# 选中那一行左边的小星
	_star.visible = not _rows.is_empty() and mode != CREDITS
	_star.position = _list.position + Vector2(-22.0, _sel * ROW_STEP + (ROW_H - 12.0) * 0.5)


func _press() -> void:
	if _sel < _actions.size():
		Game.sfx("tick", -8.0)
		_actions[_sel].call()


func _back() -> void:
	if _solo:
		_solo = false
		close()
		return
	if _ending:
		# 结局的名单放完了：这一局结束，回到标题
		_ending = false
		Game.reset()
		Game.main.play_bgm("title")
	open(_from)


# ---------------------------------------------------------------- 存档 / 读档

func _slot(slot: int) -> void:
	if mode == SAVE:
		if Save.write(slot):
			_build()
			_sel = slot - 1
			_paint()
			_note.text = tr(&"ui.saved")
			Game.sfx("ui_saved", -8.0)
	elif Save.exists(slot):
		Game.main.load_game(slot)


# ---------------------------------------------------------------- 设置

func _settings_text() -> void:
	_rows[0].text = "%s　◀ %d%% ▶" % [tr(&"ui.volume"), roundi(volume * 100.0)]
	_rows[1].text = "%s　%s" % [tr(&"ui.fullscreen"), "ON" if fullscreen else "OFF"]
	_rows[2].text = "%s　%s" % [tr(&"ui.skip_unread"), "ON" if skip_unread else "OFF"]
	_rows[3].text = "%s　◀ %s ▶" % [tr(&"ui.auto_speed"), tr(AUTO_NAMES[auto_speed])]
	if _lang_row >= 0 and _lang_row < _rows.size():
		_rows[_lang_row].text = "%s　◀ %s ▶" % [tr(&"ui.language"), LANG_NAMES[TranslationServer.get_locale() if TranslationServer.get_locale() in LANGS else lang]]


## 换语言：存下来，整个场景重新载入（回到标题画面，所有界面按新语言重搭）。
func _switch_lang() -> void:
	var now := TranslationServer.get_locale()
	lang = LANGS[(LANGS.find(now) + 1) % LANGS.size()] if now in LANGS else "en"
	_save_settings()
	Game.sfx("ui_select", -12.0)
	get_tree().reload_current_scene()


func _toggle_skip_unread() -> void:
	skip_unread = not skip_unread
	_save_settings()
	_settings_text()


func _auto_speed(step: int) -> void:
	auto_speed = posmod(auto_speed + step, 3)
	_save_settings()
	_settings_text()


## 带 ◀ ▶ 的一行：鼠标点在数值左边算减、右边算加。
func _side_of(b: Button) -> int:
	var at := b.text.find("◀")
	if at < 0:
		return 0
	var font := b.get_theme_font(&"font")
	var full := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var pre := font.get_string_size(b.text.substr(0, at), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var mid := (b.size.x - full) * 0.5 + pre + (full - pre) * 0.5
	return -1 if b.get_local_mouse_position().x < mid else 1


## wrap：按回车时加到头了回到 0；鼠标点、按左右键不绕回去。
func _volume(step: float, wrap := false) -> void:
	volume = snappedf(volume + step, 0.1)
	if volume > 1.001 and wrap:
		volume = 0.0
	volume = clampf(volume, 0.0, 1.0)
	apply_settings()
	_save_settings()
	_settings_text()


func _toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply_settings()
	_save_settings()
	_settings_text()


# ---------------------------------------------------------------- 制作人员名单

## data/credits.txt 是名单正文（语言选了英文就用 data/credits.en.txt）；后面按许可证的要求接上 Godot 和 FreeType 的许可文字（直接从引擎里取）。
func _credits_text() -> String:
	var path := "res://data/credits.txt"
	if TranslationServer.get_locale().begins_with("en") and FileAccess.file_exists("res://data/credits.en.txt"):
		path = "res://data/credits.en.txt"
	var text := FileAccess.get_file_as_string(path).replace("\r\n", "\n")
	# 头两行是游戏名和副标题：拿出来单独排（见 _credits_title / _credits_sub），正文这里空出相应的高度
	var lines := text.split("\n")
	_credits_title.text = lines[0]
	_credits_sub.text = lines[1] if lines.size() > 1 else ""
	text = "\n\n\n" + "\n".join(lines.slice(2))
	text += "\n\n\nGodot Engine\n\n" + Engine.get_license_text()
	for info: Dictionary in Engine.get_copyright_info():
		if String(info.get("name", "")).to_lower().contains("freetype"):
			text += "\n\n\nFreeType\n\n"
			for part: Dictionary in info.get("parts", []):
				for c: String in part.get("copyright", []):
					text += "© " + c + "\n"
			text += "Portions of this software are copyright The FreeType Project (www.freetype.org). All rights reserved."
	return text


func _process(delta: float) -> void:
	if not visible or mode != CREDITS:
		return
	var fast := Input.is_action_pressed(&"interact") or Input.is_action_pressed(&"move_down")
	_credits_y -= CREDITS_SPEED * delta * (6.0 if fast else 1.0)
	_credits.position.y = roundf(_credits_y)
	if _credits_y < -_credits.get_combined_minimum_size().y - 20.0:
		_back()


# ---------------------------------------------------------------- 按键

## 这个按键事件是不是 keys 里的某个键。有的键盘布局、有的输入方式只给物理键码，两种都认。
static func is_key(event: InputEvent, keys: Array) -> bool:
	var k := event as InputEventKey
	return k != null and k.pressed and not k.echo and (k.keycode in keys or k.physical_keycode in keys)


static func is_enter(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_accept") or is_key(event, [KEY_ENTER, KEY_KP_ENTER])


static func is_esc(event: InputEvent) -> bool:
	return event.is_action_pressed(&"ui_cancel") or is_key(event, [KEY_ESCAPE])


func _input(event: InputEvent) -> void:
	if not visible or event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if mode == CREDITS:
		if is_esc(event):
			_back()
		return
	if event.is_action_pressed(&"move_down", true) or event.is_action_pressed(&"ui_down", true):
		_sel = (_sel + 1) % maxi(_rows.size(), 1)
		_paint()
		Game.sfx("ui_select", -12.0)
	elif event.is_action_pressed(&"move_up", true) or event.is_action_pressed(&"ui_up", true):
		_sel = (_sel - 1 + _rows.size()) % maxi(_rows.size(), 1)
		_paint()
		Game.sfx("ui_select", -12.0)
	elif mode == SETTINGS and _sel == 0 and (event.is_action_pressed(&"move_left", true) or event.is_action_pressed(&"ui_left", true)):
		_volume(-0.1)
	elif mode == SETTINGS and _sel == 0 and (event.is_action_pressed(&"move_right", true) or event.is_action_pressed(&"ui_right", true)):
		_volume(0.1)
	elif mode == SETTINGS and _sel == _lang_row and (event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left")
			or event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right")):
		_switch_lang()
	elif mode == SETTINGS and _sel == 3 and (event.is_action_pressed(&"move_left", true) or event.is_action_pressed(&"ui_left", true)):
		_auto_speed(-1)
	elif mode == SETTINGS and _sel == 3 and (event.is_action_pressed(&"move_right", true) or event.is_action_pressed(&"ui_right", true)):
		_auto_speed(1)
	elif event.is_action_pressed(&"interact") or is_enter(event):
		_press()
	elif is_esc(event):
		if mode == TITLE:
			return
		if mode == PAUSE or _solo:
			_solo = false
			close()
		else:
			_back()
