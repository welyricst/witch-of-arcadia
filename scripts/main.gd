class_name Main
extends Node
## 主场景：装当前的场景和主角，管相机、切换世界、后期画面、界面、声音、换场景。

## 开始游戏时进的场景。
## 界面字体。字号只用 FONT_SIZE 的整数倍。
const FONT_PATH := "res://fonts/fusion-pixel-12px-zh_hans.woff2"
const FONT_SIZE := 12
## 第六段：玩家按满了切换键，却锁死了。
signal switch_jammed

const START_LEVEL := "res://scenes/levels/council_door.tscn"
const VIEW := Vector2(768, 432)


## 现在是不是英文。英文按单词换行、按英文标点分句；中文一个字一个字排。
static func english() -> bool:
	return TranslationServer.get_locale().begins_with("en")


## 耳机里说话时名字后面的小字（“（耳机）”）。英文的括号前面要留一个空格。
static func comm_suffix() -> String:
	var s := TranslationServer.translate(&"ui.comm_suffix")
	return (" " + s) if english() else String(s)


## 存档列表里单独显示的地名：英文的地名是按“Go to the Hall”写的，单独显示时去掉开头的 the，首字母大写。
static func place_title(key: String) -> String:
	var s := String(TranslationServer.translate(key))
	if english() and s.begins_with("the "):
		s = s.substr(4)
		s = s.left(1).to_upper() + s.substr(1)
	return s


## 文字框的换行方式：中文哪里都能断；英文不能把单词切开。
## 换行：中英文都按词断（自带 ICU 断行规则，中文的逗号句号不会跑到行首；原来中文是任意断行，策划 11/28 指出）。
static func wrap_mode() -> TextServer.AutowrapMode:
	return TextServer.AUTOWRAP_WORD_SMART
## 切换世界的聚焦，沿用《换乘》“电视机式”的做法，只是时间缩短了（《换乘》是按住 2.5 秒、全黑 1 秒）。
## 按住切换键多久切过去。
const HOLD_TIME := 2.3
## 聚焦推到最近时的倍数。
const FOCUS_ZOOM := 2.0
## 聚焦时画面抖动的幅度（游戏画面像素）。
const FOCUS_SHAKE := 3.0
## 聚焦满了以后全黑、全静音这么久，再换到另一个世界。
const SWITCH_BLACK_TIME := 0.6
## 换过去以后再黑这么久，画面才出现。
const SWITCH_REVEAL_DELAY := 0.3
## 画面出现时淡入用多久。
const SWITCH_REVEAL_TIME := 0.18
## 换过去之后耳朵“被捂住”多久才放开。
const MUFFLED_TIME := 1.5
## 按住聚焦时放电台杂音和低频，两个方向一样。（world_to_mind / world_to_real 试过，不用了。）
const SWITCH_NOISE := true
## 大字停留多久。
const TITLE_HOLD := 2.0
const BGM_DB := -9.0
const BGM_FADE := 0.4
## 换场景、音乐也跟着换的时候：旧曲随黑场淡出要多久，新曲淡入要多久（试玩反馈 11/28）。
const BGM_SCENE_OUT := 0.45
const BGM_SCENE_IN := 1.2

var level: Level
var hero: Hero
var dialogue: DialogueBox
var comm: CommStrip
var inventory: Inventory
var switch_icon: SwitchIcon
var menu: Menu
var backlog: Backlog
## 现在在哪个场景、从哪个出生点进来的（存档用）。
var level_path := ""
var level_spawn := ""
## 自检脚本在跑：不进标题画面，也不写自动存档。（自检要测标题和存档时加 --title。）
var _testing := OS.get_environment("DRIVE_SCRIPT") != "" and not ("--title" in OS.get_cmdline_user_args())

@onready var _world: Node2D = $World
@onready var _cam: Camera2D = $Camera
@onready var _post: ShaderMaterial = $Post/PostRect.material
@onready var _ui: CanvasLayer = $UI

var _root: Control
var _flash: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _prompt: Label
var _hint: Label
var _title: Label
var _bag: Button
## 右下角的按键提示条（策划 11/27 按界面包 v1.1 的布局）：[SHIFT] 切换世界　[TAB] 收集图鉴　回顾；底下垫一块提示条底板。
var _shift_hint: Button
var _keys_bg: NinePatchRect
## 结尾催切换（0~1，memory.gd 填）：右下角的 SHIFT 键帽一下一下地亮，右上角怀表跟着心跳（Guide 每帧读）。
var shift_glow := 0.0
## 结尾按住切换键的进度（0~1）：怀表跟着往另一面转；-1 = 不管。
var dial_turn := -1.0
const KEY_SHIFT_UP := preload("res://art/ui/keys/key_shift_normal.png")
const KEY_SHIFT_DOWN := preload("res://art/ui/keys/key_shift_pressed.png")
## 右上角的“回顾”：没有对话框的时候也能翻剧情回顾。
var _log_btn: Button
var _black: Label
var _toast: PanelContainer
var _toast_icon: TextureRect
var _toast_label: Label
var _toast_queue: Array[String] = []
var _toast_left := 0.0
var _bubbles: Array[Dictionary] = []
var _dev: PanelContainer

var _busy := false
var _focus := 0.0
## 场景脚本直接指定聚焦到多少（0~1）；-1 = 不管，照平时按住切换键的来。
var focus_override := -1.0
## 聚焦到多少就算“按满”（平时是 1）。广播室里读条读到一半就被卡住、被打断，场景脚本会把它调低。
var switch_at := 1.0
var _switching := false
var _need_release := false
var _cam_x := 0.0
## 过场里让镜头看别处（世界坐标 x）：NAN = 跟着主角。设了以后镜头慢慢移过去，清掉以后慢慢移回主角。
var cam_look := NAN
var _shake_left := 0.0
var _shake_time := 1.0
var _shake_amp := 0.0
var _t := 0.0
var _title_tween: Tween

var _bgm_id := ""
var _bgm_next := ""
var _bgm_last_pos := 0.0
var _bgm := {}
var _static: AudioStreamPlayer
var _lowpass: AudioEffectLowPassFilter
var _rumble: AudioStreamPlayer


