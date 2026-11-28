class_name DroneSky
extends Node2D
## 远处的校外侦查无人机：小剪影加一盏带光晕的红灯，拖着一道往下渐隐的暗红光来回扫。
## 机身是美术的四旋翼贴图（art/fx/fx_drone*.png），红灯、红光、激光、爆闪、烟是程序画的。
##
## 用法：场景脚本里用 in_window 在场景的一块矩形里放一片天（出了矩形就被裁掉），add_drone 加几架；
## 需要的时候调 shoot_down（蓝色激光击落）/ chase（其余的追出画面）/ fly_through（横穿过去）/ pass_by（贴着窗外飞过）。

const RED := Color(1.0, 0.18, 0.12)
const LASER := Color(0.45, 0.78, 1.0)
const LASER_CORE := Color(0.9, 0.97, 1.0)
const LASER_TIME := 0.42
## 扫描光张开的半角（弧度）。
const BEAM_HALF_ANGLE := 0.46

## 这片天的大小（矩形里的坐标）。
var rect := Rect2(0, 0, 400, 100)
## 红光打到这条线为止（远处的地平线）。
var beam_end_y := 80.0
## 画多大（2 = 远处，3~4 = 贴着窗外）。
var size := 2.0
## 红光有多亮。
var beam_alpha := 0.62

var _drones: Array[Dictionary] = []
var _lasers: Array[Dictionary] = []
var _booms: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _smoke: Array[Dictionary] = []
var _glow: Node2D
var _sky_flash := 0.0
var _t := 0.0


func _ready() -> void:
	# 发光的东西（红光、激光、爆闪）单独一层，用叠加的方式画，才有“亮”的感觉。
	_glow = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = m
	_glow.draw.connect(_draw_glow)
	add_child(_glow)


## 在场景的一块“窗口”里放一片无人机天空：只在 window 这个矩形（场景坐标）里看得见，
## 出了矩形就被裁掉（被树、墙、窗框挡住的效果）。返回的 DroneSky 用的是矩形里的坐标。
static func in_window(level: Node2D, window: Rect2) -> DroneSky:
	var clip := Control.new()
	clip.position = window.position
	clip.size = window.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.z_index = -50
	level.add_child(clip)
	var sky := DroneSky.new()
	sky.rect = Rect2(Vector2.ZERO, window.size)
	sky.beam_end_y = window.size.y
	clip.add_child(sky)
	return sky


## 屏障闪一下：整块窗口泛一层淡青色的光，闪两下就没了（红光扫到窗上被挡住）。
func shield_flash() -> void:
	var r := ColorRect.new()
	r.color = Color(0.55, 0.95, 1.0, 0.0)
	r.size = rect.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, ^"color:a", 0.22, 0.06)
	tw.tween_property(r, ^"color:a", 0.04, 0.12)
	tw.tween_property(r, ^"color:a", 0.16, 0.05)
	tw.tween_property(r, ^"color:a", 0.0, 0.5)
	tw.tween_callback(r.queue_free)


func _new(at: Vector2) -> Dictionary:
	return {
		"pos": at, "home": at, "patrol": 0.0, "phase": randf() * TAU, "speed": randf_range(0.25, 0.45),
		"sweep": randf() * TAU, "sweep_speed": randf_range(0.7, 1.1), "target": Vector2.INF, "fly": 0.0,
		"beam": 1.0, "dead": false, "vel": Vector2.ZERO, "spin": 0.0, "gone": false, "leave": false,
	}


## 加一架：在 at 附近来回巡逻，拖着红光扫。
func add_drone(at: Vector2, patrol := 60.0) -> int:
	var d := _new(at)
	d["patrol"] = patrol
	_drones.append(d)
	return _drones.size() - 1


