extends Level
## 第六段·广播室：进来发现根本没有操控台，想切回现实（s6_06）。
## 主角全程能走动，只是能做的事只有切换。屏幕下方是 Shift 键的提示；按住的时候画面正中出现一块怀表，表里的轮盘跟着读条转。
## （2026-11-26 按策划的新稿和美术特效包 v2.4 重做了后半。）
##   第一次按满：黑了一下，真的回到了现实的广播室（校服、现实的房间）。
##     说完“得先离开这里去找会长”，墙角地缝渗出一层薄薄的黑水，黑色的碎屑违背重力慢慢往上飘；门“咔”地反锁。
##     走到门口一碰，门锁死了，提示再出现（这回写的是“进入阿卡迪亚”）。
##   第二次（策划 11/27：原来的第二、三次合成一次，一共三次）：读到七成，暗处闪出一道站着不动的黑影，
##     怀表卡死、剧烈抖动、弹回原位；黑了一下，被拉回阿卡迪亚，整个房间染成红色；黑水爬上墙，怀表从此歪着，沾上黑紫的裂纹。
##   第三次：怀表照常亮起来读条，房间却从四周往里被吞成全黑，只剩正中的怀表；一只手从它正后方显出来，五指扣住，
##     读条刹停、倒退归零，怀表泛红发抖；手一攥，怀表碎成渣。画面闪回广播室：墙和地板裂成几块往下塌，主角踩空掉下去。
##     黑 0.3 秒，直接落在旧图书馆大厅（s6_08 那句旁白不再显示）。

const BLOOD := Color(1.0, 0.36, 0.33)
const ART := "fx/broadcast/"
## 第二次读到多少卡死；第三次读到多少开始被吞黑。
const JAM_AT := 0.7
const SWALLOW_AT := 0.25

var _step := 0
## 门：第一次切换以后才能碰。
var _door: Entity
var _dial: BroadcastDial
## 挂在界面层上的东西（吞黑、反色、塌下去的碎块、替身）都放在它里面，离开场景时一起收掉。
var _fx: Control
## 演出自己在推怀表（不跟着玩家的读条走）。
var _scripted := false
## 两层黑水、往上飘的碎屑、那层很低的底噪。
var _seep: Array[Sprite2D] = []
var _motes: CPUParticles2D
var _hum: AudioStreamPlayer
## 最后一次演出里还在响的音效（切黑时掐掉）。
var _tails: Array[AudioStreamPlayer] = []


func _ready() -> void:
	Game.set_world(Game.MIND)
	_door = Entity.new()
	_door.name = "Door"
	_door.id = "door"
	_door.kind = "ob"
	_door.prompt = "ui.enter"
	_door.reach = 44.0
	_door.talk_real = false
	_door.talk_mind = false
	add_child(_door)
	super()
	_door.position = Vector2(80.0, wall_y())
	_build_blackwater()


func _exit_tree() -> void:
	if is_instance_valid(_fx):
		_fx.queue_free()
	if Game.main:
		Game.main.switch_at = 1.0
		Game.main.switch_icon.stay_down = false
		Game.main.switch_icon.tuck = false


func enter(_spawn: String) -> void:
	if Game.seen("s6_08"):
		return
	_fx = Control.new()
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.main.ui_root().add_child(_fx)
	# 排在对话框下面：演出中间要出旁白，不能被吞黑、塌陷的黑底盖住
	Game.main.ui_root().move_child(_fx, Game.main.dialogue.get_index())
	_dial = BroadcastDial.new()
	_fx.add_child(_dial)
	hero.frozen = true
	await hero.walk_to(330.0)
	await get_tree().create_timer(0.6).timeout
	await Story.play_ids(["s6_05", "s6_06"])
	# 放开走动；能做的只有切换。
	Game.switch_unlocked = true
	Game.switch_disabled = false
	Game.switch_hook = _on_switch
	_step = 0
	hero.frozen = false
	_show_icon()


func _show_icon(right: StringName = &"ui.switch_back") -> void:
	Game.main.switch_icon.stay_down = true
	Game.main.switch_icon.appear(right)