func _ready() -> void:
	Game.main = self
	# 字不跟着窗口放大重新画，而是按 768×432 画好再整数放大，保持像素感。
	get_viewport().oversampling = false
	# 语言：默认英文，在标题画面的设置里改（存在设置文件里）。
	# 自检的脚本是按中文的对话页数写的，所以自检时默认中文；启动参数 --lang=en / --lang=zh 可以强制指定。
	Menu.lang = Menu.saved_lang()
	var locale := "zh_CN" if OS.get_environment("DRIVE_SCRIPT") != "" else Menu.lang
	for arg in OS.get_cmdline_user_args():
		if arg == "--lang=en":
			locale = "en"
		elif arg == "--lang=zh":
			locale = "zh_CN"
		elif arg == "--lang=saved":
			# 自检要测“在设置里换语言”的时候用：和玩家正常启动一样，用设置文件里存的
			locale = Menu.lang
	TranslationServer.set_locale(locale)
	_build_ui()
	_build_audio()
	_set_post(&"fade", 1.0)
	Menu.load_settings()
	if OS.get_environment("DRIVE_SCRIPT") != "":
		Save.wipe_test()
	Backlog.load_read()
	var start := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--level="):
			start = "res://scenes/levels/%s.tscn" % arg.trim_prefix("--level=")
	if start != "":
		change_level(start, "start")
	elif _testing:
		change_level(START_LEVEL, "start")
	else:
		to_title()


# ---------------------------------------------------------------- 标题、新游戏、读档

## 回到标题画面（刚启动也走这里）。
func to_title() -> void:
	menu.close()
	if level:
		_busy = true
		await _fade(1.0, 0.3)
		level.queue_free()
		level = null
		hero = null
		_busy = false
	set_prompt(null)
	clear_hint()
	clear_bubbles()
	comm.clear()
	letterbox(false)
	_bag.visible = false
	_shift_hint.visible = false
	_keys_bg.visible = false
	switch_icon.vanish()
	Game.reset()
	Backlog.clear()
	play_bgm("title")
	_bgm_rise = 1.6
	menu.open(Menu.TITLE)
	menu.fade_in()


## 结局：收掉场景，放制作人员名单，放完回标题。
func roll_credits() -> void:
	if level:
		_set_post(&"fade", 1.0)
		level.queue_free()
		level = null
		hero = null
	set_prompt(null)
	clear_hint()
	clear_bubbles()
	comm.clear()
	letterbox(false)
	_bag.visible = false
	_shift_hint.visible = false
	_keys_bg.visible = false
	menu.roll_credits()


func new_game() -> void:
	menu.close()
	Game.reset()
	Backlog.clear()
	change_level(START_LEVEL, "start")


## 章节目录：从某一章的开头开始玩。前面几章的事都算做过了（台词看过、东西拿到、机关开过）。
## name = 目录上的名字（翻译 key）；level / spawn = 从哪个场景的哪个出生点开始；world = 开始时在哪个世界；
## seen = 这些开头的台词全算看过；not_seen = 其中这几句不算；flags = 另外要立的旗；switch = 能不能切换世界。
const CHAPTERS := [
	{"name": "ch.1", "level": "", "spawn": "start", "world": "real", "seen": [], "flags": [], "seg": 1},
	{"name": "ch.2", "level": "quiet_room", "spawn": "start", "world": "real", "seen": ["s1_"], "flags": [], "seg": 2},
	{"name": "ch.3", "level": "street", "spawn": "quiet", "world": "mind", "seen": ["s1_", "s2_"], "flags": [],
		"seg": 3, "switch": true},
	{"name": "ch.4", "level": "basement", "spawn": "stairs", "world": "real", "seen": ["s1_", "s2_", "s3_"],
		"not_seen": ["s3_52"], "flags": ["firedoor_open", "power_on"], "seg": 4, "switch": true},
	{"name": "ch.5", "level": "street", "spawn": "firedoor", "world": "real", "seen": ["s1_", "s2_", "s3_", "s4_"],
		"not_seen": ["s3_52"], "flags": ["firedoor_open", "power_on"], "seg": 5, "switch": true},
	{"name": "ch.6", "level": "path_night", "spawn": "left", "world": "real",
		"seen": ["s1_", "s2_", "s3_", "s4_", "s5_"], "flags": ["firedoor_open", "power_on", "alarm", "deacons_gone"],
		"seg": 6, "switch": true, "switch_off": true},
	{"name": "ch.7", "level": "court", "spawn": "start", "world": "mind",
		"seen": ["s1_", "s2_", "s3_", "s4_", "s5_", "s6_0", "x_broadcast"], "not_seen": ["s6_09"],
		"flags": ["firedoor_open", "power_on", "alarm", "deacons_gone"], "seg": 6, "switch": true, "switch_off": true},
	{"name": "ch.8", "level": "memory", "spawn": "start", "world": "real",
		"seen": ["s1_", "s2_", "s3_", "s4_", "s5_", "s6_", "x_broadcast", "d"],
		"flags": ["firedoor_open", "power_on", "alarm", "deacons_gone", "court_done"], "seg": 7, "switch": true,
		"switch_off": true},
]


func start_chapter(n: int) -> void:
	var ch: Dictionary = CHAPTERS[n]
	if ch["level"] == "":
		new_game()
		return
	menu.close()
	Game.reset()
	Backlog.clear()
	var skip: Array = ch.get("not_seen", [])
	for id: String in Story.lines:
		if id in skip:
			continue
		for prefix: String in ch["seen"]:
			if id.begins_with(prefix):
				Game.set_flag("seen." + id)
				break
	for f: String in ch["flags"]:
		Game.set_flag(f)
	# 看过的台词里给过的收集物，都算拿到了
	for item: String in Game.item_defs:
		if Game.seen(str(Game.item_defs[item].get("source", ""))):
			Game.add_item(item, true)
	Game.segment = ch["seg"]
	Game.switch_unlocked = ch.get("switch", false)
	Game.switch_disabled = ch.get("switch_off", false)
	Game.set_flag("hint.inventory")
	Game.set_world(Game.MIND if ch["world"] == "mind" else Game.REAL)
	change_level("res://scenes/levels/%s.tscn" % ch["level"], ch["spawn"])


