extends Level
## 第三段·老校舍后门外（只有现实）：可选的调查点，艾琳躲在屋檐下（s3_25–30）。
## 不来这里也能往下走，但没见过艾琳，米娅在现实里的后半段不会发生。


func _ready() -> void:
	super()
	var e := entity("eileen")
	# 聊完以后她跟着进了老校舍。
	e.enabled = not Game.seen("s3_30")
	e.talk_real = Game.seen("s3_25")


func enter(_spawn: String) -> void:
	if not Game.seen("s3_25"):
		var e := entity("eileen")
		e.appear(0.8)
		await Story.play("s3_25")
		e.talk_real = true


func interact(e: Entity) -> void:
	if e.id == "eileen":
		await Story.play("s3_26")
		e.talk_real = false
	else:
		super(e)
