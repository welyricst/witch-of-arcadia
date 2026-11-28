class_name GroundShade
extends Node
## 人走过画里的阳光时，身上跟着亮一点；走出去，暗一点。
## 哪里有阳光不是手摆的，是从美术的“光影”图层里量出来的（tools/find_lights.py → data/lights.json 的 "_sun"）：
## 每张背景沿横向每 8 像素一个数，0 = 阴处，1 = 最亮的光里。只有画里有成片阳光的室外场景才有这张表。

## 在阴处 / 在光里时身上乘的颜色。幅度故意小：只是让人“融进”画里的光，不是换一个颜色。
const SHADE := Color(0.86, 0.87, 0.93)
const LIT := Color(1.06, 1.04, 0.98)
## 明暗跟上位置要多久（越小越跟手，越大越柔）。
const EASE := 5.0

var level: Level
var _was_on := false
var _now := {}


func _process(delta: float) -> void:
	if level == null or level.hero == null:
		return
	var curve: Array = Art.lights.get("_sun", {}).get(level.bg_id_now(), [])
	# 有“太阳”设定的露天场景也归这里管（环境光被压暗了，人身上要除回去），哪怕没有阳光表
	var sunny := Art.fx_of(level.bg_id_now()).has("sun")
	if curve.is_empty() and not sunny and not _was_on:
		return
	_apply(level.hero, curve, delta)
	for e in level.entities():
		if e.kind == "ch":
			_apply(e, curve, delta)
	_was_on = not curve.is_empty() or sunny


func _apply(n: Node2D, curve: Array, delta: float) -> void:
	var target := Color.WHITE
	if not curve.is_empty():
		# 两个数之间线性过渡
		var f := clampf(n.position.x / 8.0, 0.0, curve.size() - 1.001)
		var i := int(f)
		var v := lerpf(float(curve[i]), float(curve[i + 1]), f - i)
		target = SHADE.lerp(LIT, v)
	# 环境光整个画面一起压暗了（Level.ambient_fx）：人身上先除回去，免得暗两遍
	var amb := level.ambient_fx()
	target = Color(target.r / amb.r, target.g / amb.g, target.b / amb.b)
	var cur: Color = _now.get(n, Color.WHITE)
	cur = cur.lerp(target, clampf(delta * EASE, 0.0, 1.0))
	_now[n] = cur
	n.modulate = Color(cur, n.modulate.a)
