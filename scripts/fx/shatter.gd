class_name Shatter
extends Control
## 世界碎裂：从一点长出细裂纹，向四周蔓延；然后整个画面沿着裂纹碎成几十片，
## 每一片上带着碎之前的画面，从中心开始松脱、下坠、淡掉，露出后面的东西。
## 用法：grow() 长裂纹 → capture() 把当前画面拍下来 →（这时把后面的场景换好）→ burst() 碎开。
## 只想“裂一下又合上”：grow() 之后 fade_lines()。
## 加进场景之前给 cuts 填上几刀（每刀是 [起点, 终点]），就不走放射状的裂纹，
## 而是沿着这几刀裂开，画面按这几刀切成的几大块垂直、缓慢地落下去。

const RAYS := 13
## 每一圈离中心多远（占 REACH 的比例）。
const RINGS: Array[float] = [0.1, 0.24, 0.42, 0.66, 1.0]
## 最外一圈的半径：要盖过屏幕的四个角。
const REACH := 520.0
const LINE := Color(0.9, 0.95, 1.0)

var center := Main.VIEW * 0.5
## 沿着哪几刀裂开；空着 = 放射状的裂纹。
var cuts: Array = []
## 按 cuts 切出来的每一块（PackedVector2Array）。
var _pieces: Array = []
## 大块里再裂出来的小裂纹（每条是 [起点, 终点]），主裂纹裂开以后才出现。
var _minor: Array = []
## 除了那几刀以外，再裂多少道小裂纹（越多碎得越细）。
var minor := 11
## 裂纹长到多远了（0~1）。
var growth := 0.0:
	set(v):
		growth = v
		queue_redraw()
var line_alpha := 1.0:
	set(v):
		line_alpha = v
		queue_redraw()
## _pts[i][j]：第 i 条放射线上第 j 圈的点（j = 0 是中心）。
var _pts: Array = []
## 哪些“圈上的横裂”要画。
var _cross := {}
var _tex: ImageTexture
var _uv_scale := Vector2.ONE


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not cuts.is_empty():
		_pieces = [PackedVector2Array([Vector2.ZERO, Vector2(Main.VIEW.x, 0), Main.VIEW, Vector2(0, Main.VIEW.y)])]
		for c: Array in cuts:
			var next: Array = []
			for poly: PackedVector2Array in _pieces:
				for half in _split(poly, c[0], c[1]):
					next.append(half)
			_pieces = next
		# 再裂碎一点：每次挑最大的一块，过它的中心随机方向再裂一道
		for n in minor:
			var big := 0
			for i in _pieces.size():
				if _area(_pieces[i]) > _area(_pieces[big]):
					big = i
			var poly: PackedVector2Array = _pieces[big]
			var m := _mid(poly)
			var dir := Vector2.from_angle(randf() * PI)
			var halves := _split(poly, m - dir * 2000.0, m + dir * 2000.0)
			if halves.size() < 2:
				continue
			_pieces.remove_at(big)
			_pieces.append_array(halves)
			# 这道小裂纹画在两半共用的那条边上
			var ends: Array[Vector2] = []
			for q: Vector2 in halves[0]:
				if absf(dir.cross(q - m)) < 0.01:
					ends.append(q)
			if ends.size() >= 2:
				_minor.append([ends[0], ends[1]])
		return
	for i in RAYS:
		var ang := TAU * i / RAYS + randf_range(-0.15, 0.15)
		var ray: Array[Vector2] = [center]
		for r: float in RINGS:
			var a := ang + randf_range(-0.09, 0.09)
			ray.append(center + Vector2(cos(a), sin(a)) * REACH * r * randf_range(0.86, 1.14))
		_pts.append(ray)
	for i in RAYS:
		for j in range(1, RINGS.size() + 1):
			_cross[Vector2i(i, j)] = randf() < 0.72


## 把一个凸多边形沿一条直线切成两半（切不到就原样返回）。
static func _split(poly: PackedVector2Array, a: Vector2, b: Vector2) -> Array:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var d := b - a
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var sp := d.cross(p - a)
		var sq := d.cross(q - a)
		if sp >= 0.0:
			left.append(p)
		if sp <= 0.0:
			right.append(p)
		if (sp > 0.0 and sq < 0.0) or (sp < 0.0 and sq > 0.0):
			var x := p.lerp(q, sp / (sp - sq))
			left.append(x)
			right.append(x)
	var out: Array = []
	if left.size() >= 3:
		out.append(left)
	if right.size() >= 3:
		out.append(right)
	return out


