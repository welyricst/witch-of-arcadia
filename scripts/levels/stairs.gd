extends Level
## 第五段·楼梯间：一层和二层之间。引开执事以后才进得来。
## 办公室查完往下走，直接摸回一楼的接待处（s5_10），不再把整条街走一遍。


## 现实里左边那扇大窗。
const WINDOW := Rect2(22, 48, 273, 168)

var _passed := false


func _ready() -> void:
	super()
	_passed = Game.flag("drone_window")


## 警报响过以后，主角在现实里走到窗边：一架无人机贴着窗外飞过，红光扫到窗上被屏障挡了一下，没发现人。
func _process(_delta: float) -> void:
	if _passed or hero == null or not Game.flag("alarm") or Game.world != Game.REAL or hero.position.x > 430.0:
		return
	_passed = true
	Game.set_flag("drone_window")
	var sky := DroneSky.in_window(self, WINDOW)
	sky.size = 4.0
	sky.beam_alpha = 0.6
	sky.beam_end_y = WINDOW.size.y
	sky.pass_by(Vector2(-30, 46), Vector2(WINDOW.size.x + 40.0, 62), 3.8)
	Game.sfx("whoosh", -3.0)
	await get_tree().create_timer(1.6).timeout
	if Game.world == Game.REAL:
		sky.shield_flash()
	await get_tree().create_timer(3.0).timeout
	sky.get_parent().queue_free()


func world_switched() -> void:
	# 窗外的东西只在现实里看得见。
	for c in get_children():
		if c is Control:
			c.visible = Game.world == Game.REAL


func interact(e: Entity) -> void:
	match e.id:
		"up":
			go("corridor2:left", false)
		"down":
			if Game.seen("s5_09") and not Game.seen("s5_10"):
				go("reception:inner", false)
			else:
				go("street:stairs", false)