## 一道蓝色的激光从 from（画面外很远的地方）射过来，击落第 i 架：
## 光柱停一小会儿，那一片天被照亮一瞬，然后它冒着烟、打着转往下掉。
func shoot_down(i: int, from: Vector2) -> void:
	if i < 0 or i >= _drones.size() or _drones[i]["dead"]:
		return
	var d := _drones[i]
	_lasers.append({"a": from, "b": d["pos"], "t": 0.0})
	_booms.append({"at": d["pos"], "t": 0.0, "big": true})
	_sky_flash = 1.0
	d["dead"] = true
	d["vel"] = Vector2((d["pos"] as Vector2).direction_to(from).x * -26.0, -22.0)
	for k in 16:
		_sparks.append({"pos": d["pos"], "vel": Vector2.from_angle(randf() * TAU) * randf_range(20.0, 90.0), "left": randf_range(0.35, 0.9)})


## 其余的都收起红光，加速朝 toward（画面外）追过去，飞出这片天就没了。
func chase(toward: Vector2) -> void:
	var n := 0
	for d in _drones:
		if d["dead"] or d["gone"]:
			continue
		d["target"] = toward + Vector2(0, randf_range(-14.0, 14.0))
		d["fly"] = 40.0 + n * 12.0
		d["accel"] = 260.0
		d["leave"] = true
		d["beam_off"] = true
		n += 1


## 一架从 from 横穿到 to（都可以在画面外），不扫，只是赶路。
func fly_through(from: Vector2, to: Vector2, speed := 240.0) -> void:
	var d := _new(from)
	d["target"] = to
	d["fly"] = speed
	d["leave"] = true
	d["beam"] = 0.0
	d["beam_off"] = true
	_drones.append(d)


## 一架贴着窗外飞过去：从 from 到 to，用 seconds 秒，一边飞一边扫，飞过去就没了。
func pass_by(from: Vector2, to: Vector2, seconds: float) -> void:
	var d := _new(from)
	d["target"] = to
	d["fly"] = from.distance_to(to) / maxf(seconds, 0.1)
	d["leave"] = true
	d["sweep_speed"] = 2.2
	_drones.append(d)


## 还活着的无人机。
func alive() -> Array[int]:
	var out: Array[int] = []
	for i in _drones.size():
		if not _drones[i]["dead"] and not _drones[i]["gone"]:
			out.append(i)
	return out


func drone_pos(i: int) -> Vector2:
	return _drones[i]["pos"]


func _process(delta: float) -> void:
	_t += delta
	_sky_flash = move_toward(_sky_flash, 0.0, delta * 2.6)
	for d in _drones:
		if d["gone"]:
			continue
		if d["dead"]:
			# 被击落：打着转往下掉，拖着烟和火星。
			d["vel"] += Vector2(0, 120.0) * delta
			d["pos"] += d["vel"] * delta
			d["spin"] += delta * 8.0
			d["dead_t"] = float(d.get("dead_t", 0.0)) + delta
			if randf() < delta * 26.0:
				_smoke.append({"pos": d["pos"], "vel": Vector2(randf_range(-6, 6), randf_range(-14, -4)), "t": 0.0, "life": randf_range(0.7, 1.2)})
			if randf() < delta * 22.0:
				_sparks.append({"pos": d["pos"], "vel": Vector2(randf_range(-14, 14), randf_range(-24, 4)), "left": 0.45})
			if d["pos"].y > beam_end_y + 4.0:
				d["gone"] = true
				_booms.append({"at": Vector2(d["pos"].x, beam_end_y), "t": 0.0, "big": false})
			continue
		# 红光：追出去的时候很快收掉。
		d["beam"] = move_toward(d["beam"], 0.0 if d.get("beam_off", false) else 1.0, delta * 5.0)
		d["sweep"] += delta * d["sweep_speed"]
		var target: Vector2 = d["target"]
		if target != Vector2.INF:
			d["fly"] = d["fly"] + d.get("accel", 0.0) * delta
			d["pos"] = (d["pos"] as Vector2).move_toward(target, d["fly"] * delta)
			var p: Vector2 = d["pos"]
			var outside := not rect.grow(24.0).has_point(p)
			if p.distance_to(target) < 1.0 or (d["leave"] and outside and d["fly"] > 0.0 and _heading_out(p, target)):
				if d["leave"]:
					d["gone"] = true
				else:
					d["target"] = Vector2.INF
					d["home"] = target
		else:
			d["phase"] += delta * d["speed"]
			d["pos"] = d["home"] + Vector2(sin(d["phase"]) * d["patrol"], sin(d["phase"] * 1.7) * 2.0)
	for l in _lasers:
		l["t"] += delta
	_lasers = _lasers.filter(func(l: Dictionary) -> bool: return l["t"] < LASER_TIME)
	for b in _booms:
		b["t"] += delta
	_booms = _booms.filter(func(b: Dictionary) -> bool: return b["t"] < 0.6)
	for s in _sparks:
		s["left"] -= delta
		s["vel"] = s["vel"] * (1.0 - delta * 1.5) + Vector2(0, 110.0) * delta
		s["pos"] += s["vel"] * delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s["left"] > 0.0)
	for s in _smoke:
		s["t"] += delta
		s["pos"] += s["vel"] * delta
	_smoke = _smoke.filter(func(s: Dictionary) -> bool: return s["t"] < s["life"])
	queue_redraw()
	_glow.queue_redraw()


