extends Level
## 第三段·门厅（现实）↔ 广场（阿卡迪亚）。两屏宽。
## 教授半身像、帕特、叙事者、诺亚；现实里右边的门通老校舍后门外。


## 会长那句“切回现实看看”已经排上了（等 1.5 秒才播，这中间再调查别的东西不能再排一次）。
var _hint_queued := false


func _ready() -> void:
	super()
	_refresh()


func _refresh() -> void:
	# 说完以后还能再搭话：只重复他自己的最后一句（见 interact）。
	# 现实里的帕特：看过一次现实以后才知道去看他。
	entity("pat").talk_real = Game.seen("s3_17")
	entity("door_back").enabled = Game.seen("s3_17")


func enter(_spawn: String) -> void:
	await _check()


func world_switched() -> void:
	await _check()


func _check() -> void:
	if Game.world == Game.REAL and not Game.seen("s3_17"):
		await get_tree().create_timer(1.0).timeout
		await Story.play("s3_17")
		_refresh()


func interact(e: Entity) -> void:
	match e.id:
		"bust":
			await Story.play("s3_02")
		"pat":
			if Game.world == Game.MIND:
				if Game.seen("s3_10"):
					await Story.play_ids(["s3_10n1"])
				else:
					await Story.play("s3_03")
					Story.play("s3_11")
			else:
				await Story.play("s3_18")
		"narrator":
			if Game.seen("s3_15"):
				await Story.play_ids(["s3_14"])
			else:
				await Story.play("s3_12")
		"noah":
			if Game.seen("s3_50"):
				# 再搭话放带线索的那句（路线想不起来了），不放最后的感慨（试玩反馈 11/28）
				await Story.play_ids(["s3_48"])
			else:
				await Story.play("s3_44")
				await Story.play("s3_45")
		"door_back":
			go("backdoor:door")
			return
	_refresh()
	# 帕特和叙事者都聊过：会长提示切回现实看看。
	if Game.seen("s3_10") and Game.seen("s3_15") and not Game.seen("s3_16") and not _hint_queued:
		_hint_queued = true
		await get_tree().create_timer(1.5).timeout
		Story.play("s3_16")