func _process(_delta: float) -> void:
	# 怀表的轮盘跟着读条转
	if _dial and not _scripted:
		_dial.progress = Game.main.switch_icon.progress
	# 正中的大怀表出来的时候，底下那块小的让开（画面上只留一块表）
	if _dial and Game.main:
		Game.main.switch_icon.tuck = _dial.hold or _dial.progress > 0.01


func interact(e: Entity) -> void:
	if e.id != "door":
		return
	_door.talk_real = false
	_door.talk_mind = false
	await Story.play_ids(["x_broadcast_3"])
	# 门锁死了：只剩切换这一条路（人还能走）。
	Game.switch_disabled = false
	Game.switch_hook = _on_switch
	_step = 1
	# 这一次读到七成就卡死
	Game.main.switch_at = JAM_AT
	_show_icon(&"ui.switch_enter")


## 读条读满了（第二、三次是读到一半就进来）。
func _on_switch() -> void:
	var main := Game.main
	main.clear_hint()
	match _step:
		0:
			# 黑了一下：回到现实的广播室。
			main.cut_to_black()
			await get_tree().create_timer(0.9).timeout
			# 切过这一次，失灵乱跳的怀表恢复正常（策划 11/27）
			Game.set_flag("watch.glitch_over")
			Game.set_world(Game.REAL)
			apply_world(Game.REAL)
			await main.reveal_from_black()
			await get_tree().create_timer(1.0).timeout
			await Story.play_ids(["x_broadcast_2"])
			# 墙角渗出黑水，门反锁
			await _first_omen()
			# “得先离开这里去找会长”：让玩家自己去碰门。
			Game.switch_hook = Callable()
			Game.switch_disabled = true
			_door.talk_real = true
			_door.talk_mind = true
		1:
			# 读到七成卡死，被拉回阿卡迪亚，房间整个是红的，怀表被污染
			await _jam()
			_step = 2
			main.switch_at = SWALLOW_AT
			_show_icon()
		2:
			await _crushed()
			Game.switch_hook = Callable()
			Game.switch_disabled = true
			go("court:start", false)


# ---------------------------------------------------------------- 黑水

func _build_blackwater() -> void:
	# 两层渗水：贴在整个房间上（图是 256×144，放大 3 倍正好一屏），在背景前面、人后面
	for n in [1, 2]:
		var s := Sprite2D.new()
		s.texture = Art.tex(ART + "bc_seep_%d.png" % n)
		s.centered = false
		s.scale = Vector2(3, 3)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_index = -20
		s.modulate.a = 0.0
		s.visible = false
		add_child(s)
		_seep.append(s)
	# 黑色的碎屑违背重力慢慢往上飘
	_motes = CPUParticles2D.new()
	_motes.texture = Art.tex(ART + "bc_mote_0.png")
	_motes.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_motes.amount = 12
	_motes.lifetime = 2.6
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.emission_rect_extents = Vector2(Main.VIEW.x * 0.5, 6.0)
	_motes.position = Vector2(Main.VIEW.x * 0.5, floor_y() + 6.0)
	_motes.direction = Vector2(0, -1)
	_motes.spread = 16.0
	_motes.gravity = Vector2(0, -30.0)
	_motes.initial_velocity_min = 8.0
	_motes.initial_velocity_max = 30.0
	_motes.scale_amount_min = 1.0
	_motes.scale_amount_max = 2.0
	_motes.z_index = -19
	_motes.emitting = false
	add_child(_motes)


## 第 n 层黑水渗出来（1 = 地缝墙角薄薄一层，2 = 爬上墙）。
func _seep_in(n: int, seconds: float) -> void:
	var s := _seep[n - 1]
	s.visible = true
	create_tween().tween_property(s, ^"modulate:a", 1.0, seconds)
	_motes.emitting = true
	if n == 2:
		_motes.amount = 26


