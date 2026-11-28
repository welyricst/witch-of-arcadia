extends Level
## 第六段·旧图书馆侧廊：耳机断了，表停了（s6_01–03）；其实整栋楼已经被拖进了阿卡迪亚（s6_04）。
## 进来的时候看到的是现实的样子，s6_03 之后才变成阿卡迪亚的样子。


func _ready() -> void:
	Game.switch_disabled = true
	if Game.seen("s6_04"):
		Game.set_world(Game.MIND)
	super()


func enter(_spawn: String) -> void:
	# 一进旧图书馆，右上角的怀表就失灵乱跳，到广播室切换一次才恢复（策划 11/27）
	if not Game.flag("watch.glitch_over"):
		Game.set_flag("watch.glitch")
	if Game.seen("s6_04"):
		return
	hero.frozen = true
	await hero.walk_to(230.0)
	await Story.play_ids(["s6_01", "s6_02", "s6_03"])
	# 眼前的东西变了一下：没有切换的那一套过程，只是一晃。
	Game.sfx("glitch", -6.0)
	Game.main.flash(Color(1.0, 0.95, 0.85), 0.5, 0.7)
	Game.set_world(Game.MIND)
	apply_world(Game.MIND)
	await get_tree().create_timer(0.7).timeout
	await Story.play_ids(["s6_04"])
	hero.frozen = false
