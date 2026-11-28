class_name BroadcastDial
extends Control
## 广播室里的怀表：按住切换键的时候出现在画面正中，表里的半昼半夜轮盘跟着进度转。
## 最后魔女的一只手从它正后方显出来，五指扣住外圈，把它捏碎。
## 图和做法来自美术特效包 v2.4（art/交付/2026-11-26_特效v2.4）：怀表按 2 倍显示，手按 3 倍显示。
## 自己不管时间轴，只管“现在长什么样”；什么时候转、什么时候卡、什么时候碎，由广播室的脚本来推。

const ART := "fx/broadcast/"
## 表心在画面上的位置。
const HOME := Vector2(384, 200)
## 轮盘转满是半圈。
const FULL_TURN := PI
## 四组碎渣各往哪边崩（美术给的方向）。
const RAYS: Array[Vector2] = [Vector2(-0.93, -0.62), Vector2(0.63, -0.98), Vector2(0.98, 0.26), Vector2(-0.65, 0.68)]

## 切换进度 0~1：轮盘转多少。
var progress := 0.0
## 不按的时候也留在画面上。
var hold := false
## 抖多厉害（显示像素）。
var shake_amp := 0.0
## 受压泛红 0~1。
var red := 0.0
## 被污染了：表壳歪过去，盖上一层黑紫的裂纹。
var corrupted := false
## 手显出来多少 0~1（0 = 看不见）。
var hand_reveal := 0.0:
	set(v):
		hand_reveal = v
		if _hand_mat:
			_hand_mat.set_shader_parameter(&"reveal", v)
		if _hand:
			_hand.visible = v > 0.0

var _t := 0.0
var _dial: Node2D
var _window_mat: ShaderMaterial
var _patina: Sprite2D
var _hand: Sprite2D
var _hand_mat: ShaderMaterial
var _tips: Sprite2D
var _shards: Array[CPUParticles2D] = []
var _label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 手在表的后面
	_hand = Sprite2D.new()
	_hand.texture = Art.tex(ART + "bc_hand_0.png")
	_hand.scale = Vector2(3, 3)
	_hand.offset = Vector2(0, 2)
	_hand.position = HOME
	_hand_mat = ShaderMaterial.new()
	_hand_mat.shader = preload("res://shaders/bc_hand.gdshader")
	_hand.material = _hand_mat
	_hand.visible = false
	add_child(_hand)
	_dial = Node2D.new()
	_dial.scale = Vector2(2, 2)
	_dial.position = HOME
	_dial.modulate.a = 0.0
	add_child(_dial)
	# 表的各层都是 64×64，表心在 (32, 34)
	var origin := Vector2(-32, -34)
	var window := _layer("bc_dial_mask.png", origin)
	_window_mat = ShaderMaterial.new()
	_window_mat.shader = preload("res://shaders/bc_dial.gdshader")
	_window_mat.set_shader_parameter(&"wheel", Art.tex(ART + "bc_dial_wheel.png"))
	window.material = _window_mat
	_layer("bc_dial_frame.png", origin)
	_layer("bc_dial_pointer.png", origin)
	_patina = _layer("bc_dial_corrupt.png", origin)
	_patina.visible = false
	# 扣在表前面的五个指尖（只在握紧那一拍画）
	_tips = Sprite2D.new()
	_tips.texture = Art.tex(ART + "bc_hand_tips.png")
	_tips.scale = Vector2(3, 3)
	_tips.offset = Vector2(0, 2)
	_tips.position = HOME
	_tips.visible = false
	add_child(_tips)
	for j in 4:
		_shards.append(_burst(j))
	# 表下面一行小字“Shift”（和平时的切换怀表一样）
	_label = Label.new()
	_label.text = "Shift"
	_label.add_theme_font_size_override(&"font_size", 12)
	_label.add_theme_color_override(&"font_color", Color(0.93, 0.9, 0.82))
	_label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.05, 0.08))
	_label.add_theme_constant_override(&"outline_size", 4)
	_label.size = Vector2(60, 16)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.modulate.a = 0.0
	add_child(_label)