## 读档：还原剧情进度，回到存档时的场景和位置。
func load_game(slot: int) -> void:
	var d := Save.read(slot)
	if d.is_empty() or not ResourceLoader.exists(d["level"]):
		return
	menu.close()
	Backlog.clear()
	# 广播室里那个 Shift 大图标可能还挂在画面上：先收掉，要用的场景自己会再放出来
	switch_at = 1.0
	switch_icon.stay_down = false
	switch_icon.vanish()
	Game.from_dict(d)
	await change_level(d["level"], d.get("spawn", "start"), false)
	if hero and d.has("x") and not hero.frozen:
		hero.position.x = clampf(float(d["x"]), 20.0, level.width - 20.0)
		_cam_x = hero.position.x
		_update_camera(1.0)


# ---------------------------------------------------------------- 状态

## 玩家现在能不能自由走动、交互。
func player_free() -> bool:
	return not _busy and not _switching and _focus <= 0.0 and not inventory.visible and not menu.visible and not backlog.visible


func can_switch() -> bool:
	return Game.switch_unlocked and not Game.switch_disabled and level != null and level.has_mind() \
			and level.can_switch() and (not Story.busy or Story.allow_switch) and not _busy and not inventory.visible \
			and (not hero.frozen or Game.switch_hook.is_valid())


# ---------------------------------------------------------------- 换场景

func change_level(path: String, spawn: String, autosave := true) -> void:
	_busy = true
	level_path = path
	level_spawn = spawn
	set_prompt(null)
	clear_hint()
	clear_bubbles()
	comm.clear()
	var bgm_changed := false
	if level:
		# 下一个场景放别的曲子（或者没有音乐）：旧曲跟着画面一起暗下去，不要黑屏那一下突然断掉
		if _scene_bgm(path) != _bgm_id:
			_release_bgm(BGM_SCENE_OUT)
			bgm_changed = true
		await _fade(1.0, 0.25)
		level.queue_free()
		level = null
		hero = null
	level = (load(path) as PackedScene).instantiate()
	_world.add_child(level)
	hero = Hero.new()
	hero.name = "Hero"
	hero.level = level
	hero.position = level.spawn_point(spawn)
	level.add_child(hero)
	level.hero = hero
	hero.face(1 if hero.position.x < level.width * 0.5 else -1)
	hero.scale = Vector2.ONE * level.char_factor
	hero.set_reflect(level.old_mirror())
	if not level.has_mind():
		Game.set_world(Game.REAL)
	level.apply_world(Game.world)
	_cam_x = hero.position.x
	_update_camera(1.0)
	play_bgm(level.bgm)
	if bgm_changed:
		_bgm_rise = BGM_SCENE_IN
	# 有的场景进来要先黑着（开场的日期卡），由它自己负责亮起来。
	if not level.keep_black(spawn):
		await _fade(0.0, 0.35)
	_busy = false
	if level.title_key != "" and not Game.flag("title." + path):
		Game.set_flag("title." + path)
		slam_title(level.title_key)
	# 每进一个场景自动存一次档（0 号档）
	if autosave and not _testing:
		Save.write(0)
	level.enter(spawn)


## 剧情到了一个节点、但没有换场景：补存一次自动存档（法庭打完）。
func autosave() -> void:
	if not _testing:
		Save.write(0)


## 从黑里亮起来。
func fade_in(seconds := 0.6) -> void:
	await _fade(0.0, seconds)


func _fade(to: float, duration: float) -> void:
	var from: float = _post.get_shader_parameter(&"fade")
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _set_post(&"fade", v), from, to, duration)
	await tw.finished


## 光影加强版的后期：暗部偏冷、四角压暗、加一点颗粒（数值照《换乘》的车厢）。
func rich_post() -> void:
	get_viewport().use_hdr_2d = true
	_set_post(&"shadow_tint_amount", 0.28)
	_set_post(&"vignette_strength", 0.5)
	_set_post(&"grain_amount", 0.02)


func _set_post(param: StringName, v: Variant) -> void:
	_post.set_shader_parameter(param, v)


# ---------------------------------------------------------------- 每帧

func _process(delta: float) -> void:
	_t += delta
	# 标题画面上没有场景，但音乐照样要淡入
	_update_bgm(delta)
	if level == null or hero == null:
		return
	_update_switch(delta)
	switch_icon.progress = _focus
	_update_camera(delta)
	_update_prompt()
	_update_toast(delta)
	_update_bubbles(delta)
	if _hud_world != Game.world:
		_skin_hud()
	# 右上角两个按钮：用不了的时候收起来（换场景的黑屏、没有对话框的过场、别的界面盖着），和任务条一样淡出淡入。
	# 图鉴一直在（对话的时候也能点）；回顾在对话的时候让给对话框自己那一个。
	var hud_ok := not _busy and not inventory.visible and not menu.visible and not backlog.visible \
			and (not Game.busy_cutscene or dialogue.visible)
	# 提示条在右下角，对话框出来的时候收起（不然叠在对话框上）；Tab 照样能开图鉴
	var bar_ok := hud_ok and not dialogue.visible
	_fade_hud(_bag, bar_ok, delta)
	_fade_hud(_log_btn, bar_ok and not Backlog.entries.is_empty(), delta)
	_fade_hud(_shift_hint, bar_ok and Game.switch_unlocked, delta)
	# 结尾催切换：SHIFT 键帽跟着怀表的心跳一下一下地亮；按住的时候换成按下去的键帽
	var glow := shift_glow * (0.5 + 0.5 * sin(_t * TAU / 1.2))
	_shift_hint.self_modulate = Color.WHITE * (1.0 + glow * 0.6) if shift_glow > 0.0 else Color.WHITE
	var pressed := shift_glow > 0.0 and Input.is_action_pressed(&"switch_world")
	var key_tex: Texture2D = KEY_SHIFT_DOWN if pressed else KEY_SHIFT_UP
	if _shift_hint.icon != key_tex:
		_shift_hint.icon = key_tex
	_layout_keys()
	# 第一次能自己走动的时候，提示跳和跑
	if not Game.flag("hint.move") and player_free() and not Story.busy and not Game.busy_cutscene:
		Game.set_flag("hint.move")
		hint_for("ui.move_hint", 7.0)
	if _hint.visible:
		_hint.modulate.a = 0.7 + sin(_t * 3.0) * 0.3


