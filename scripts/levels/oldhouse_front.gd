extends Level
## 老校舍正门外。第一段只是路过；第五段撤出来以后，会长在这里等，汇报、接白手套（s5_11–20）。


func _ready() -> void:
	super()
	entity("asta").enabled = Game.seen("s5_10") and not Game.seen("s5_20")


func interact(e: Entity) -> void:
	if e.id == "asta":
		await Story.play("s5_11")
		e.talk_real = false
		Game.segment = 6
		# 后天凌晨：直接到去旧图书馆的小路上。从这里起切换键不能用，直到广播室。
		Game.switch_disabled = true
		# 这 0.8 秒里不让动：不然跑去按门进了接待处，下面这一步就不会发生，剧情卡死
		hero.frozen = true
		await get_tree().create_timer(0.8).timeout
		Game.set_flag("card_day3_due")
		go("path_night:left", false)
	else:
		super(e)