## 裂纹从中心长出来。to = 长到多远（1 = 铺满屏幕）。
func grow(seconds: float, to := 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(self, ^"growth", to, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	await tw.finished


## 裂纹慢慢退掉，然后把自己删了。
func fade_lines(seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, ^"line_alpha", 0.0, seconds)
	tw.tween_callback(queue_free)


## 把现在屏幕上的画面拍下来（连同裂纹），碎片上贴的就是它。
func capture() -> void:
	# 无窗口跑自检时没有画面可拍，也等不到“画完一帧”，直接跳过（碎片就不出了）
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	# 上下黑边那两条涂成透明：不然黑边会被切成纯黑的碎片掉下来（策划 11/28）
	var bar: float = Game.main.bar_height() if Game.main else 0.0
	if bar > 0.0:
		img.convert(Image.FORMAT_RGBA8)
		var k := float(img.get_height()) / Main.VIEW.y
		var hpx := int(ceil(bar * k))
		img.fill_rect(Rect2i(0, 0, img.get_width(), hpx), Color(0, 0, 0, 0))
		img.fill_rect(Rect2i(0, img.get_height() - hpx, img.get_width(), hpx), Color(0, 0, 0, 0))
	_tex = ImageTexture.create_from_image(img)
	_uv_scale = Vector2(img.get_size()) / Main.VIEW


## 碎开：每一片从中心往外依次松脱，带着一点旋转往下掉、淡掉。全部掉完把自己删了。
func burst(seconds := 2.6) -> void:
	line_alpha = 0.0
	if _tex == null:
		queue_free()
		return
	if not _pieces.is_empty():
		await _drop_pieces(seconds)
		return
	var last: Tween
	for i in RAYS:
		var k := (i + 1) % RAYS
		for j in RINGS.size():
			var poly: Array[Vector2] = [_pts[i][j], _pts[i][j + 1], _pts[k][j + 1]]
			if j > 0:
				poly.append(_pts[k][j])
			var mid := Vector2.ZERO
			for p in poly:
				mid += p
			mid /= poly.size()
			var shard := Polygon2D.new()
			shard.texture = _tex
			shard.position = mid
			var local := PackedVector2Array()
			var uv := PackedVector2Array()
			for p in poly:
				local.append(p - mid)
				uv.append(p * _uv_scale)
			shard.polygon = local
			shard.uv = uv
			add_child(shard)
			var out := (mid - center).normalized()
			var delay := RINGS[j] * 0.45 + randf() * 0.18
			var t := seconds - delay
			var tw := create_tween().set_parallel(true)
			# 先松开一条缝，再掉下去
			tw.tween_property(shard, ^"position", mid + out * randf_range(3.0, 7.0), 0.25).set_delay(delay)
			tw.tween_property(shard, ^"position:y", mid.y + randf_range(260.0, 430.0), t).set_delay(delay + 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(shard, ^"position:x", mid.x + out.x * randf_range(20.0, 70.0), t).set_delay(delay + 0.25)
			tw.tween_property(shard, ^"rotation", randf_range(-0.7, 0.7), t).set_delay(delay + 0.25).set_ease(Tween.EASE_IN)
			tw.tween_property(shard, ^"modulate:a", 0.0, t * 0.55).set_delay(delay + 0.25 + t * 0.45)
			last = tw
	await get_tree().create_timer(seconds + 0.9).timeout
	queue_free()


## 沿刀纹切出来的碎块：一块接一块垂直、缓慢地落下去，下面的先落。不出声。
func _drop_pieces(seconds: float) -> void:
	var order := _pieces.duplicate()
	order.sort_custom(func(x: PackedVector2Array, y: PackedVector2Array) -> bool: return _mid(x).y > _mid(y).y)
	for n in order.size():
		var poly: PackedVector2Array = order[n]
		var mid := _mid(poly)
		var shard := Polygon2D.new()
		shard.texture = _tex
		shard.position = mid
		var local := PackedVector2Array()
		var uv := PackedVector2Array()
		for p in poly:
			local.append(p - mid)
			uv.append(p * _uv_scale)
		shard.polygon = local
		shard.uv = uv
		add_child(shard)
		var delay := 0.5 + n * (seconds * 0.4 / maxf(order.size(), 1.0))
		var t := seconds * 0.6
		var tw := create_tween().set_parallel(true)
		tw.tween_property(shard, ^"position:y", mid.y + Main.VIEW.y * 0.9, t).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		tw.tween_property(shard, ^"modulate:a", 0.0, t * 0.5).set_delay(delay + t * 0.5)
	await get_tree().create_timer(seconds + 0.6).timeout
	queue_free()


static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(a) * 0.5


static func _mid(poly: PackedVector2Array) -> Vector2:
	var m := Vector2.ZERO
	for p in poly:
		m += p
	return m / poly.size()


func _draw() -> void:
	if line_alpha <= 0.0 or growth <= 0.0:
		return
	if not cuts.is_empty():
		# 每一刀：从离画面中心最近的那一点往两头裂开
		for c: Array in cuts:
			var a: Vector2 = c[0]
			var b: Vector2 = c[1]
			var m := Geometry2D.get_closest_point_to_segment(center, a, b)
			_crack_line(m, m.lerp(a, minf(growth / 0.65, 1.0)))
			_crack_line(m, m.lerp(b, minf(growth / 0.65, 1.0)))
		# 小裂纹：主裂纹差不多裂开了才一道道出现
		for i in _minor.size():
			var k := clampf((growth - 0.6 - 0.02 * i) / 0.15, 0.0, 1.0)
			if k > 0.0:
				var a: Vector2 = _minor[i][0]
				var b: Vector2 = _minor[i][1]
				draw_line(a, a.lerp(b, k), Color(LINE, 0.6 * line_alpha), 1.0)
		return
	var reach := growth * REACH * 1.15
	for i in RAYS:
		var ray: Array = _pts[i]
		# 放射的主裂纹：画到 reach 为止
		for j in RINGS.size():
			var a: Vector2 = ray[j]
			var b: Vector2 = ray[j + 1]
			var da := a.distance_to(center)
			var db := b.distance_to(center)
			if da >= reach:
				break
			if db > reach:
				b = a.lerp(b, (reach - da) / maxf(db - da, 0.001))
			_crack_line(a, b)
		# 圈上的横裂：主裂纹长过去以后才出现
		var k := (i + 1) % RAYS
		for j in range(1, RINGS.size() + 1):
			if not _cross[Vector2i(i, j)]:
				continue
			var p: Vector2 = ray[j]
			var q: Vector2 = _pts[k][j]
			var need := maxf(p.distance_to(center), q.distance_to(center)) + 16.0
			if reach > need:
				_crack_line(p, p.lerp(q, clampf((reach - need) / 40.0, 0.0, 1.0)))


func _crack_line(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color(LINE, 0.16 * line_alpha), 3.0)
	draw_line(a, b, Color(LINE, 0.9 * line_alpha), 1.0)
