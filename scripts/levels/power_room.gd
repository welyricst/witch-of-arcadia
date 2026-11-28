extends Level
## 第三段·电力室（只有现实）：地下室走廊走到头。推上总闸，楼上的走廊亮灯，阿卡迪亚放晴（s3_20）。
## 推闸之前屋里是暗的，和外面的走廊一个调子。


## 灯还没亮时画面压到多暗。
const DARK := Color(0.36, 0.42, 0.44)


## 电闸的样子（美术总包 OB07，11/27）：新画里的电闸面板开关两张一样，盖一块单独的电闸板上去才看得出开合。
## 1 倍原图坐标，正好盖住画里那块面板。
const BREAKER_AT := Vector2(103, 58)
var _breaker: Sprite2D
var _indicator: Sprite2D


func _ready() -> void:
	if not Game.flag("power_on"):
		ambient_real = DARK
	super()
	_breaker = _panel_sprite("breaker_closed" if Game.flag("power_on") else "breaker_open")
	_indicator = _panel_sprite("indicator_red")
	_indicator.visible = Game.flag("power_on")
	if Game.flag("power_on"):
		set_bg(Game.REAL, "power_on")
		entity("switch").talk_real = false


func _panel_sprite(file: String) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = Art.tex("fx/power/%s.png" % file)
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.scale = Vector2(3, 3)
	sp.position = BREAKER_AT * 3.0
	# 背景中景上面、人后面
	sp.z_index = -39
	add_child(sp)
	return sp


func interact(e: Entity) -> void:
	if e.id == "switch":
		await Story.play("s3_20")
		e.talk_real = false
		Game.set_flag("power_on")
		await _throw_switch()
	else:
		super(e)


## 合闸：很沉的一声“哐”。电闸推上去就是上去了；只有灯管闪三下才亮稳。
func _throw_switch() -> void:
	hero.frozen = true
	# 拉杆推到一半、再推到底
	_breaker.texture = Art.tex("fx/power/breaker_halfway.png")
	get_tree().create_timer(0.09).timeout.connect(func() -> void:
		_breaker.texture = Art.tex("fx/power/breaker_closed.png")
		_indicator.visible = true)
	# 金属插销先响，紧跟着一声沉的撞击（Kenney 的 CC0 音效，压低了音调）
	Game.main.play_sfx("breaker_latch", 0.0, 0.8)
	get_tree().create_timer(0.1).timeout.connect(func() -> void:
		Game.main.play_sfx("breaker_clunk", 3.0, 0.6))
	# 电闸已经合上，但灯还没亮：画面先压暗。
	set_bg(Game.REAL, "power_on")
	_ambient.color = DARK
	await get_tree().create_timer(0.7).timeout
	var buzz: AudioStreamPlayer = Game.main.play_sfx("light_buzz", -4.0)
	for i in 3:
		_ambient.color = Color.WHITE
		Game.sfx("tick", -8.0)
		await get_tree().create_timer(0.06 + 0.05 * i).timeout
		_ambient.color = DARK
		await get_tree().create_timer(0.18 - 0.04 * i).timeout
	_ambient.color = Color.WHITE
	ambient_real = Color.WHITE
	hero.frozen = false
	# 灯管的嗡声留两秒再淡掉。
	if buzz:
		var tw := create_tween()
		tw.tween_interval(1.6)
		tw.tween_property(buzz, ^"volume_db", -40.0, 1.2)
		tw.tween_callback(buzz.queue_free)