## 镜头往前猛推的量（0 = 不推，0.06 = 放大 6%），法庭出示对了时拉起来再弹回。
var cam_punch := 0.0


func _update_camera(delta: float) -> void:
	var e := smoothstep(0.0, 1.0, _focus)
	var z := lerpf(1.0, FOCUS_ZOOM, e) * (1.0 + cam_punch)
	var half := VIEW * 0.5 / z
	var follow := hero.position.x if is_nan(cam_look) else cam_look
	# 平时紧跟主角；看别处、或者看完正往回移（离主角还远）的时候慢一点
	var rate := 9.0 if is_nan(cam_look) and absf(_cam_x - hero.position.x) < 40.0 else 3.0
	_cam_x = lerpf(_cam_x, follow, 1.0 - exp(-delta * rate))
	var want := Vector2(lerpf(_cam_x, hero.position.x, e), lerpf(VIEW.y * 0.5, hero.position.y - hero.height() * 0.55, e))
	want.x = clampf(want.x, half.x, maxf(level.width - half.x, half.x))
	want.y = clampf(want.y, half.y, VIEW.y - half.y)
	_cam.position = want
	_cam.zoom = Vector2(z, z)
	var wobble := Vector2(sin(_t * 31.0) + sin(_t * 57.0) * 0.5, cos(_t * 27.0) + cos(_t * 61.0) * 0.5) / 1.5
	_cam.offset = wobble * FOCUS_SHAKE * e
	if _shake_left > 0.0:
		_shake_left -= delta
		_cam.offset += wobble * _shake_amp * clampf(_shake_left / _shake_time, 0.0, 1.0)


## 镜头震一下：amp 是幅度（游戏画面像素），seconds 是多久震完。
func shake(amp: float, seconds: float) -> void:
	_shake_amp = amp
	_shake_time = maxf(seconds, 0.01)
	_shake_left = seconds


## 世界里的一个点在屏幕上的位置（游戏画面像素）。
func to_screen(world_pos: Vector2) -> Vector2:
	return (world_pos - _cam.position - _cam.offset) * _cam.zoom.x + VIEW * 0.5


# ---------------------------------------------------------------- 切换世界（按住聚焦）

func _update_switch(delta: float) -> void:
	var held := Input.is_action_pressed(&"switch_world")
	if not held:
		_need_release = false
	if _switching:
		pass
	elif focus_override >= 0.0:
		# 场景自己管聚焦到多少（结局：只稍微聚焦一点，不真的切换）
		_focus = focus_override
	elif held and not _need_release and can_switch():
		_focus = minf(_focus + delta / HOLD_TIME, 1.0)
		if _focus >= switch_at:
			_do_switch()
	else:
		_focus = move_toward(_focus, 0.0, delta / 0.25)
	_apply_focus()


func _apply_focus() -> void:
	_set_post(&"focus", _focus)
	_set_post(&"focus_center", to_screen(hero.position - Vector2(0, hero.height() * 0.55)) / VIEW)
	if _switching:
		return
	# 别的声音很快被屏蔽，只剩杂音越来越近，最后低频往上涌。
	# 杂音从很轻一路变大，越到后面涨得越快；满了的那一瞬间一刀切黑。
	_set_loop(_static, lerpf(0.015, 0.38, pow(_focus, 1.6)) if SWITCH_NOISE and _focus > 0.0 else 0.0)
	_set_loop(_rumble, smoothstep(0.6, 1.0, _focus) * 0.14 if SWITCH_NOISE else 0.0)
	var bus := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_volume_db(bus, lerpf(0.0, -24.0, clampf(_focus * 2.5, 0.0, 1.0)))
	_lowpass.cutoff_hz = lerpf(20000.0, 400.0, clampf(_focus * 4.0, 0.0, 1.0))