## 第一次回到现实、说完话以后：渗水、碎屑上浮、门反锁，一层很低的底噪压上来。
func _first_omen() -> void:
	await get_tree().create_timer(0.4).timeout
	_seep_in(1, 1.6)
	# 底噪：策划点名要的（平时的规矩是不加房间底噪，这里是例外）。循环要先复制资源再设，不然会改到别处在用的那一份。
	var src := Sfx.stream("rumble")
	if src:
		var loop := src.duplicate() as AudioStream
		loop.set(&"loop", true)
		_hum = AudioStreamPlayer.new()
		_hum.stream = loop
		_hum.pitch_scale = 0.6
		_hum.volume_db = -50.0
		add_child(_hum)
		_hum.play()
		create_tween().tween_property(_hum, ^"volume_db", -23.0, 2.5)
	await get_tree().create_timer(0.9).timeout
	Game.sfx("lock_engage", -2.0)
	Game.main.shake(1.5, 0.15)
	await get_tree().create_timer(0.8).timeout


func _hum_out(seconds: float) -> void:
	if is_instance_valid(_hum):
		var tw := create_tween()
		tw.tween_property(_hum, ^"volume_db", -60.0, seconds)
		tw.tween_callback(_hum.queue_free)


# ---------------------------------------------------------------- 第二次：读到七成卡死，被拉回红色的阿卡迪亚

