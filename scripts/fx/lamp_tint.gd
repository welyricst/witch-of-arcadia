class_name LampTint
extends Node
## 人经过灯的明暗：人走到灯下，身上是原本的亮度；离开灯，暗一档、偏冷；场景两头的角落再暗一档。
## 灯闪的那一下，灯下的人也跟着暗一下。
## 做法和 GroundShade（走过阳光）一样：按位置算一个颜色，整个人一起乘。
## 灯就是场景里那些实体光（Lamp，位置、颜色、照多远来自 data/lights.json）。
## 哪些背景有、暗到多少，看那张背景的光影设定里的 shade / corner / lit / reach（tools/lights_manual.json 的 "_fx"）；
## 没写 shade 的背景这里不碰。有阳光表（"_sun"）的露天场景归 GroundShade 管。

## 离场景两头多近算“角落”（游戏画面像素）。
const CORNER_W := 260.0
## 明暗跟上位置要多久（越小越跟手，越大越柔）。
const EASE := 7.0

var level: Level
var _now := {}


func _process(delta: float) -> void:
	if level == null or level.hero == null:
		return
	var prof := Art.fx_of(level.bg_id_now())
	if not prof.has("shade"):
		# 这张背景不归这里管：之前乘过颜色的人还原一次，然后不再碰
		if not _now.is_empty():
			for n: Node2D in _now:
				if is_instance_valid(n):
					n.modulate = Color(1, 1, 1, n.modulate.a)
			_now.clear()
		return
	var lamps: Array[Lamp] = []
	for n in get_tree().get_nodes_in_group(&"lamp"):
		var l := n as Lamp
		# 主角身上那圈淡光（power 0）不算
		if l.is_visible_in_tree() and float(l.info.get("power", 0.0)) > 0.0:
			lamps.append(l)
	_apply(level.hero, lamps, prof, delta)
	for e in level.entities():
		if e.kind == "ch":
			_apply(e, lamps, prof, delta)


func _col(a: Variant, fallback: Color) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() == 3 else fallback


func _apply(n: Node2D, lamps: Array[Lamp], prof: Dictionary, delta: float) -> void:
	var shade := _col(prof.get("shade"), Color.WHITE)
	var target := shade
	if prof.has("corner"):
		var edge := minf(n.position.x, level.width - n.position.x)
		target = _col(prof["corner"], shade).lerp(shade, smoothstep(0.0, CORNER_W, edge))
	# 每盏灯按横向距离算一个 0~1 的分量（正下方 1，出了光斑 0），颜色按分量混起来
	var sum := 0.0
	var col := Color(0, 0, 0)
	var dip := 0.0
	var reach_k := float(prof.get("reach", 1.5))
	for l in lamps:
		var d := l.info
		# 补光（画里没有灯具，只是墙上地上的一片亮）不算灯
		if d.get("fill", false):
			continue
		# 灯管（有 "w"）：灯管底下那一段都算正下方
		var half := float(d.get("w", 0.0)) * 0.5
		var reach := float(d["r"]) * reach_k
		var w := clampf(1.0 - maxf(absf(n.global_position.x - l.global_position.x) - half, 0.0) / reach, 0.0, 1.0)
		w = w * w * (3.0 - 2.0 * w)
		sum += w
		dip += w * (1.0 - l.flicker)
		var c: Array = d["color"]
		col += Color(float(c[0]), float(c[1]), float(c[2])) * w
	# 灯闪的那一下要立刻跟上，不能被“慢慢过渡”抹平，所以单独乘
	var blink := 1.0
	if sum > 0.001:
		var gain := float(prof.get("lit", 1.04))
		# 灯的颜色往白里收一半：只带一点灯的色，不改人的颜色
		col = (col / sum).lerp(Color.WHITE, 0.5)
		target = target.lerp(Color(col.r * gain, col.g * gain, col.b * gain), minf(sum, 1.0))
		# 灯暗了多少，灯下的人就跟着暗多少的六成（人身上还有环境光）
		blink = 1.0 - clampf(dip, 0.0, 1.0) * 0.6
	# 环境光已经整个画面一起压暗了（Level.ambient_fx）：人身上先除回去，免得暗两遍
	var amb := level.ambient_fx()
	target = Color(target.r / amb.r, target.g / amb.g, target.b / amb.b)
	var cur: Color = _now.get(n, Color.WHITE)
	cur = cur.lerp(target, clampf(delta * EASE, 0.0, 1.0))
	_now[n] = cur
	n.modulate = Color(cur.r * blink, cur.g * blink, cur.b * blink, n.modulate.a)