## 已经在这片天外面、而且还在往外飞。
func _heading_out(p: Vector2, target: Vector2) -> bool:
	return rect.get_center().distance_to(target) > rect.get_center().distance_to(p) - 1.0


# ---------------------------------------------------------------- 不发光的：烟、机身

func _draw() -> void:
	for s in _smoke:
		var k: float = s["t"] / s["life"]
		var r := (1.5 + 3.5 * k) * size * 0.5
		draw_circle((s["pos"] as Vector2).round(), r, Color(0.09, 0.09, 0.11, 0.5 * (1.0 - k)))
	for d in _drones:
		if not d["gone"]:
			_draw_drone((d["pos"] as Vector2).round(), d)


func _draw_drone(p: Vector2, d: Dictionary) -> void:
	# 美术的四旋翼（2026-11-26 交付）：远处的用 16×8 那套，贴着窗外的用 32×24 那套；被击落的换成冒烟下坠的三帧。
	var far := size < 2.5
	var dead: bool = d["dead"]
	var file := ("fx/fx_drone_far" if far else "fx/fx_drone") + ("_hit.png" if dead else ".png")
	var t := Art.tex(file)
	if t == null:
		return
	var n := 3 if dead else 4
	var w := t.get_width() / n
	var h := t.get_height()
	# 活着的：旋翼四帧循环（每架错开一点）；击落的：三帧放完停在最后一帧
	var f := mini(int(float(d.get("dead_t", 0.0)) * 10.0), n - 1) if dead else int(_t * 10.0 + float(d["phase"])) % n
	draw_texture_rect_region(t, Rect2(p - Vector2(w, h) * 0.5, Vector2(w, h)), Rect2(f * w, 0, w, h))


# ---------------------------------------------------------------- 发光的：红灯、红光、激光、爆闪、火星

func _draw_glow() -> void:
	# 激光击中的一瞬间，整片天泛一下蓝
	if _sky_flash > 0.0:
		_glow.draw_rect(rect, Color(LASER, 0.08 * _sky_flash))
	for d in _drones:
		if d["gone"] or d["dead"]:
			continue
		var p: Vector2 = (d["pos"] as Vector2).round()
		var s := size * 0.5
		var lamp := p + Vector2(0, 3 * s)
		if d["beam"] > 0.02:
			_draw_beam(lamp, d)
		# 红灯：一个亮点加两圈光晕
		var blink := 0.7 + sin(_t * 6.0 + d["phase"]) * 0.3
		_glow.draw_circle(lamp, 5.0 * s, Color(RED, 0.10 * blink))
		_glow.draw_circle(lamp, 2.5 * s, Color(RED, 0.28 * blink))
		_glow.draw_rect(Rect2(lamp - Vector2(s, s), Vector2(2 * s, 2 * s)), Color(1.0, 0.5, 0.4, blink))
	for l in _lasers:
		_draw_laser(l)
	for b in _booms:
		var k: float = b["t"] / 0.6
		var big: float = 1.0 if b["big"] else 0.5
		_glow.draw_circle(b["at"], (4.0 + 26.0 * k) * big, Color(LASER if b["big"] else Color(1.0, 0.6, 0.3), 0.35 * (1.0 - k) ** 2.0))
		_glow.draw_circle(b["at"], (3.0 + 9.0 * k) * big, Color(1.0, 0.95, 0.85, 0.95 * (1.0 - k) ** 3.0))
		# 一圈往外扩的光环
		_glow.draw_arc(b["at"], (6.0 + 40.0 * k) * big, 0.0, TAU, 28, Color(LASER_CORE, 0.5 * (1.0 - k) ** 2.0), 1.0)
	for s in _sparks:
		var a := clampf(s["left"] * 2.2, 0.0, 1.0)
		_glow.draw_rect(Rect2((s["pos"] as Vector2).round(), Vector2(1, 1) * maxf(size * 0.5, 1.0)), Color(1.0, 0.7, 0.35, a))