func _jam() -> void:
	var main := Game.main
	_scripted = true
	# 演出期间不认切换键（玩家多半还按着，不然底下那块小表会在黑屏上亮出来）
	Game.switch_disabled = true
	_dial.progress = JAM_AT
	_dial.hold = true
	main.snap_out_of_focus()
	# 读到七成：现实房间的暗处闪出一道站着不动的黑影
	var shade := _shadow_figure()
	Game.sfx("signal_glitch", -4.0)
	await get_tree().create_timer(0.15).timeout
	shade.queue_free()
	# 怀表卡死：泛红、剧烈抖
	_dial.red = 1.0
	_dial.shake_amp = 4.0
	Game.sfx("switch_jam", 2.0)
	main.shake(5.0, 0.35)
	await get_tree().create_timer(0.55).timeout
	# 弹回原位
	_dial.shake_amp = 0.0
	Game.main.play_sfx("switch_lever", -5.0, 0.8)
	var back := create_tween().set_parallel(true)
	back.tween_property(_dial, ^"progress", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	back.tween_property(_dial, ^"red", 0.0, 0.5)
	await back.finished
	# 被拉回阿卡迪亚：黑一下，房间变回阿卡迪亚的样子，却整个是红的（怀表在界面层，黑屏时先收起来）
	_dial.hold = false
	main.switch_icon.vanish()
	main.cut_to_black()
	await get_tree().create_timer(0.9).timeout
	Game.set_world(Game.MIND)
	apply_world(Game.MIND)
	_ambient.color = BLOOD
	Game.sfx("red_room", -4.0)
	await main.reveal_from_black()
	await get_tree().create_timer(0.3).timeout
	# 黑水爬上墙；怀表亮出来，从此歪着，沾上黑紫的裂纹
	_dial.hold = true
	Game.sfx("shadow_surge", -7.0)
	_seep_in(2, 1.2)
	await get_tree().create_timer(0.5).timeout
	_dial.corrupted = true
	# 从此以后平时的切换怀表也是被污染的样子（策划 11/26：不再变回原样）
	Game.set_flag("watch.corrupt")
	main.shake(2.0, 0.2)
	await get_tree().create_timer(0.9).timeout
	_dial.hold = false
	_scripted = false
	Game.switch_disabled = false


## 现实里暗处的那道黑影：一个和主角一样高的人形剪影，站在主角身后靠门的暗处，一动不动。
func _shadow_figure() -> Node2D:
	var holder := Node2D.new()
	var x := hero.position.x - 120.0 if hero.position.x > 220.0 else hero.position.x + 120.0
	holder.position = Vector2(x, floor_y())
	holder.z_index = 9
	var sp := Art.make_char("hero", Game.REAL)
	if sp:
		sp.self_modulate = Color(0.055, 0.035, 0.08)
		holder.add_child(sp)
	add_child(holder)
	return holder


# ---------------------------------------------------------------- 第三次：吞黑、单手捏碎、塌陷

func _crushed() -> void:
	var main := Game.main
	_scripted = true
	Game.busy_cutscene = true
	hero.frozen = true
	main.switch_icon.vanish()
	_dial.hold = true
	_dial.progress = SWALLOW_AT
	main.snap_out_of_focus()
	# 音乐抽空，耳鸣渐强
	main.play_bgm("")
	var ring := main.play_sfx("tinnitus", -30.0)
	if ring:
		create_tween().tween_property(ring, ^"volume_db", -6.0, 2.6)

	# 0.0–1.5 秒：怀表照常读条；房间从四周往里被吞黑，最后只剩正中的怀表
	var swallow := ColorRect.new()
	swallow.set_anchors_preset(Control.PRESET_FULL_RECT)
	swallow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/bc_swallow.gdshader")
	# 先给初值：没赋过值的着色器参数，补间找不到它
	sm.set_shader_parameter(&"amount", 0.0)
	swallow.material = sm
	_fx.add_child(swallow)
	_fx.move_child(swallow, 0)
	var a := create_tween().set_parallel(true)
	a.tween_property(sm, ^"shader_parameter/amount", 1.0, 1.5)
	a.tween_property(_dial, ^"progress", 0.82, 1.5)
	await a.finished

	# 1.5–3.0 秒：一只手从怀表正后方显出来，贴上去
	_dial.hand_emerge(0.5)
	await get_tree().create_timer(0.55).timeout
	_dial.hand_pose(1)
	await get_tree().create_timer(0.35).timeout
	# 五指扣住：读条刹停，倒退归零，怀表泛红、高频发抖
	_dial.hand_pose(2)
	# 心跳一下，整屏反色一闪（策划 11/26 下午）
	_tail("heartbeat_one", 2.0)
	_tail("caught", -4.0)
	_invert_flash()
	main.shake(3.0, 0.2)
	var rewind := create_tween().set_parallel(true)
	rewind.tween_property(_dial, ^"progress", 0.0, 0.35).set_ease(Tween.EASE_OUT)
	rewind.tween_property(_dial, ^"red", 1.0, 0.3)
	for i in 4:
		_tail("clock_tick", -6.0, 1.5 - i * 0.12)
		await get_tree().create_timer(0.07).timeout
	_dial.shake_amp = 1.5
	# 停在这个画面上出旁白（“心脏仿佛被人从背后攥住……”）；耳鸣压低一点，别盖过字
	if is_instance_valid(ring):
		create_tween().tween_property(ring, ^"volume_db", -18.0, 0.4)
	await Story.play_ids(["x_broadcast_grip"])
	# 扣紧，停住蓄力：像玻璃受压的咯吱声
	_tail("crack_small", -5.0, 0.55)
	await get_tree().create_timer(0.32).timeout

	# 3.0–3.5 秒：攥紧。反色顿一下，强震，怀表碎成渣
	_hum_out(0.05)
	if is_instance_valid(ring):
		ring.stop()
	var hit := ColorRect.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hm := ShaderMaterial.new()
	hm.shader = preload("res://shaders/bc_invert.gdshader")
	hm.set_shader_parameter(&"afterimage", 0.0)
	hit.material = hm
	_fx.add_child(hit)
	_dial.crush()
	_tail("glass_shatter", 0.0)
	_tail("shatter_heavy", -2.0)
	main.shake(12.0, 0.4)
	await get_tree().create_timer(0.08).timeout
	hm.set_shader_parameter(&"afterimage", 1.0)
	await get_tree().create_timer(0.04).timeout
	hit.queue_free()
	await get_tree().create_timer(0.38).timeout

	# 3.5–5.5 秒：闪回广播室。黑水沸腾，墙和地板裂成几块往下塌，主角踩空
	_dial.hand_fade(0.12)
	swallow.queue_free()
	_motes.amount = 60
	_motes.initial_velocity_max = 90.0
	main.flash(Color(0.75, 0.6, 0.9), 0.25, 0.7)
	main.shake(7.0, 1.6)
	_tail("crack_big", -4.0, 0.8)
	_tail("world_break_low", -4.0)
	await get_tree().create_timer(0.22).timeout
	await _collapse()

	# 切黑：还在响的碎裂、崩塌、风声一起掐掉（最长的有 6 秒，不掐会一直响到大厅里）
	main.cut_to_black()
	_cut_tails(0.25)
	# 塌陷用的黑底、碎块、替身清掉：它们在界面层里排在黑屏字上面，会把字盖住（画面这时已经全黑了）
	for c in _fx.get_children():
		if c != _dial:
			c.queue_free()
	# s6_08 那句原稿旁白不再显示（按 11/26 的演出稿），只记成看过；塌陷那句旁白在 _collapse 里
	Game.set_flag("seen.s6_08")
	# cut_to_black 只是把音乐静音：进大厅之前把静音放开
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), false)
	await get_tree().create_timer(0.3).timeout
	Game.busy_cutscene = false
	_scripted = false