## 聚焦满了：所有声音一刀切断、全黑；黑着的时候换到另一个世界；
## 先只有闷声，画面再亮起来，耳朵慢慢放开。
func _do_switch() -> void:
	if Game.switch_hook.is_valid():
		_switching = true
		_need_release = true
		await Game.switch_hook.call()
		_switching = false
		return
	if Game.switch_jam:
		_jam()
		return
	_switching = true
	Story.abort()
	_need_release = true
	var bus := AudioServer.get_bus_index(&"Music")
	_static.stop()
	_rumble.stop()
	AudioServer.set_bus_mute(bus, true)
	# 聚焦满了：拍下这一刻（还在聚焦的画面），底下立刻换世界，旧画面从主角身上“突然展开”
	# （美术特效包“世界切换 v1.0”，策划 11/27：放在我们的聚焦后面，不再黑屏）
	var to_mind := Game.world == Game.REAL
	var origin := VIEW * 0.5
	if level and level.hero:
		origin = to_screen(level.hero.position + Vector2(0, -level.hero.height() * 0.5))
	# 无窗口跑自检时没有画面：直接切，不播展开
	var fx: WorldSwitchFx = null
	if DisplayServer.get_name() != "headless":
		# 拍的这一帧不带界面（对话框、怀表、提示条）：切换会打断对话，对话框立刻收起，
		# 拍进去的话会被展开放大、打成马赛克（策划 11/28）。藏起界面重画一帧再拍，拍完马上放回来（不上屏，看不出闪）。
		_ui.visible = false
		RenderingServer.force_draw(false)
		fx = WorldSwitchFx.capture(self, origin)
		_ui.visible = true

	Game.set_world(Game.MIND if to_mind else Game.REAL)
	level.apply_world(Game.world)
	clear_hint()
	_focus = 0.0
	_apply_focus()
	_snap_bgm()
	_lowpass.cutoff_hz = 350.0
	AudioServer.set_bus_volume_db(bus, 0.0)
	AudioServer.set_bus_mute(bus, false)
	create_tween().tween_property(_lowpass, ^"cutoff_hz", 20000.0, MUFFLED_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	# 展开的同时响大字标题的那一声“咚”；切换的这一下压低 6 dB（策划 11/28：全游戏最响，稍微小一点）
	play_sfx("slam", -6.0)
	if fx:
		await fx.play(to_mind)
	_switching = false
	level.world_switched()


# 下面三个给 switch_hook 用：把“切换”拆成几步，场景脚本自己拼。

## 聚焦满了：声音一刀切断，全黑。
func cut_to_black() -> void:
	_static.stop()
	_rumble.stop()
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	_set_post(&"fade", 1.0)
	_focus = 0.0
	_apply_focus()
	switch_icon.vanish()


## 从黑里出来：和平时切换完一样，一声“咚”，很快亮起来，耳朵慢慢放开。
func reveal_from_black() -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	_lowpass.cutoff_hz = 350.0
	AudioServer.set_bus_volume_db(bus, 0.0)
	AudioServer.set_bus_mute(bus, false)
	create_tween().tween_property(_lowpass, ^"cutoff_hz", 20000.0, MUFFLED_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_EXPO)
	play_sfx("slam")
	await _fade(0.0, SWITCH_REVEAL_TIME)


## 聚焦满了却没黑下去：杂音戛然而止，镜头弹回原样。
func snap_out_of_focus() -> void:
	_static.stop()
	_rumble.stop()
	var bus := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_volume_db(bus, 0.0)
	_lowpass.cutoff_hz = 20000.0
	_focus = 0.0
	_apply_focus()


## 切换键锁死：聚焦满了，却切不过去。一声卡死的响、画面泛红抖一下，然后什么都没发生。
func _jam() -> void:
	_switching = true
	_need_release = true
	_static.stop()
	_rumble.stop()
	var bus := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_volume_db(bus, 0.0)
	_lowpass.cutoff_hz = 20000.0
	_focus = 0.0
	_apply_focus()
	play_sfx("switch_jam", 2.0)
	shake(7.0, 0.5)
	flash(Color(0.75, 0.05, 0.05), 0.55, 0.5)
	await get_tree().create_timer(0.6).timeout
	_switching = false
	switch_jammed.emit()


## 界面的根节点：场景脚本要往界面上临时加东西（钉在上方的红字、黑屏弹字）时用。
func ui_root() -> Control:
	return _root


## 全屏闪一下：从 strength 的不透明度淡到没有。
func flash(color: Color, seconds: float, strength := 1.0) -> void:
	_flash.color = Color(color, strength)
	_flash.visible = true
	var tw := create_tween()
	tw.tween_property(_flash, ^"color:a", 0.0, seconds)
	tw.tween_callback(func() -> void: _flash.visible = false)


## 上面那条黑边现在多高（任务提示要让开它）。
func bar_height() -> float:
	return _bar_top.size.y


## 上下压黑边（法庭正式开始）。
func letterbox(on: bool) -> void:
	var h := 22.0 if on else 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_bar_top, ^"size:y", h, 0.5)
	tw.tween_property(_bar_bottom, ^"position:y", VIEW.y - h, 0.5)
	tw.tween_property(_bar_bottom, ^"size:y", h, 0.5)


# ---------------------------------------------------------------- 交互提示、按键提示

func set_prompt(e: Entity) -> void:
	_prompt.visible = e != null
	if e:
		var text := tr(e.prompt)
		if e.prompt_arg != "":
			# 地名：有两个世界的地方，在阿卡迪亚里叫另一个名字（街道 / 一层走廊）
			var place := e.prompt_arg
			if Game.world == Game.MIND and tr(place + ".mind") != place + ".mind":
				place += ".mind"
			text = text % tr(place)
		_prompt.text = "E  " + text
		_prompt.set_meta(&"at", e)


func _update_prompt() -> void:
	if not _prompt.visible:
		return
	var e: Entity = _prompt.get_meta(&"at")
	if not is_instance_valid(e):
		_prompt.visible = false
		return
	_prompt.reset_size()
	var p := to_screen(e.position - Vector2(0, e.top() + 12.0 + e.tag_gap()))
	_prompt.position = Vector2(clampf(p.x - _prompt.size.x * 0.5, 4.0, VIEW.x - _prompt.size.x - 4.0),
			clampf(p.y - _prompt.size.y, 4.0, VIEW.y - 40.0))


## 屏幕下方的按键提示（文案表里的“界面提示”），一直留到 clear_hint。
func show_hint(key: String) -> void:
	_hint.text = tr(key)
	_hint.visible = true


## 提示显示几秒就自己收掉（中间被别的提示顶掉就不管了）。
func hint_for(key: String, seconds: float) -> void:
	show_hint(key)
	var text := _hint.text
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _hint.visible and _hint.text == text:
			clear_hint())


## 点了右上角的图鉴按钮：和按 Tab 一样。
func _bag_pressed() -> void:
	if Game.demanding:
		# 法庭上正等着出示：当作按了一下 Tab
		Input.action_press(&"inventory")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release(&"inventory")
	elif bag_ready():
		inventory.open()


## 现在能不能翻图鉴：自由走动的时候，或者对话框开着的时候（对话停在原地，关掉图鉴接着说）。
func bag_ready() -> bool:
	if level == null or _busy or inventory.visible or menu.visible or backlog.visible:
		return false
	if dialogue.visible:
		return true
	return player_free() and not Story.busy and not Game.busy_cutscene


## 图鉴按钮在屏幕上占的地方（对话框用：点在它上面不算“下一句”）。
func bag_rect() -> Rect2:
	return _bag.get_global_rect() if _bag.visible else Rect2()


func _fade_hud(b: Button, on: bool, delta: float) -> void:
	b.modulate.a = move_toward(b.modulate.a, 1.0 if on else 0.0, delta * 4.0)
	b.visible = b.modulate.a > 0.01


func clear_hint() -> void:
	_hint.visible = false


func hint_visible() -> bool:
	return _hint.visible


# ---------------------------------------------------------------- 头顶气泡

## 在世界里某个东西的头顶冒一句话，不打断走动。at 是 Node2D 或者世界坐标；height 是离它脚底多高。
func bubble(at: Variant, text: String, seconds := 2.6, height := 110.0) -> void:
	var l := _pill_label(12)
	l.text = text
	l.visible = true
	l.modulate.a = 0.0
	_root.add_child(l)
	_root.move_child(l, 0)
	_bubbles.append({"label": l, "at": at, "left": seconds, "total": seconds, "h": height})


