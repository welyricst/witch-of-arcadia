extends Level
## 第一段·学生会办公室门外：开场独白（s1_01–05）。


func _ready() -> void:
	super()
	# 右边栏杆外面的天上有一架无人机，拖着红光来回扫。
	var sky := DroneSky.in_window(self, Rect2(566, 62, 202, 236))
	sky.beam_alpha = 0.5
	sky.add_drone(Vector2(120, 40), 64.0)


func keep_black(spawn: String) -> bool:
	return spawn == "start" and not Game.seen("s1_01")


func enter(spawn: String) -> void:
	if spawn != "start" or Game.seen("s1_01"):
		return
	hero.frozen = true
	# 先出日期，画面再亮起来；然后安静两秒，只看雨。
	await Game.main.date_card("card.day1")
	await Game.main.fade_in(1.2)
	await get_tree().create_timer(2.0).timeout
	await Story.play("s1_01")
	hero.frozen = false
