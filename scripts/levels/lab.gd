extends Level
## 第四段·地下室库房（现实）↔ 地下室研究室（阿卡迪亚）。
## 现实里只有旧书和灰（s4_01）；切过去是一间冷清的研究室（s4_02）。
## 实验台（s4_03–04）→ 台灯闪了几下，出现记忆碎片的虚影（s4_05–10）；
## 书架夹缝里是帕特的笔记本（s4_11–12）和压在下面的中止指令（s4_13）。


func _ready() -> void:
	super()
	entity("fragment").enabled = false
	_refresh()


func _refresh() -> void:
	# 夹缝里的东西（笔记本、中止指令）拿走以后交互点就消失（策划 11/27：拾取的交互做完就没了）；实验台照旧能再看。
	var left := not Game.has_item("item_05")
	entity("gap").talk_real = left
	entity("gap").talk_mind = left


func enter(_spawn: String) -> void:
	Game.segment = maxi(Game.segment, 4)
	if not Game.seen("s4_01"):
		await Story.play("s4_01")


func world_switched() -> void:
	if Game.world == Game.MIND and not Game.seen("s4_02"):
		await Story.play("s4_02")


func interact(e: Entity) -> void:
	match e.id:
		"bench":
			var again := Game.seen("s4_10")
			await Story.play("s4_03")
			# 虚影只出现一次
			if not again:
				await _fragment()
		"gap":
			await Story.play("s4_11")
			await Story.play("s4_13")
		"exit":
			# 实验台和夹缝都查完才走。
			if Game.seen("s4_02") and not (Game.seen("s4_10") and Game.has_item("item_05")):
				await Story.play("x_missing_look")
				return
			go("basement:door")
			return
	_refresh()


## 台灯忽明忽暗，书桌另一侧浮出一道残缺的虚影；话说完就碎掉。
func _fragment() -> void:
	var f := entity("fragment")
	hero.frozen = true
	var buzz: AudioStreamPlayer = Game.main.play_sfx("light_buzz", -8.0)
	for i in 3:
		_ambient.color = Color(0.55, 0.6, 0.7)
		await get_tree().create_timer(0.09).timeout
		_ambient.color = Color.WHITE
		await get_tree().create_timer(0.12 + 0.06 * i).timeout
	# 灯管的嗡声闪完就淡掉
	if buzz:
		var off := create_tween()
		off.tween_property(buzz, ^"volume_db", -40.0, 0.8)
		off.tween_callback(buzz.queue_free)
	f.enabled = true
	f.modulate = Color(0.7, 0.9, 1.0, 0.0)
	create_tween().tween_property(f, ^"modulate:a", 0.55, 0.6)
	hero.frozen = false
	# 旁白写到“虚影……碎裂消散”（s4_09）的时候她就碎掉，不等整段话说完。
	var vanish := func(id: String) -> void:
		if id != "s4_09" or not f.enabled:
			return
		await get_tree().create_timer(1.3).timeout
		Game.sfx("glitch", -4.0)
		await _signal_out(f)
		f.enabled = false
	Story.line_started.connect(vanish)
	await Story.play("s4_05")
	Story.line_started.disconnect(vanish)
	f.enabled = false


## 虚影消失：像信号不好的投影，闪几下、左右错开一两下，然后没了（策划 11/27：不要碎片迸开；周围的碎片也删了）。
func _signal_out(f: Node2D) -> void:
	var home := f.position
	var alive: Array[CanvasItem] = [f]
	var base_a := {}
	for n in alive:
		base_a[n] = n.modulate.a
	# 每一步：(亮度倍数, 横向错开, 停多久)
	var steps := [[0.0, 0.0, 0.06], [1.0, 3.0, 0.05], [0.25, -2.0, 0.08], [0.0, 0.0, 0.1], [0.9, -4.0, 0.04], [0.0, 0.0, 0.05],
			[0.6, 2.0, 0.07], [0.0, 0.0, 0.14], [0.35, 0.0, 0.04], [0.0, 0.0, 0.0]]
	for st: Array in steps:
		for n in alive:
			if is_instance_valid(n):
				n.modulate.a = float(base_a[n]) * float(st[0])
		f.position = home + Vector2(float(st[1]) * 2.0, 0.0)
		if float(st[2]) > 0.0:
			await get_tree().create_timer(float(st[2])).timeout
	f.position = home