func _update_bubbles(delta: float) -> void:
	for b: Dictionary in _bubbles.duplicate():
		var l: Label = b["label"]
		b["left"] -= delta
		var at: Variant = b["at"]
		if b["left"] <= 0.0 or (at is Node2D and not is_instance_valid(at)):
			l.queue_free()
			_bubbles.erase(b)
			continue
		var pos: Vector2 = at.global_position if at is Node2D else at
		var p := to_screen(pos - Vector2(0, b["h"]))
		l.reset_size()
		l.position = Vector2(clampf(p.x - l.size.x * 0.5, 4.0, VIEW.x - l.size.x - 4.0), clampf(p.y - l.size.y, 4.0, VIEW.y - 60.0))
		l.modulate.a = clampf(minf(b["left"] / 0.3, (b["total"] - b["left"]) / 0.2), 0.0, 1.0)


func clear_bubbles() -> void:
	for b: Dictionary in _bubbles:
		b["label"].queue_free()
	_bubbles.clear()


# ---------------------------------------------------------------- 大字、黑屏上的字

## 场景名大字：没有过渡，直接砸出来，“咚”一声，停一会儿直接消失。
func slam_title(key: String) -> void:
	if _title_tween:
		_title_tween.kill()
	_title.text = tr(key)
	var font := _title.get_theme_font(&"font")
	# 像素字只用 12 的整数倍：从 180 往下找，找到一行放得下的最大的那个。
	var fs := 180
	while fs > FONT_SIZE and font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > VIEW.x * 0.94:
		fs -= FONT_SIZE
	_title.add_theme_font_size_override(&"font_size", fs)
	_title.visible = true
	play_sfx("slam")
	_title_tween = create_tween()
	_title_tween.tween_interval(TITLE_HOLD)
	_title_tween.tween_callback(func() -> void: _title.visible = false)
	await _title_tween.finished


## 全黑的画面上出一行字，按键继续。
func black_text(key: String) -> void:
	_set_post(&"fade", 1.0)
	_black.text = tr(key).replace(DialogueBox.PAUSE_TAG, "")
	_black.visible = true
	play_sfx("boom")
	await get_tree().create_timer(1.2).timeout
	# 回顾、菜单开着的时候按的键不算
	while not Input.is_action_just_pressed(&"advance") or backlog.visible or menu.visible:
		await get_tree().process_frame
	_black.visible = false


## 日期卡：全黑，中间一行字，停一会儿自己过去（不用按键）。调用前后画面都是黑的，由调用的地方负责再亮起来。
func date_card(key: String, seconds := 2.4) -> void:
	_set_post(&"fade", 1.0)
	_black.text = tr(key)
	_black.modulate.a = 0.0
	_black.visible = true
	var tw := create_tween()
	tw.tween_property(_black, ^"modulate:a", 1.0, 0.6)
	tw.tween_interval(seconds)
	tw.tween_property(_black, ^"modulate:a", 0.0, 0.6)
	await tw.finished
	_black.visible = false
	_black.modulate.a = 1.0


# ---------------------------------------------------------------- 获得收集物的提示

func toast_item(id: String) -> void:
	_toast_queue.append(id)


func _update_toast(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.modulate.a = clampf(minf(_toast_left / 0.3, (2.6 - _toast_left) / 0.2), 0.0, 1.0)
		var want := maxf((VIEW.x - _toast.size.x) * 0.5, comm.right_edge() + 10.0)
		_toast.position.x = move_toward(_toast.position.x, want, delta * 600.0)
		if _toast_left <= 0.0:
			_toast.visible = false
	elif not _toast_queue.is_empty():
		var id: String = _toast_queue.pop_front()
		_toast_icon.texture = Art.icon(id)
		_toast_icon.visible = _toast_icon.texture != null
		_toast_label.text = tr(&"ui.got") + "　" + tr(Game.item_defs[id]["name"])
		_toast.visible = true
		_toast.modulate.a = 0.0
		_toast.reset_size()
		# 居中；耳机消息框（左上角）正显示的话往右让开它，不压在它边上（策划 11/28）
		_toast.position = Vector2(maxf((VIEW.x - _toast.size.x) * 0.5, comm.right_edge() + 10.0), 40)
		_toast_left = 2.6


# ---------------------------------------------------------------- 声音

func _build_audio() -> void:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, &"Music")
	AudioServer.set_bus_send(idx, &"Master")
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(idx, _lowpass)
	for w: StringName in [Game.REAL, Game.MIND]:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = -80.0
		add_child(p)
		_bgm[w] = p
	_static = _loop_player("static")
	_rumble = _loop_player("rumble")


func _loop_player(sfx_name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = Sfx.stream(sfx_name)
	add_child(p)
	return p


func _set_loop(player: AudioStreamPlayer, linear: float) -> void:
	if linear <= 0.001:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(linear)
	if not player.playing:
		player.play()


## 换背景音乐。成对的曲子（现实版 / 黄金乡版）两首同时从头播，一首开一首静音，
## 切换世界时交叉淡入淡出，位置一直对齐。
## 整体音乐音量（0~1），结尾慢慢收掉用；片尾开始时回到 1。
var bgm_gain := 1.0


## 新曲音量往上走的速度（几秒走满）；换场景时临时调慢，走满以后回到 BGM_FADE。
var _bgm_rise := BGM_FADE


## 场景文件里写的背景音乐（不用先把场景实例化出来）。
func _scene_bgm(path: String) -> String:
	var st := (load(path) as PackedScene).get_state()
	for i in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == &"bgm":
			return String(st.get_node_property_value(0, i))
	return ""


## 现在这首（两个世界的两轨）交给临时播放器，在 seconds 秒里淡出后删掉；原位换上空的播放器等下一首。
func _release_bgm(seconds: float) -> void:
	_bgm_next = ""
	_bgm_id = ""
	for w: StringName in _bgm.keys():
		var old: AudioStreamPlayer = _bgm[w]
		var p := AudioStreamPlayer.new()
		p.bus = old.bus
		p.volume_db = -80.0
		add_child(p)
		_bgm[w] = p
		if not old.playing:
			old.queue_free()
			continue
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: old.volume_db = linear_to_db(maxf(v, 0.0001)) + BGM_DB,
				db_to_linear(old.volume_db - BGM_DB), 0.0, seconds)
		tw.tween_callback(old.queue_free)


