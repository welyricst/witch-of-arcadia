extends Level
## 第五段·教师办公室（现实）↔ 干部办公室（阿卡迪亚）。
## 阿卡迪亚一侧：办公桌上的计划书（s5_04）、抽屉里的清单（s5_05）。
## 现实一侧：书柜暗格里的铁皮盒和教授的最后指令（s5_06–08）——公函只有在现实里才找得到。


func _ready() -> void:
	super()
	_refresh()


func _refresh() -> void:
	# 三样东西拿走以后交互点就消失（策划 11/27：拾取的交互做完就没了）。
	for pair: Array in [["desk", "item_06"], ["drawer", "item_07"], ["cabinet", "item_08"]]:
		var left := not Game.has_item(pair[1])
		entity(pair[0]).talk_real = left
		entity(pair[0]).talk_mind = left


func interact(e: Entity) -> void:
	match e.id:
		"desk":
			await Story.play("s5_04")
		"drawer":
			await Story.play("s5_05")
		"cabinet":
			await Story.play("s5_06")
		"exit":
			# 三样东西没拿齐，不走。
			if not (Game.has_item("item_06") and Game.has_item("item_07") and Game.has_item("item_08")):
				await Story.play("x_missing_look")
				return
			go("corridor2:office")
			return
	_refresh()