func _layer(file: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(ART + file)
	s.centered = false
	s.position = at
	_dial.add_child(s)
	return s


## 一组碎渣：鎏金、冷银、紫晶、亮白各一组，往四个方向崩出去再落下。
func _burst(j: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 12 if j == 0 else 11
	# 比美术标的 1.05 秒短一点：房间塌下去之前碎渣要落完
	p.lifetime = 0.7
	p.texture = Art.tex(ART + "bc_shard_%d.png" % j)
	p.direction = RAYS[j]
	p.spread = 37.0
	p.gravity = Vector2(0, 174.0 * 3.0)
	p.initial_velocity_min = 62.0 * 3.0
	p.initial_velocity_max = 140.0 * 3.0
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.scale_amount_min = 0.82 * 3.0
	p.scale_amount_max = 1.24 * 3.0
	p.position = HOME
	add_child(p)
	return p


func _process(delta: float) -> void:
	_t += delta
	var on := hold or progress > 0.01
	_dial.modulate.a = move_toward(_dial.modulate.a, 1.0 if on else 0.0, delta * (6.0 if on else 4.0))
	# 表窗跟着世界走（和平时的切换怀表一样）：阿卡迪亚露太阳，现实露月亮，按住朝另一面转
	_window_mat.set_shader_parameter(&"angle", WatchFace.angle_for(PI if Game.world == Game.REAL else 0.0, progress))
	_label.position = (_dial.position + Vector2(-30, 64)).round()
	# 黑手出来以后就不要这行字了
	_label.modulate.a = _dial.modulate.a if _dial.visible and hand_reveal <= 0.0 else 0.0
	var jitter := Vector2.ZERO
	if shake_amp > 0.0:
		jitter = Vector2(sin(_t * 97.0), cos(_t * 71.0)) * shake_amp
	# 被污染以后：整个表歪着，偏开两个像素
	_dial.rotation_degrees = (6.5 if corrupted else 0.0) + (sin(_t * 83.0) * 1.2 if shake_amp > 0.0 else 0.0)
	_dial.position = (HOME + (Vector2(4, 2) if corrupted else Vector2.ZERO) + jitter).round()
	_patina.visible = corrupted
	var tint := Color.WHITE.lerp(Color(1.0, 0.42, 0.36), red)
	_dial.modulate = Color(tint.r, tint.g, tint.b, _dial.modulate.a)
	_tips.position = _hand.position


## 手换一个姿势：0 张开、1 悬着虚握、2 五指扣住表、3 攥成拳。
func hand_pose(n: int) -> void:
	_hand.texture = Art.tex(ART + "bc_hand_%d.png" % n)
	_tips.visible = n == 2


## 手从后面慢慢贴上来（一边显形一边略微缩到原大）。
func hand_emerge(seconds: float) -> void:
	hand_pose(0)
	hand_reveal = 0.001
	_hand.scale = Vector2(3.3, 3.3)
	_hand.position = HOME + Vector2(0, 14)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, ^"hand_reveal", 1.0, seconds)
	tw.tween_property(_hand, ^"scale", Vector2(3, 3), seconds).set_ease(Tween.EASE_OUT)
	tw.tween_property(_hand, ^"position", HOME, seconds).set_ease(Tween.EASE_OUT)


## 捏碎：表没了，换成攥紧的拳头，碎渣崩出去。
func crush() -> void:
	hold = false
	progress = 0.0
	shake_amp = 0.0
	_dial.visible = false
	hand_pose(3)
	for p in _shards:
		p.restart()
		p.emitting = true


## 拳头散掉。
func hand_fade(seconds: float) -> void:
	create_tween().tween_property(self, ^"hand_reveal", 0.0, seconds)
