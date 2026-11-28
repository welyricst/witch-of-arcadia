class_name SwitchIcon
extends Control
## 屏幕上的“切换”图标：一块怀表（WatchFace）。表窗跟着世界走，按住的时候转向另一面。
## 统一的表现（策划 11/28）：按住切换键的时候，右上角那块双界怀表飞到画面正中偏上放大、跟着进度转，松手飞回去；
## 飞走时右上角那块跟着隐去（Guide 读 away）。屏幕下方不再摆表。
## 不写“按住…进入阿卡迪亚”这类字（策划 11/26：提示别太直白，看得懂就行）。

const KEY := Color(0.93, 0.9, 0.82)
const DARK := Color(0.05, 0.05, 0.08)

## 按住的进度 0~1（Main 每帧填）。
var progress := 0.0
var _t := 0.0
var _jam := 0.0
## 按住的时候也不飞出来（广播室：正中的位置让给它自己的大怀表）。
var stay_down := false
## 先让开、不显示（广播室：正中的大怀表出来的时候）。
var tuck := false
## 飞出来的进度 0~1：从右上角飞到正中。
var _fly := 1.0
## 飞出来的就是右上角那块双界怀表（同一套图）：现实是冷银那面、阿卡迪亚是金紫那面，按住时按进度播转过去的那几帧（策划 11/28）。
var _face: Sprite2D
var _frames := {}
const DIAL_DIR := "res://art/ui/world_dial/"
var _label: Label
## 正在提示玩家去切换（appear 到 vanish 之间）。
var _hint := false
## 从右上角飞出去了多少（0~1）：右上角那块怀表按这个隐去。
var away := 0.0
## 右上角双界怀表的表心（Guide 把 64×64 的表摆在 (VIEW.x - 82, 8)）。
const DIAL_CENTER := Vector2(Main.VIEW.x - 50.0, 40.0)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for a: Array in [["idle_real", 4], ["idle_arcadia", 4], ["to_arcadia", 12], ["to_real", 10]]:
		var list: Array[Texture2D] = []
		for i in a[1]:
			list.append(load(DIAL_DIR + "%s_%02d.png" % [a[0], i]))
		_frames[a[0]] = list
	_face = Sprite2D.new()
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_face)
	_label = Label.new()
	_label.text = "Shift"
	# 像素字体只有 12 一档（11 号笔画会断，试玩反馈 11/28）
	_label.add_theme_font_size_override(&"font_size", 12)
	_label.add_theme_color_override(&"font_color", KEY)
	_label.add_theme_color_override(&"font_outline_color", DARK)
	_label.add_theme_constant_override(&"outline_size", 4)
	_label.size = Vector2(60, 16)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


## 要提示玩家去切换（刚学会切换还没切过；第六段广播室）：不再在屏幕下方摆一块表（策划 11/28：就用右上角那块），
## 改成右上角的怀表像心跳一样亮、右下角 SHIFT 键帽跟着亮（和结尾那一下同一套，见 main.shift_glow）。参数是旧接口留下的。
func appear(_right: StringName = &"") -> void:
	_hint = true
	_jam = 0.0
	progress = 0.0


func hinting() -> bool:
	return _hint


func vanish() -> void:
	visible = false
	away = 0.0
	_fly = 0.0
	if _hint and Game.main:
		Game.main.shift_glow = 0.0
	_hint = false


## 卡住：表发红、抖。
func jam() -> void:
	_jam = 1.0


func _process(delta: float) -> void:
	_t += delta
	var main := Game.main
	# 提示期间：右上角怀表和 SHIFT 键帽一闪一闪；按住的时候不闪（表已经飞出来了）
	if _hint and main:
		main.shift_glow = move_toward(main.shift_glow, 0.0 if progress > 0.01 else 1.0, delta * 1.5)
	var up := (progress > 0.01 or _jam > 0.0) and not stay_down
	# 按住切换：从右上角的怀表飞出来（真的能切、或者正在提示的时候）
	if not visible:
		if up and main and (main.can_switch() or _hint):
			_fly = 0.0
			visible = true
		else:
			return
	_fly = move_toward(_fly, 1.0 if up else 0.0, delta * (4.0 if up else 2.5))
	# 广播室正中的大怀表出来了：这块立刻让开，不留残影
	modulate.a = 0.0 if tuck else 1.0
	var k := smoothstep(0.0, 1.0, _fly)
	away = k
	# 飞回去落定了就收起来，右上角那块重新露出来
	if not up and _fly <= 0.0:
		visible = false
		away = 0.0
		return
	# 落点在画面正中偏上：按住时镜头往主角身上推近，再低就挡在放大的主角脸上了
	var c := DIAL_CENTER.lerp(Vector2(round(Main.VIEW.x * 0.5), 88.0), k)
	if _jam > 0.0:
		c += Vector2(sin(_t * 90.0), cos(_t * 70.0)) * 1.5
	# 右上角 1 倍，正中 2 倍（飞的那一下中间是小数倍，一闪而过）
	var s := 2.0 if _fly >= 1.0 else (1.0 if _fly <= 0.0 else lerpf(1.0, 2.0, k))
	_face.position = c.round()
	_face.scale = Vector2(s, s)
	# 按住：从这一面转向另一面（进度走到头就是另一面）；没在按（飞回去的路上）：这一面待机的第一帧
	var real := Game.world == Game.REAL
	var turn: Array = _frames["to_arcadia" if real else "to_real"]
	if progress > 0.01:
		_face.texture = turn[clampi(int(progress * turn.size()), 0, turn.size() - 1)]
	else:
		_face.texture = _frames["idle_real" if real else "idle_arcadia"][0]
	_face.self_modulate = Color.WHITE.lerp(Color(1.0, 0.4, 0.35), _jam)
	_label.visible = false