## 整屏反色一闪（美术特效包的反色着色器，顿两拍）。
func _invert_flash() -> void:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/bc_invert.gdshader")
	m.set_shader_parameter(&"afterimage", 0.0)
	r.material = m
	_fx.add_child(r)
	await get_tree().create_timer(0.07).timeout
	m.set_shader_parameter(&"afterimage", 1.0)
	await get_tree().create_timer(0.05).timeout
	r.queue_free()


## 最后一次演出里放的音效：记下来，切黑的时候一起淡出掐掉。
func _tail(sfx_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	var p := Game.main.play_sfx(sfx_name, volume_db, pitch)
	if p:
		_tails.append(p)


func _cut_tails(seconds: float) -> void:
	for p in _tails:
		if is_instance_valid(p):
			var tw := p.create_tween()
			tw.tween_property(p, ^"volume_db", -60.0, seconds)
			tw.tween_callback(p.queue_free)
	_tails.clear()


## 把现在的画面拍下来：先停在完整的画面上（主角替身头顶冒感叹号）出一句旁白；翻过去从主角脚下炸开，碎成大小不一的碎片往下塌，人踩空掉下去。
func _collapse() -> void:
	# 无窗口跑自检时没有画面可拍，直接过
	if DisplayServer.get_name() == "headless":
		await Story.play_ids(["x_broadcast_fall"])
		await get_tree().create_timer(1.2).timeout
		return
	var at := Game.main.to_screen(hero.position)
	hero.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var tex := ImageTexture.create_from_image(img)
	var uv_scale := Vector2(img.get_size()) / Main.VIEW
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(black)
	# 先是完整的画面（一条裂缝都没有），只有主角替身头顶冒一个感叹号
	var whole := Polygon2D.new()
	whole.texture = tex
	whole.polygon = PackedVector2Array([Vector2.ZERO, Vector2(Main.VIEW.x, 0), Vector2(Main.VIEW), Vector2(0, Main.VIEW.y)])
	whole.uv = PackedVector2Array([Vector2.ZERO, Vector2(img.get_size().x, 0), Vector2(img.get_size()), Vector2(0, img.get_size().y)])
	_fx.add_child(whole)
	var body := Art.make_char("hero", Game.MIND)
	var stand_in := Node2D.new()
	stand_in.position = at
	if body:
		# 站姿（“踉跄/坠落”那套先不用，策划 11/26：让美术重做；交了新的再换回来）
		body.play("idle")
		stand_in.add_child(body)
	var alert := Sprite2D.new()
	alert.texture = Art.tex(ART + "bc_alert.png")
	alert.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alert.scale = Vector2(3, 3)
	alert.position = Vector2(0, -hero.height() - 26.0)
	stand_in.add_child(alert)
	_fx.add_child(stand_in)
	await get_tree().create_timer(0.35).timeout
	# 停在这个画面出旁白（“脚下骤然一空……”），翻过去才碎（策划 11/26 下午）
	await Story.play_ids(["x_broadcast_fall"])

	# 碎：从主角脚下炸开。碎片是大小不一的不规则多边形（按随机撒的点分区），脚下附近碎得细，远处是大块
	var impact := at + Vector2(0, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1126
	var seeds: Array[Vector2] = []
	for k in 22:
		var r := absf(rng.randfn(0.0, 110.0))
		var ang := rng.randf_range(0.0, TAU)
		seeds.append((impact + Vector2(cos(ang), sin(ang)) * r).clamp(Vector2.ZERO, Vector2(Main.VIEW)))
	for k in 30:
		seeds.append(Vector2(rng.randf_range(0.0, Main.VIEW.x), rng.randf_range(0.0, Main.VIEW.y)))
	var screen := PackedVector2Array([Vector2.ZERO, Vector2(Main.VIEW.x, 0), Vector2(Main.VIEW), Vector2(0, Main.VIEW.y)])
	var pieces: Array[Dictionary] = []
	for si in seeds.size():
		var cell := screen
		var sp: Vector2 = seeds[si]
		for oi in seeds.size():
			if oi == si or cell.is_empty():
				continue
			var o: Vector2 = seeds[oi]
			if o.distance_squared_to(sp) < 0.01:
				continue
			# 离 sp 比离 o 近的那一半
			var mid := (sp + o) * 0.5
			var n := (o - sp).normalized()
			var t := n.orthogonal() * 3000.0
			var half := PackedVector2Array([mid + t, mid - t, mid - t - n * 3000.0, mid + t - n * 3000.0])
			var cut := Geometry2D.intersect_polygons(cell, half)
			cell = cut[0] if not cut.is_empty() else PackedVector2Array()
		if cell.size() < 3:
			continue
		var c := Vector2.ZERO
		for q in cell:
			c += q
		c /= cell.size()
		pieces.append({"poly": cell, "c": c})
	whole.queue_free()
	var max_d := Vector2(Main.VIEW).length()
	var last: Tween
	var last_end := 0.0
	# 大块碎片各自松脱的时刻（配“一块块塌下去”的撞击声）
	var loosen: Array[float] = []
	for pc: Dictionary in pieces:
		var c: Vector2 = pc["c"]
		var block := Polygon2D.new()
		block.texture = tex
		block.position = c
		var local := PackedVector2Array()
		var uv := PackedVector2Array()
		for q: Vector2 in pc["poly"]:
			local.append(q - c)
			uv.append(q * uv_scale)
		block.polygon = local
		block.uv = uv
		_fx.add_child(block)
		# 从脚下往外先后松动；越小的越轻，迸得越开、转得越快
		var away := c - impact
		var d := away.length()
		var area := absf(_poly_area(local))
		var light := clampf(1.0 - area / 30000.0, 0.15, 1.0)
		var delay := d / max_d * 0.75 + rng.randf_range(0.0, 0.1)
		var v0 := away.normalized() * rng.randf_range(20.0, 110.0) * light + Vector2(0, -rng.randf_range(10.0, 90.0) * light)
		var spin := rng.randf_range(-3.0, 3.0) * (0.3 + light)
		var dur := 1.5
		if area > 2500.0:
			loosen.append(delay)
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_method(_fly_piece.bind(block, c, v0, spin), 0.0, dur, dur)
		if delay + dur > last_end:
			last_end = delay + dur
			last = tw
	Game.main.shake(6.0, 0.8)
	_tail("crack_big", -6.0, 0.7)
	# 碎片呼啸着落下去的整段，加上大块一块块松脱时的闷响（墙和地板塌下去，11/27 补）
	_tail("debris_fall", -5.0, 0.85)
	loosen.sort()
	var step := maxi(1, loosen.size() / 12)
	for i in range(0, loosen.size(), step):
		var at_s: float = loosen[i]
		var snd := "debris_wood_%d" % rng.randi_range(1, 5)
		var db := rng.randf_range(-15.0, -8.0)
		var pitch := rng.randf_range(0.55, 0.85)
		get_tree().create_timer(at_s).timeout.connect(func() -> void: _tail(snd, db, pitch))
	# 人跟着脚下第一批碎片掉下去
	_fx.move_child(stand_in, -1)
	await get_tree().create_timer(0.08).timeout
	Game.sfx("gasp", -2.0)
	alert.visible = false
	_tail("whoosh", -6.0, 0.8)
	var fall := create_tween()
	fall.tween_property(stand_in, ^"position:y", at.y + Main.VIEW.y, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if last:
		await last.finished


## 一片碎片的抛物线：初速度 v0、重力往下拽、自己转。t 是松动以后过了多少秒。
func _fly_piece(t: float, block: Polygon2D, c: Vector2, v0: Vector2, spin: float) -> void:
	if is_instance_valid(block):
		block.position = c + v0 * t + Vector2(0, 0.5 * 1100.0 * t * t)
		block.rotation = spin * t


func _poly_area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a * 0.5
