extends Level
## 第三、四段·地下室走廊（只有现实）：从一层的防火门顺着左边的楼梯下来。
## 中间是库房的门，没电的时候里面一片黑，进不去；往右走到头是电力室。
## 从库房出来以后向会长汇报（s4_14–15）。


func enter(spawn: String) -> void:
	if spawn == "door" and Game.has_item("item_05") and not Game.seen("s4_14"):
		await Story.play("s4_14")
		Game.segment = 5


func interact(e: Entity) -> void:
	if e.id == "door":
		# 电闸没推上去，库房里一片黑。
		if not Game.flag("power_on"):
			await Story.play("x_missing_look")
			return
		# 第三段全部查完才进库房：库房里的笔记、虚影都要先认识这些人才看得懂（试玩反馈 11/28，有人先下来了谁都不认识）。
		if not Guide.seg3_done():
			await Story.play("x_missing_look")
			return
		go("lab:door")