func play_bgm(id: String) -> void:
	_bgm_next = ""
	_bgm_rise = BGM_FADE
	if id == _bgm_id:
		return
	_bgm_id = id
	var b := Art.bgm(id) if id != "" else {}
	for w: StringName in _bgm:
		var p: AudioStreamPlayer = _bgm[w]
		p.stop()
		p.stream = b.get(String(w))
		p.volume_db = -80.0
		if p.stream:
			if p.stream is AudioStreamOggVorbis:
				p.stream.loop = b["loop"]
			p.play()


## 不等交叉淡入淡出，音乐直接跳到当前世界那一首（切换时黑着换）。
## 换音乐，但不硬切：等现在这一段播到头（循环点）再从头放新的一段，接得上拍子。
## 现在没在放音乐的话马上开始。要硬切（音乐骤停）用 play_bgm。
func queue_bgm(id: String) -> void:
	if id == _bgm_id:
		_bgm_next = ""
		return
	if _bgm_id == "" or not (_bgm[Game.REAL] as AudioStreamPlayer).playing:
		_bgm_next = ""
		play_bgm(id)
		_snap_bgm()
		return
	_bgm_next = id
	_bgm_last_pos = (_bgm[Game.REAL] as AudioStreamPlayer).get_playback_position()


func _snap_bgm() -> void:
	_bgm_rise = BGM_FADE
	_update_bgm(BGM_FADE)


func _update_bgm(delta: float) -> void:
	# 排着队的下一段：这一段的播放位置跳回去了（过了循环点）或者放完了，就接上
	if _bgm_next != "":
		var cur_p: AudioStreamPlayer = _bgm[Game.REAL]
		var pos := cur_p.get_playback_position()
		if not cur_p.playing or pos + 0.3 < _bgm_last_pos:
			var next := _bgm_next
			_bgm_next = ""
			play_bgm(next)
			_snap_bgm()
			return
		_bgm_last_pos = pos
	var mind_p: AudioStreamPlayer = _bgm[Game.MIND]
	var in_mind := Game.world == Game.MIND and mind_p.stream != null
	for w: StringName in _bgm:
		var p: AudioStreamPlayer = _bgm[w]
		if p.stream == null:
			continue
		var on := (w == Game.MIND) == in_mind
		var cur := db_to_linear(p.volume_db - BGM_DB)
		var target := bgm_gain if on else 0.0
		cur = move_toward(cur, target, delta / (_bgm_rise if cur < target else BGM_FADE))
		if on and cur >= target:
			_bgm_rise = BGM_FADE
		p.volume_db = linear_to_db(maxf(cur, 0.0001)) + BGM_DB


## 放一个音效。返回播放器（要中途停掉、改音量的时候用）；没有这个音效返回 null。
func play_sfx(sfx_name: String, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	var s := Sfx.stream(sfx_name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


# ---------------------------------------------------------------- 界面搭建

func _build_ui() -> void:
	# 像素字：缝合像素字体（Fusion Pixel Font，12 像素，OFL 许可，文件和许可证在 fonts/）。
	# 它是按 12 像素一格画的，所以字号只用 12 的整数倍（12、24、36……），别的字号笔画会不齐。
	# 字按游戏画面的分辨率画、再整数放大（见 _ready 里关掉的 oversampling），每一笔都是整像素。
	var font: FontFile = load(FONT_PATH)
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.hinting = TextServer.HINTING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	# 字体里没有的字，退回系统字体。
	var fallback := SystemFont.new()
	fallback.font_names = PackedStringArray(["SimSun", "Microsoft YaHei UI", "PingFang SC", "Noto Sans CJK SC", "sans-serif"])
	fallback.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.fallbacks = [fallback]
	var theme := Theme.new()
	theme.default_font = font
	theme.default_font_size = FONT_SIZE

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = theme
	_ui.add_child(_root)

	_root.add_child(Guide.new())

	# 全屏闪光、上下黑边：垫在别的界面下面。闪光在黑边下面（策划 11/28：原来闪白时黑边被盖成灰框）
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	_root.add_child(_flash)
	_bar_top = ColorRect.new()
	_bar_top.color = Color.BLACK
	_bar_top.size = Vector2(VIEW.x, 0)
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar_top)
	_bar_bottom = ColorRect.new()
	_bar_bottom.color = Color.BLACK
	_bar_bottom.position = Vector2(0, VIEW.y)
	_bar_bottom.size = Vector2(VIEW.x, 0)
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar_bottom)

	comm = CommStrip.new()
	_root.add_child(comm)

	_prompt = _pill_label(12)
	_root.add_child(_prompt)

	_hint = _pill_label(12)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.position.y = VIEW.y - 110.0
	_root.add_child(_hint)

	_toast = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.05, 0.075, 0.9)
	sb.border_color = Color(0.96, 0.76, 0.28)
	sb.border_width_bottom = 2
	sb.set_content_margin_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	_toast.add_theme_stylebox_override(&"panel", sb)
	_toast.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	_toast.add_child(row)
	_toast_icon = TextureRect.new()
	_toast_icon.custom_minimum_size = Vector2(28, 28)
	_toast_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_toast_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_toast_icon)
	_toast_label = Label.new()
	row.add_child(_toast_label)
	_root.add_child(_toast)

	switch_icon = SwitchIcon.new()
	_root.add_child(switch_icon)

	dialogue = DialogueBox.new()
	_root.add_child(dialogue)
	inventory = Inventory.new()
	_root.add_child(inventory)

	_title = Label.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_color_override(&"font_color", Color(1.0, 0.95, 0.82))
	_title.visible = false
	_root.add_child(_title)
	# 右上角常驻：提醒 Tab 能打开图鉴，也可以直接点
	_keys_bg = NinePatchRect.new()
	_keys_bg.texture = load("res://art/ui/keys/hint_pill_9patch.png")
	_keys_bg.patch_margin_left = 6
	_keys_bg.patch_margin_right = 6
	_keys_bg.patch_margin_top = 5
	_keys_bg.patch_margin_bottom = 5
	_keys_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_keys_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys_bg.visible = false
	_root.add_child(_keys_bg)
	_shift_hint = Button.new()
	_shift_hint.text = tr(&"ui.switch_world")
	_shift_hint.icon = KEY_SHIFT_UP
	_shift_hint.focus_mode = Control.FOCUS_NONE
	_shift_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shift_hint.add_theme_font_size_override(&"font_size", 12)
	_shift_hint.visible = false
	_shift_hint.modulate.a = 0.0
	_root.add_child(_shift_hint)
	_bag = Button.new()
	_bag.text = tr(&"ui.inventory")
	_bag.icon = load("res://art/ui/keys/key_tab_normal.png")
	_bag.focus_mode = Control.FOCUS_NONE
	_bag.add_theme_font_size_override(&"font_size", 12)
	_bag.visible = false
	_shift_hint.visible = false
	_keys_bg.visible = false
	_bag.modulate.a = 0.0
	_bag.pressed.connect(_bag_pressed)
	_root.add_child(_bag)
	_log_btn = DialogueBox.make_button("log", tr(&"ui.log"))
	_log_btn.visible = false
	_log_btn.modulate.a = 0.0
	_log_btn.pressed.connect(func() -> void: backlog.open())
	_root.add_child(_log_btn)
	_skin_hud()
	# 标题 / 暂停 / 存读档 / 设置 / 制作人员，盖在所有界面上面
	# 剧情回顾：盖在对话框上面、菜单下面
	backlog = Backlog.new()
	_root.add_child(backlog)
	menu = Menu.new()
	_root.add_child(menu)

	_black = Label.new()
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_black.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_black.add_theme_font_size_override(&"font_size", 24)
	_black.visible = false
	_root.add_child(_black)

	UiSkin.register_cursors()
	if OS.is_debug_build():
		_build_dev()


