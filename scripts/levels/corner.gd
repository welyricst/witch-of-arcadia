extends Level
## 第三段·转角：街道和广场之间。外联组学生蜷在街角（s3_51）。


func _ready() -> void:
	super()


func enter(_spawn: String) -> void:
	await _check()


func world_switched() -> void:
	await _check()


func _check() -> void:
	if Game.world == Game.REAL and not Game.seen("s3_17"):
		await get_tree().create_timer(1.0).timeout
		await Story.play("s3_17")


func interact(e: Entity) -> void:
	if e.id == "outreach":
		# 只有一句，说完再搭话还是这一句。
		await Story.play("s3_51")
