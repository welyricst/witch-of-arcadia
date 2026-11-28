extends Level
## 第五段·二层走廊（现实）↔ 行政区长廊（阿卡迪亚）。两屏宽。
## 中间的双开门是办公室；最右边是通三楼的楼梯口，现实里是上了新铜锁的铁栅门，门后关着人（s3_52）。
## 从办公室出来时，听到走廊外巡逻执事的话（s5_09）。


func _ready() -> void:
	super()
	# 警报拉响以后，阿卡迪亚的长廊是“警报触发”的样子。
	if Game.flag("alarm"):
		set_bg(Game.MIND, "corridor2_mind_alarm")
	# 铁栅门后面被关着的人：站在通三楼的楼梯口，一动不动，压得很暗。栅门单独盖在他们前面。
	for e in entities():
		if e.id.begins_with("captive_"):
			e.position.y = wall_y() - 14.0
			e.modulate = Color(0.34, 0.37, 0.44)
			e.z_index = -3
			for c in e.get_children():
				if c is Polygon2D:
					c.visible = false
	entity("bars").z_index = -2
	_refresh()


func _refresh() -> void:
	# 铁栅门看过以后还能再看。
	pass


func enter(spawn: String) -> void:
	if spawn == "office" and Game.seen("s5_08") and not Game.seen("s5_09"):
		await Story.play("s5_09")


func interact(e: Entity) -> void:
	match e.id:
		"office_door":
			go("office2:door")
			return
		"gate":
			await Story.play("s3_52")
	_refresh()


## 办公室查完了、但三楼的铁栅门还没看过：先别下楼（法庭上要用）。
func allow_exit(_side: String) -> bool:
	if Game.seen("s5_08") and not Game.seen("s3_52"):
		await Story.play("x_missing_look")
		return false
	return true
