extends Level
## 第一段·老校舍接待处：托马斯（s1_13–18）。再谈一次拿到登记簿，里门才能进。
## 第五段从二楼撤下来经过这里：托马斯不见了（s5_10）。


func _ready() -> void:
	super()
	# 托马斯坐在桌子后面：脚的位置往墙那边收。
	entity("thomas").position.y = wall_y() - 26.0
	_refresh()


func _refresh() -> void:
	# 第五段从二楼撤下来：托马斯不见了，里门也不用再进。
	entity("thomas").enabled = not Game.seen("s5_09")
	entity("inner_door").enabled = Game.seen("s1_18") and not Game.seen("s5_09")


func enter(_spawn: String) -> void:
	if not Game.seen("s1_13"):
		await Story.play("s1_13")
	if Game.seen("s5_09") and not Game.seen("s5_10"):
		await get_tree().create_timer(0.6).timeout
		await Story.play("s5_10")


func interact(e: Entity) -> void:
	if e.id == "thomas":
		if Game.seen("s1_18"):
			# 都说完了：再搭话，他重复“登记簿上留个名，进去瞧瞧”那句，告诉玩家往里走（试玩反馈 11/28）。
			await Story.play_ids(["s1_14"])
		else:
			await Story.play("s1_14" if not Game.seen("s1_17") else "s1_18")
		_refresh()
	else:
		super(e)