## 扫描光：从灯往下张开的一大片红色网点（像一张往下罩的网），来回扫；越远越淡，
## 有一道亮带顺着光束一遍一遍往下刷。网点是钉在空间里的，光束扫过哪里，哪里的点就亮起来。
func _draw_beam(origin: Vector2, d: Dictionary) -> void:
	var ang := sin(d["sweep"]) * 0.4
	var dir := Vector2(sin(ang), cos(ang))
	var side := Vector2(dir.y, -dir.x)
	var len := maxf((beam_end_y - origin.y) / maxf(dir.y, 0.2), 6.0)
	var spread := tan(BEAM_HALF_ANGLE)
	var a: float = beam_alpha * d["beam"]
	var end := origin + dir * len
	var half := len * spread
	# 底下一层很淡的光锥，让网点连成一片
	_glow.draw_polygon(
			PackedVector2Array([origin, end + side * half, end - side * half]),
			PackedColorArray([Color(RED, a * 0.3), Color(RED, a * 0.06), Color(RED, a * 0.06)]))
	# 网点
	var g := maxf(4.0, size * 2.5)
	var dot := maxf(1.0, roundf(size * 0.8))
	var band := fmod(_t * 55.0 + d["phase"] * 20.0, len + 24.0)
	var x0 := minf(origin.x, minf(end.x - half, end.x + half))
	var x1 := maxf(origin.x, maxf(end.x - half, end.x + half))
	var row := int(floorf(origin.y / g))
	var last := int(ceilf((origin.y + len) / g))
	while row <= last:
		var py := row * g
		var px := floorf(x0 / g) * g + (g * 0.5 if row % 2 != 0 else 0.0)
		while px <= x1:
			var rel := Vector2(px, py) - origin
			var along := rel.dot(dir)
			if along > 3.0 and along < len and absf(rel.dot(side)) <= along * spread:
				var fade := 1.0 - 0.7 * along / len
				var hot := clampf(1.0 - absf(along - band) / 9.0, 0.0, 1.0)
				_glow.draw_rect(Rect2(px, py, dot, dot), Color(RED, minf(a * (0.75 + 1.6 * hot) * fade, 1.0)))
			px += g
		row += 1


## 蓝色激光：外面一圈宽的光晕、一层中等的蓝、最里面一条发白的芯；出现时最亮，然后抖着暗下去。
func _draw_laser(l: Dictionary) -> void:
	var k: float = l["t"] / LASER_TIME
	var a := (1.0 - k) ** 1.5 * (0.8 + sin(l["t"] * 90.0) * 0.2)
	var from: Vector2 = l["a"]
	var to: Vector2 = l["b"]
	var grow := 1.0 + (1.0 - k) * 0.6
	_glow.draw_line(from, to, Color(LASER, 0.14 * a), 9.0 * grow)
	_glow.draw_line(from, to, Color(LASER, 0.35 * a), 4.0 * grow)
	_glow.draw_line(from, to, Color(LASER_CORE, 0.95 * a), 1.5)
	# 击中点的光球
	_glow.draw_circle(to, 7.0 * grow, Color(LASER, 0.4 * a))
	_glow.draw_circle(to, 3.0 * grow, Color(LASER_CORE, 0.9 * a))
