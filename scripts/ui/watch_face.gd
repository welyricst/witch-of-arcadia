class_name WatchFace
extends Node2D
## 切换用的怀表（美术特效包 v2.4 广播室那块表的图）：表窗里是半昼半夜的轮盘。
## 跟着世界走（像 MC 的钟）：在阿卡迪亚露出金色的太阳那半，在现实露出月亮那半；按住切换键的时候朝另一半转过去。
## 原点在表心；图是 64×64 的像素图，scale 用整数。

const ART := "fx/broadcast/"

## 按住的进度 0~1。
var progress := 0.0
## 灰掉（这里切不了）0~1。
var grey := 0.0
## 额外染色（卡住时发红）。
var tint := Color.WHITE

var _window_mat: ShaderMaterial
## 表窗现在的角度（世界变了以后慢慢转到位，不跳）。
var _base := 0.0
## 世界那一面要转到的角度（一直往同一个方向加，不取模，转起来不会倒回去）。
var _goal := 0.0
var _world: StringName
var _last_p := 0.0
## 黑紫裂纹那一层。
var _patina: Sprite2D


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world = Game.world
	_base = _world_angle()
	_goal = _base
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


func _layer(file: String, at: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.tex(ART + file)
	s.centered = false
	s.position = at
	add_child(s)
	return s


## 当前世界对应的角度：阿卡迪亚 0（太阳朝上），现实转半圈（月亮朝上）。
static func _world_angle() -> float:
	return PI if Game.world == Game.REAL else 0.0


## 表窗的角度：世界那一面，再加上按住转过去的那一段。广播室的大怀表也用这个算。
static func angle_for(base: float, p: float) -> float:
	return -(base + PI * p)


func _process(delta: float) -> void:
	if Game.world != _world:
		_world = Game.world
		_goal += PI
		# 按住切过去的：那一刻进度从满归零，表窗正好已经转到新的一面，直接接上，不往回弹
		if _last_p > 0.5:
			_base = _goal
	# 剧情里直接换了世界（没按键）：慢慢转过去
	_base = move_toward(_base, _goal, delta * PI * 2.5)
	_last_p = progress
	_window_mat.set_shader_parameter(&"angle", angle_for(_base, progress))
	# 广播室第三次切换卡死以后，表就一直是被污染的样子：盖上黑紫裂纹、歪着（和广播室大怀表一样）。
	# 从章节目录直接跳到法庭以后（看过 s6_08）也算。
	var bad := Game.flag("watch.corrupt") or Game.seen("s6_08")
	_patina.visible = bad
	rotation_degrees = 6.5 if bad else 0.0
	var g := Color(1, 1, 1).lerp(Color(0.5, 0.5, 0.55), grey) * tint
	modulate = Color(g.r, g.g, g.b, modulate.a)
