extends Level
## 第一段·校园一角：会长在这里等，给失联名录和耳机（s1_07–12）。


## 无人机活动的范围：大树右边、地平线以上的整片天，一直到场景最右边。
## 背景是分层的：无人机夹在远景和中景之间飞，所以飞过大树、门柱、围墙、树篱时会被挡住，
## 一直飞到画面边缘才消失。
const SKY := Rect2(690, 0, 846, 300)
## 远处的地平线（SKY 里的 y）：红光扫到这里为止，被击落的也掉到这里。
const HORIZON := 268.0
## 主角走过这个位置时，远处有一架被击落。
const SHOT_AT_X := 930.0

var _sky: DroneSky
var _shot := false


func _ready() -> void:
	super()
	entity("asta").enabled = not Game.seen("s1_12")
	_sky = DroneSky.in_window(self, SKY)
	_sky.beam_end_y = HORIZON
	_sky.add_drone(Vector2(226, 210), 44.0)
	_sky.add_drone(Vector2(361, 220), 60.0)
	_sky.add_drone(Vector2(491, 208), 36.0)
	_shot = Game.flag("drone_shot")


func _process(_delta: float) -> void:
	if _shot or hero == null or hero.position.x < SHOT_AT_X:
		return
	_shot = true
	Game.set_flag("drone_shot")
	_shoot_down()


## 一道蓝色的激光从画面右边很远的地方射过来，击落最靠右的一架。
## 其余的立刻收起红光，朝激光射来的方向追出画面；紧接着又有几架从左边横穿过去，追向同一个方向。
func _shoot_down() -> void:
	var alive := _sky.alive()
	if alive.is_empty():
		return
	var victim: int = alive[0]
	for i in alive:
		if _sky.drone_pos(i).x > _sky.drone_pos(victim).x:
			victim = i
	# 激光的来处：右边画面外、地平线附近。声音只有激光和无人机追出去的破空声。
	var source := Vector2(SKY.size.x + 160.0, HORIZON - 14.0)
	Game.sfx("laser", -5.0)
	_sky.shoot_down(victim, source)
	await get_tree().create_timer(0.65).timeout
	# 破空声是一段五秒多的战机飞过（逼近、最响、远去），整群追过去只放一次。
	Game.sfx("whoosh", -4.0)
	_sky.chase(Vector2(SKY.size.x + 120.0, 190.0))
	for i in 3:
		await get_tree().create_timer(0.45 + 0.2 * i).timeout
		_sky.fly_through(Vector2(-30.0, 200.0 + 12.0 * i), Vector2(SKY.size.x + 80.0, 150.0 + 20.0 * i), 250.0 + 30.0 * i)


func interact(e: Entity) -> void:
	if e.id == "asta":
		await Story.play("s1_06")
		await Story.play("s1_07")
		e.talk_real = false


## 没和会长说完话，不让往老校舍走。
func allow_exit(side: String) -> bool:
	if side == "right" and not Game.seen("s1_12"):
		await Story.play("x_missing_talk")
		return false
	return true