## 右上角常驻的两个按钮（回顾、图鉴）：底板跟着世界换，靠右排好。
var _hud_world: StringName = &""


func _skin_hud() -> void:
	_hud_world = Game.world
	for b: Button in [_shift_hint, _bag, _log_btn]:
		UiSkin.small_button(b, Game.world)
		# 放在提示条底板上，自己不要底板
		for n: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var e := StyleBoxEmpty.new()
			e.content_margin_left = 3
			e.content_margin_right = 3
			e.content_margin_top = 1
			e.content_margin_bottom = 1
			b.add_theme_stylebox_override(n, e)
		b.add_theme_constant_override(&"h_separation", 4)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.reset_size()
	_layout_keys()


## 右下角提示条：看得见的几项从右往左排，底板包住它们。
func _layout_keys() -> void:
	var x := VIEW.x - 14.0
	var y := VIEW.y - 26.0
	var left := x
	var a := 0.0
	for b: Button in [_log_btn, _bag, _shift_hint]:
		if not b.visible:
			continue
		x -= b.size.x
		b.position = Vector2(x, y + (18.0 - b.size.y) * 0.5)
		left = x
		x -= 6.0
		a = maxf(a, b.modulate.a)
	_keys_bg.visible = a > 0.01
	_keys_bg.modulate.a = a
	_keys_bg.position = Vector2(left - 6.0, y - 1.0)
	_keys_bg.size = Vector2(VIEW.x - 8.0 - (left - 6.0), 20.0)


func _pill_label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override(&"font_size", font_size)
	# 底板用美术的交互提示九宫格（FX15，金边）；试玩反馈 11/28：原来的深色圆角块没有包边，和整套 UI 不统一
	var sb := StyleBoxTexture.new()
	sb.texture = Art.tex("fx/guide/pill.png")
	sb.set_texture_margin_all(4)
	sb.set_content_margin_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	l.add_theme_stylebox_override(&"normal", sb)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.visible = false
	return l


# ---------------------------------------------------------------- 输入

## 滚轮往上 / PageUp 打开剧情回顾只在播对话的时候有效（对话框自己管，见 dialogue_box.gd）。
## 没有对话框的时候（自由走动、图鉴开着、等着出示）只能点右上角的“回顾”按钮：
## 图鉴里长简介要用滚轮滚，不能一滚就跳进回顾。

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"inventory") and player_free() and not Story.busy and level != null \
			and not Game.demanding and not Game.busy_cutscene:
		get_viewport().set_input_as_handled()
		inventory.open()
	elif Menu.is_esc(event) and level != null and player_free() and not Story.busy \
			and not Game.demanding and not Game.busy_cutscene:
		# Esc：暂停菜单（存档、读档、设置、回标题）
		get_viewport().set_input_as_handled()
		menu.open(Menu.PAUSE)
	elif event.is_action_pressed(&"dev_menu") and _dev:
		_dev.visible = not _dev.visible


# ---------------------------------------------------------------- 开发菜单（只有开发版有，F1）

func _build_dev() -> void:
	_dev = PanelContainer.new()
	_dev.position = Vector2(VIEW.x - 190, 20)
	_dev.visible = false
	# 关卡多，菜单可以滚动；常用的两个按钮放最上面
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(170, VIEW.y - 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_dev.add_child(scroll)
	var col := VBoxContainer.new()
	scroll.add_child(col)
	_dev_button(col, "给全部收集物", func() -> void:
		for id in Game.item_order:
			Game.add_item(id, true))
	_dev_button(col, "解锁切换", func() -> void: Game.switch_unlocked = true)
	var dir := DirAccess.open("res://scenes/levels")
	if dir:
		for raw in dir.get_files():
			# 导出包里场景文件带 .remap 后缀（网页调试版排查时发现列表是空的）
			var f := raw.trim_suffix(".remap")
			if f.ends_with(".tscn"):
				var path := "res://scenes/levels/" + f
				_dev_button(col, "去 " + f.get_basename(), func() -> void:
					_dev.visible = false
					change_level(path, "start"))
	_root.add_child(_dev)


func _dev_button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override(&"font_size", 12)
	b.pressed.connect(action)
	parent.add_child(b)
