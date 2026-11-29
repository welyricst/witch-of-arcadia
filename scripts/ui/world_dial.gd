class_name WorldDial
extends Node2D
## 右上角的双界怀表（界面包“双界怀表 v1.1”，策划 11/27 替换左下角那块小怀表）。
## 现实露冷银的那一面、阿卡迪亚露金紫的那一面；世界一换就播转过去的那几帧；平时表盘上的宝石慢慢闪。
## 下面一块名牌写当前是哪个世界（牌子上的字是游戏里写的，中英文都对）。
## 切不了的时候整块变灰；广播室那次以后盖上一层黑紫的裂纹、歪着（和原来的怀表一样，不再变回原样）。
## 位置是表盘画布的左上角（64×64）。

const DIR := "res://art/ui/world_dial/"
const IDLE_FPS := 2.0
const TURN_FPS := 24.0

## 0 = 原色，1 = 全灰（切不了）。
var grey := 0.0
## 结尾催一下（0~1）：表盘像心跳一样一下一下地亮，宝石闪得快一点，每一下配很轻的滴答声（策划 11/27：提示别太直白）。
var urge := 0.0
## 结尾按住的进度（0~1）：表盘跟着往另一面转，松手弹回去；-1 = 不管。
var turn := -1.0
var _beat_t := 0.0

var _frames := {}
var _dial: Sprite2D
var _plate: NinePatchRect
var _label: Label
var _patina: Sprite2D
var _state := ""
var _anim := ""
var _t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for a: Array in [["idle_real", 4], ["idle_arcadia", 4], ["to_arcadia", 12], ["to_real", 10]]:
		var list: Array[Texture2D] = []
		for i in a[1]:
			list.append(load(DIR + "%s_%02d.png" % [a[0], i]))
		_frames[a[0]] = list
	_dial = Sprite2D.new()
	_dial.centered = false
	add_child(_dial)
	_patina = Sprite2D.new()
	_patina.centered = false
	_patina.texture = load(DIR + "corrupted_overlay.png")
	_patina.visible = false
	add_child(_patina)
	# 牌子按九宫格拉高到 18（原图 56×14），12 号像素字才放得下。
	# 试玩反馈 11/28：原来 9 号字不在像素字体的格子上，笔画断断续续，像“黑体像素化”，和别处的像素字不统一。
	_plate = NinePatchRect.new()
	_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.patch_margin_left = 5
	_plate.patch_margin_right = 5
	_plate.patch_margin_top = 4
	_plate.patch_margin_bottom = 4
	_plate.position = Vector2(4, 60)
	_plate.size = Vector2(56, 18)
	add_child(_plate)
	_label = Label.new()
	_label.size = Vector2(56, 18)
	_label.position = Vector2(4, 60)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 怀表是 Node2D，界面主题传不下来：像素字要自己指定（不然退回默认字体，中文落到系统黑体，11/29 策划发现）
	_label.add_theme_font_override(&"font", load(Main.FONT_PATH))
	_label.add_theme_font_size_override(&"font_size", 12)
	add_child(_label)
	_set_state(_world_key(), true)


static func _world_key() -> String:
	return "arcadia" if Game.world == Game.MIND else "real"


func _set_state(s: String, immediate: bool) -> void:
	_state = s
	_anim = ("idle_" if immediate else "to_") + s
	_t = 0.0
	var arc := s == "arcadia"
	_plate.texture = load(DIR + "plate_%s.png" % s)
	_label.text = tr(&"ui.world_mind" if arc else &"ui.world_real")
	_label.add_theme_color_override(&"font_color", Color(0.98, 0.86, 0.6) if arc else Color(0.78, 0.9, 0.97))
	_fit_plate()


## 失灵：进旧图书馆以后到广播室第一次切换之前。像下界里的钟：两段切换动画首尾接起来一直转，
## 转速忽快忽慢、偶尔倒着转（策划 11/27：不要乱闪，要一直在播切换动画）。名牌跟着转到的那一面变。
func _glitching() -> bool:
	return Game.flag("watch.glitch") and not Game.flag("watch.glitch_over")


var _spin := 0.0        # 转到第几帧（两段接起来的序列里，带小数）
var _spin_fps := 20.0   # 现在的转速（帧/秒，负的是倒转）
var _spin_goal := 20.0
var _spin_next := 0.0


