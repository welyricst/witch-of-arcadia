extends Level
## 第二段·静心室：调查手册，会长教切换（s2_01–05）；第一次切换，墙上出现拱门（s2_06）；推门进街道。


func interact(e: Entity) -> void:
	match e.id:
		"desk":
			await Story.play("s2_01")
			Game.switch_unlocked = true
		"arch":
			Game.segment = 3
			go("street:quiet")


func world_switched() -> void:
	if Game.world == Game.MIND and not Game.seen("s2_06"):
		Game.sfx("arch_appear", -6.0)
		await Story.play("s2_06")
