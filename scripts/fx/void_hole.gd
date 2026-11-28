class_name VoidHole
extends Node2D
## 世界上的一个空洞：阿卡迪亚碎掉以后，魔女站过的地方剩下的那个洞。
## 中间是纯黑，边上一圈微弱的光在往里收，周围有细碎的光点被吸进去。位置是洞的中心。

var radius := 28.0
var _t := 0.0
var _motes: Array[Dictionary] = []
var _glow: Node2D


func _ready() -> void:
	_glow = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = m
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	for i in 14:
		_motes.append(_new_mote(randf()))


func _new_mote(life: float) -> Dictionary:
	return {"ang": randf() * TAU, "life": life, "speed": randf_range(0.25, 0.5), "spin": randf_range(0.6, 1.6)}


func _process(delta: float) -> void:
	_t += delta
	for m in _motes:
		m["life"] -= delta * m["speed"]
		m["ang"] += delta * m["spin"]
		if m["life"] <= 0.0:
			m.merge(_new_mote(1.0), true)
	queue_redraw()
	_glow.queue_redraw()


func _draw() -> void:
	# 洞本身：不太圆，边缘慢慢起伏
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		var r := radius * (1.0 + sin(a * 3.0 + _t * 1.3) * 0.06 + sin(a * 5.0 - _t * 0.9) * 0.04)
		pts.append(Vector2(cos(a), sin(a) * 0.86) * r)
	draw_colored_polygon(pts, Color(0.0, 0.0, 0.01))


func _draw_glow() -> void:
	var pulse := 0.8 + sin(_t * 2.0) * 0.2
	for k in 4:
		var r := radius + 2.0 + k * 3.0
		_glow.draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.75, 0.85, 1.0, 0.16 * pulse / (k + 1.0)), 2.0)
	for m in _motes:
		var d: float = radius + 4.0 + m["life"] * 26.0
		var p := Vector2(cos(m["ang"]), sin(m["ang"]) * 0.86) * d
		_glow.draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(0.85, 0.92, 1.0, 0.7 * (1.0 - m["life"]) + 0.15))