func _glitch(delta: float) -> void:
	_spin_next -= delta
	if _spin_next <= 0.0:
		_spin_next = randf_range(0.35, 1.2)
		_spin_goal = randf_range(8.0, 42.0) * (-1.0 if randf() < 0.25 else 1.0)
	_spin_fps = move_toward(_spin_fps, _spin_goal, 60.0 * delta)
	var a: Array = _frames["to_arcadia"]
	var r: Array = _frames["to_real"]
	var n := a.size() + r.size()
	_spin = fposmod(_spin + _spin_fps * delta, float(n))
	# fposmod 碰上浮点误差偶尔会正好等于 n（倒转时），越界一格：夹到最后一帧
	var i := mini(int(_spin), n - 1)
	_dial.texture = a[i] if i < a.size() else r[i - a.size()]
	# 转到一半以后露的是另一面
	var arc := i >= a.size() / 2 and i < a.size() + r.size() / 2
	var s := "arcadia" if arc else "real"
	if s != _state:
		_state = s
		_plate.texture = load(DIR + "plate_%s.png" % s)
		_label.text = tr(&"ui.world_mind" if arc else &"ui.world_real")
		_label.add_theme_color_override(&"font_color", Color(0.98, 0.86, 0.6) if arc else Color(0.78, 0.9, 0.97))
		_fit_plate()


var _was_glitching := false


## 心跳：每 1.2 秒“咚、咚”两下（第二下弱一点），返回现在亮多少（0~1）。
## 滴答只是让人注意到（策划 11/27：别催命）：心跳刚起来响一下，之后每 4 下心跳（约 5 秒）轻轻响一下。
## clock_tick 是一段 16 秒的连续滴答，只放开头那一下（0.4 秒就掐掉），心跳停了也立刻掐掉。
var _beats := 0
var _tick: AudioStreamPlayer


func _heartbeat(delta: float) -> float:
	if urge <= 0.0:
		_beat_t = 0.0
		_beats = 0
		_stop_tick()
		return 0.0
	var before := _beat_t
	_beat_t = fmod(_beat_t + delta, 1.2)
	if before == 0.0 or _beat_t < before:
		if _beats % 4 == 0 and Game.main:
			_stop_tick()
			_tick = Game.main.play_sfx("clock_tick", lerpf(-30.0, -21.0, urge))
			if _tick:
				get_tree().create_timer(0.4).timeout.connect(_stop_tick)
		_beats += 1
	var b := exp(-pow((_beat_t - 0.08) / 0.07, 2.0)) + 0.6 * exp(-pow((_beat_t - 0.34) / 0.07, 2.0))
	return b * urge


func _process(delta: float) -> void:
	if _glitching():
		_was_glitching = true
		_glitch(delta)
		return
	if _was_glitching:
		_was_glitching = false
		_set_state(_world_key(), true)
	var w := _world_key()
	if w != _state:
		_set_state(w, false)
	_t += delta * (1.0 + urge * 2.0)
	var list: Array = _frames[_anim]
	var idle := _anim.begins_with("idle_")
	var i := int(_t * (IDLE_FPS if idle else TURN_FPS))
	if not idle and i >= list.size():
		_anim = "idle_" + _state
		_t = 0.0
		list = _frames[_anim]
		i = 0
	_dial.texture = list[i % list.size()]
	if turn > 0.0:
		var to: Array = _frames["to_real" if _state == "arcadia" else "to_arcadia"]
		_dial.texture = to[mini(int(turn * to.size()), to.size() - 1)]
	var glow := _heartbeat(delta)
	# 被污染以后：盖一层裂纹，整块歪着（和原来的怀表一样）
	var bad := Game.flag("watch.corrupt") or Game.seen("s6_08")
	_patina.visible = bad
	_dial.rotation_degrees = 0.0
	rotation_degrees = 0.0
	if bad:
		_dial.position = Vector2(32, 32).rotated(0.0) - Vector2(32, 32).rotated(deg_to_rad(6.5))
		_dial.rotation_degrees = 6.5
		_patina.position = _dial.position
		_patina.rotation_degrees = 6.5
	else:
		_dial.position = Vector2.ZERO
	var g := lerpf(1.0, 0.55, grey)
	var c := Color(g, g, g)
	_dial.self_modulate = c * (1.0 + glow * 0.55)
	_plate.self_modulate = c
	_label.self_modulate = c


func _stop_tick() -> void:
	if is_instance_valid(_tick):
		_tick.stop()
		_tick.queue_free()
	_tick = null


## 牌子按字宽自动加宽（以表盘中线为准往两边伸），字落在牌子深色区域的正中（策划 11/28：中文“阿卡迪亚”压出金边、字偏下）。
const PLATE_H := 20.0
const PLATE_Y := 59.0
const LABEL_DY := -1.0
const DIAL_MID := 32.0


func _fit_plate() -> void:
	var font := _label.get_theme_font(&"font")
	var w := font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var pw := maxf(56.0, ceilf(w) + 14.0)
	if int(pw) % 2 == 1:
		pw += 1.0
	_plate.size = Vector2(pw, PLATE_H)
	_plate.position = Vector2(DIAL_MID - pw * 0.5, PLATE_Y)
	_label.size = _plate.size
	_label.position = _plate.position + Vector2(0.0, LABEL_DY)

