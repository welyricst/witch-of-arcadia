class_name LightBeams
extends Node2D
## 从窗户洒进来的光（月光、晨光）：每扇窗一道斜着落到地上的光，地上一片光斑；人走进光里，身上跟着亮、带上光的颜色。
## 哪些背景有、每道光从哪到哪，看那张背景的光影设定里的 "beams"（tools/lights_manual.json 的 "_fx"）：
##   x, y = 光从窗口的哪里出来（窗口中间偏下）；w = 窗口多宽；to_y = 落到地上的 y；dx = 落地时横着偏多少（负数往左）；
##   spread = 落地时比窗口宽几倍；color = 光的颜色；a = 多亮；pool = 地上光斑多亮（0 = 不要）。
## 挂在背景节点下面，背景不显示的时候它也不显示。

const SHADER := preload("res://shaders/light_beam.gdshader")
## 人在光里时，身上的颜色往“光的颜色”靠多少、再乘多少。
const TINT := 0.55
const GAIN := 1.1
const EASE := 6.0

var beams: Array = []
## 人走进光里要不要跟着亮（设定里写 "beam_tint": true 才开）。
## 默认不开：法庭、终章这些地方演出自己在改人物的颜色（剪影、渐亮），这里再改会打架。
var tint_people := false
var _shafts: Node2D
var _pools: Node2D
var _now := {}


func setup(list: Array, y_off: float) -> void:
	beams = list
	# 这个节点在背景下面（背景在 -100 层）：光柱画在人物前面一点（14），像罩着一层薄光；光斑贴在地上（-35），人踩在上面
	_shafts = _layer(false, 114)
	_pools = _layer(true, 65)
	_shafts.position.y = y_off
	_pools.position.y = y_off


func _layer(pool: bool, z: int) -> Node2D:
	var n := Node2D.new()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"pool", pool)
	n.material = m
	n.z_index = z
	n.draw.connect(_draw_pools if pool else _draw_shafts)
	add_child(n)
	return n


func _col(b: Dictionary, a: float) -> Color:
	var c: Array = b.get("color", [0.7, 0.82, 1.0])
	return Color(float(c[0]), float(c[1]), float(c[2]), a)


## 这道光落地的中心 x 和半宽。
func _foot(b: Dictionary) -> Vector2:
	return Vector2(float(b["x"]) + float(b.get("dx", 0.0)), float(b["w"]) * float(b.get("spread", 1.4)) * 0.5)


func _draw_shafts() -> void:
	for b: Dictionary in beams:
		var half := float(b["w"]) * 0.5
		var foot := _foot(b)
		var y0 := float(b["y"])
		var y1 := float(b["to_y"])
		var pts := PackedVector2Array([Vector2(float(b["x"]) - half, y0), Vector2(float(b["x"]) + half, y0),
				Vector2(foot.x + foot.y, y1), Vector2(foot.x - foot.y, y1)])
		var c := _col(b, float(b.get("a", 0.2)))
		_shafts.draw_polygon(pts, PackedColorArray([c, c, c, c]),
				PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


func _draw_pools() -> void:
	for b: Dictionary in beams:
		var p := float(b.get("pool", 0.0))
		if p <= 0.0:
			continue
		var foot := _foot(b)
		var y1 := float(b["to_y"])
		var rx := foot.y * 1.15
		var ry := float(b.get("pool_h", 26.0))
		var pts := PackedVector2Array([Vector2(foot.x - rx, y1 - ry), Vector2(foot.x + rx, y1 - ry),
				Vector2(foot.x + rx, y1 + ry), Vector2(foot.x - rx, y1 + ry)])
		var c := _col(b, p)
		_pools.draw_polygon(pts, PackedColorArray([c, c, c, c]),
				PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


func _process(delta: float) -> void:
	if not tint_people or not is_visible_in_tree() or Game.main == null:
		return
	var lv: Level = Game.main.level
	if lv == null or lv.hero == null:
		return
	# 人身上的明暗已经有别的东西在管的背景（灯下的明暗、露天的阳光），这里不插手
	var id := lv.bg_id_now()
	if Art.fx_of(id).has("shade") or Art.lights.get("_sun", {}).has(id):
		return
	_tint(lv, lv.hero, delta)
	for e in lv.entities():
		if e.kind == "ch":
			_tint(lv, e, delta)


func _tint(lv: Level, n: Node2D, delta: float) -> void:
	var w := 0.0
	var col := Color(0, 0, 0)
	for b: Dictionary in beams:
		var foot := _foot(b)
		var k := 1.0 - smoothstep(foot.y * 0.55, foot.y * 1.1, absf(n.global_position.x - global_position.x - foot.x))
		k *= clampf(float(b.get("a", 0.2)) / 0.2, 0.3, 2.0)
		if k > 0.0:
			w += k
			col += _col(b, 1.0) * k
	var target := Color.WHITE
	if w > 0.001:
		col = col / w
		var lit := Color.WHITE.lerp(Color(col.r, col.g, col.b), TINT)
		target = Color.WHITE.lerp(Color(lit.r * GAIN, lit.g * GAIN, lit.b * GAIN), minf(w, 1.0))
	# 环境光整个画面一起压暗了的场景：人身上先除回去一半（不在光里时跟着场景暗一些，在光里亮回来）
	var amb := lv.ambient_fx()
	if amb != Color.WHITE:
		var base := Color(lerpf(1.0, 1.0 / amb.r, 0.5), lerpf(1.0, 1.0 / amb.g, 0.5), lerpf(1.0, 1.0 / amb.b, 0.5))
		var full := Color(1.0 / amb.r, 1.0 / amb.g, 1.0 / amb.b)
		var k2 := minf(w, 1.0)
		target = Color(target.r * lerpf(base.r, full.r, k2), target.g * lerpf(base.g, full.g, k2), target.b * lerpf(base.b, full.b, k2))
	var cur: Color = _now.get(n, Color.WHITE)
	cur = cur.lerp(target, clampf(delta * EASE, 0.0, 1.0))
	_now[n] = cur
	n.modulate = Color(cur, n.modulate.a)
