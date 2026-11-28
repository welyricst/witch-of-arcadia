extends Level
## 第三段·一层走廊（现实）↔ 街道（阿卡迪亚）。三屏宽，是老校舍一层的主干。
## 从左到右：静心室的门、去广场的大拱门、米娅的茶桌、楼梯（执事守着）、结界 / 防火门、雾墙 / 外墙。
## 背景有几套状态：现实的灯关着 / 开着，阿卡迪亚的阴天 / 晴天，防火门关着 / 开着。

## 米娅和艾琳在现实里的那一段（s3_36–41）。从 s3_37 起玩家可以切换世界，一切换对话就中止。
const SISTERS := ["s3_36", "s3_37", "s3_38", "s3_39", "s3_40", "s3_41"]

## 艾琳站在米娅身后多远。
const EILEEN_GAP := 66.0
## 主角离米娅多近（现实里）才开始姐妹那一段：差不多是她们进了画面。
const SEE_SISTERS := 230.0
## 想到要引开执事（s5_02）以后，在这里转了这么久还没去拉警报：主角头顶冒一句碎碎念（试玩反馈 11/28，有人在这里卡关）。之后每隔 ALARM_HINT_AGAIN 秒再冒一次。
const ALARM_HINT_AFTER := 40.0
const ALARM_HINT_AGAIN := 50.0
var _alarm_wait := 0.0
var _seeing := false

var _real_bg := ""
var _mind_bg := ""


func _ready() -> void:
	super()
	_real_bg = bg_real
	_mind_bg = bg_mind
	_refresh()


## 按剧情进度换背景、开关人物。
func _refresh() -> void:
	var open := "_open" if Game.flag("firedoor_open") else ""
	var real := ("corridor_lit" if Game.flag("power_on") else "corridor_dark") + open
	# 第一次看过现实以后天就阴了，推上电闸才放晴。
	var cloudy := Game.seen("s3_17") and not Game.flag("power_on")
	var mind := ("street_cloudy" if cloudy else "street_sunny") + open
	if real != _real_bg:
		_real_bg = real
		set_bg(Game.REAL, real)
	if mind != _mind_bg:
		_mind_bg = mind
		set_bg(Game.MIND, mind)

	# 在阿卡迪亚看过米娅喝茶（s3_34）以后，回到现实艾琳已经站在米娅身后了，之后一直守在那里。（她只在现实里看得见。）
	var eileen := entity("eileen")
	var here := Game.seen("s3_34")
	if here:
		eileen.position.x = entity("mia").position.x - EILEEN_GAP
		eileen.face(1)
	eileen.enabled = here
	# 那段话没说完：和她或者和米娅交互都是接着说；说完以后和她交互，她还是那一句。
	eileen.talk_real = here
	eileen.prompt = "ui.talk"
	# 楼梯口的两个执事：两个世界都守着，警报响了才跑开。
	for id: String in ["deacon_a", "deacon_b"]:
		entity(id).enabled = not Game.flag("deacons_gone")
	# 火警按钮：在电力室门右边的墙上（美术 11/28 补充包挪到这里）。阿卡迪亚同一个位置挂着古铜警钟，只是摆设、不能按。
	# 按过以后两边都换成响起的样子。
	var alarm := entity("alarm")
	# 想到要引开执事（s5_02）以后才用得上。
	alarm.talk_real = Game.seen("s5_02") and not Game.flag("alarm")
	# 楼梯：前面的事（第三段、地下室）都查完了才去管楼上。
	var upstairs := Game.flag("deacons_gone") or (Game.seen("s4_15") and Guide.seg3_done())
	# “两名黑袍执事”（s5_01）只在阿卡迪亚里看：现实里他们只是穿制服的学生，执事跑开之前现实里楼梯口不出交互点（策划 11/28）。
	entity("stairs").talk_real = Game.flag("deacons_gone")
	entity("stairs").talk_mind = upstairs
	if Game.flag("alarm") and alarm.art != "alarm_real_on":
		alarm.set_art("alarm_real_on", "alarm_mind_on")
	# 结界：阿卡迪亚里解开以后就没东西可查了；现实里的防火门一直能用。
	entity("barrier").talk_mind = not Game.flag("firedoor_open")
	# 先在阿卡迪亚见过结界，才知道回现实来看这扇防火门。
	entity("barrier").talk_real = Game.seen("s3_22") or Game.flag("firedoor_open")
	# 雾墙：阿卡迪亚里查一次；现实里要先在阿卡迪亚查过才有话说。
	entity("fog").talk_mind = not Game.seen("s3_42")
	entity("fog").talk_real = Game.seen("s3_42") and not Game.seen("s3_43")
	# 米娅那段最后一句会想起后门外的艾琳：先见过艾琳才能看。
	# 说完以后还能再搭话：阿卡迪亚里她重复自己那一句（s3_32），现实里和找艾琳一样（s3_39）。
	entity("mia").talk_mind = Game.seen("s3_30")
	entity("mia").talk_real = Game.seen("s3_35") and Game.seen("s3_30")


func enter(spawn: String) -> void:
	if spawn == "quiet" and not Game.seen("s2_07"):
		# 推门出来，自己往前走两步，先看一眼大景再说话。
		hero.frozen = true
		await hero.walk_to(190.0)
		await get_tree().create_timer(1.2).timeout
		hero.frozen = false
		await Story.play("s2_07")
	await _check()


func world_switched() -> void:
	await _check()


## 进场景、切换完世界都查一遍，该说的话不漏。
func _check() -> void:
	if Game.world == Game.REAL:
		if not Game.seen("s3_17"):
			await get_tree().create_timer(1.0).timeout
			await Story.play("s3_17")
			_refresh()
		# 在阿卡迪亚看过米娅喝茶以后，第一次回到现实的走廊：她对着白墙。
		await _see_sisters()
		await _think_about_guards()
	else:
		# 现实里拉响了警报：切回来，执事喊着“天灾警报”跑下楼。
		if Game.flag("alarm") and not Game.flag("deacons_gone"):
			await _deacons_leave()
		if Game.seen("s3_17") and not Game.flag("power_on") and not Game.seen("s3_19"):
			await Story.play("s3_19")
		if Game.flag("firedoor_open") and not Game.seen("s3_24"):
			await Story.play("s3_24")
		if Game.flag("power_on") and not Game.seen("s3_21"):
			await Story.play("s3_21")


## 在阿卡迪亚看过米娅喝茶以后，第一次在现实里看见她：她对着白墙（s3_35），接着是姐妹那一段。
## 要走到她们附近（画面里看得见）才开始：从别的场景走回来的时候人还在门口，不能隔着半条走廊就说起来。
func _see_sisters() -> void:
	if _seeing or Game.world != Game.REAL or not Game.seen("s3_34") or Game.seen("s3_35"):
		return
	if absf(hero.position.x - entity("mia").position.x) > SEE_SISTERS:
		return
	_seeing = true
	# 文案表里 s3_35–41 是连着的一串；第一句单独播，后面六句从 s3_37 起可以被切换世界打断。
	await Story.play_ids(["s3_35"])
	_refresh()
	if Game.seen("s3_30"):
		await _sisters()
	_seeing = false


## 米娅和艾琳在现实里的那一段。艾琳不走进来也不离开：回到现实她已经站在米娅身后（见 _refresh）。
## 对话从 s3_37 起可以被切换世界打断：打断的只是对话，回到现实再和米娅交互，从头把话说一遍。
## 整段说完以后她还守在那里，再和她交互，她只是又求米娅回头看一眼（s3_39）。
func _sisters() -> void:
	if Game.seen("s3_41"):
		await Story.play_ids(["s3_39"])
		return
	# 主角刚才在阿卡迪亚是贴着米娅站的，回到现实正好和艾琳叠在一起：先往左让开两步
	var side := entity("eileen").position.x - 84.0
	if hero.position.x > side + 4.0 and hero.position.x < entity("mia").position.x + 40.0:
		hero.frozen = true
		await hero.walk_to(side)
		hero.face(1)
		hero.frozen = false
	Story.switch_from = "s3_37"
	var done := await Story.play_ids(SISTERS)
	if not done:
		for id: String in SISTERS:
			Game.set_flag("seen." + id, false)
	_refresh()


## 第五段开头：看过楼梯口的执事、前面也都查完了，当场想到要把他们引开（s5_02）。哪个世界里看的都算。
func _think_about_guards() -> void:
	if Game.seen("s5_01") and Game.seen("s4_15") and Guide.seg3_done() and not Game.seen("s5_02"):
		await Story.play("s5_02")


func _deacons_leave() -> void:
	# 警报盒在电力室门右边，离楼梯口很远：镜头先移到楼梯口看执事跑走，再移回主角（期间主角不动）
	var stairs_x := entity("stairs").position.x
	var far := absf(hero.position.x - stairs_x) > 300.0
	if far:
		hero.frozen = true
		Game.main.cam_look = stairs_x
		await get_tree().create_timer(1.1).timeout
	Game.sfx("bell_mind", -3.0)
	await Story.play("s5_03")
	var a := entity("deacon_a")
	var b := entity("deacon_b")
	a.walk_to(a.position.x - 520.0, 230.0)
	await b.walk_to(b.position.x - 560.0, 230.0)
	Game.set_flag("deacons_gone")
	_refresh()
	if far:
		Game.main.cam_look = NAN
		await get_tree().create_timer(1.2).timeout
		hero.frozen = false


func interact(e: Entity) -> void:
	match e.id:
		"door_quiet":
			go("quiet_room:arch")
			return
		"arch":
			go("corner:left", false)
			return
		"stairs":
			if Game.flag("deacons_gone"):
				go("stairs:arch", false)
				return
			await Story.play("s5_01")
			await _think_about_guards()
		"alarm":
			# 前面的事还没查完，先不惊动他们。
			if not Game.seen("s5_02"):
				await Story.play("x_missing")
			else:
				Game.set_flag("alarm")
				Game.sfx("alarm_real", -2.0)
				_refresh()
				# 警铃一响，楼梯口的执事当场就跑：不用再切到阿卡迪亚才看得到。
				hero.frozen = true
				await get_tree().create_timer(1.0).timeout
				hero.frozen = false
				await _deacons_leave()
		"eileen":
			await _sisters()
		"mia":
			if Game.world == Game.MIND:
				if Game.seen("s3_34"):
					# 还没去现实里找艾琳：主角那句“后门外那个女人”跟在后面再提醒一次（试玩反馈 11/28）
					await Story.play_ids(["s3_32"] if Game.seen("s3_35") else ["s3_32", "s3_34"])
				else:
					await Story.play("s3_31")
			else:
				await _sisters()
		"barrier":
			if Game.world == Game.MIND:
				await Story.play("s3_22")
			elif not Game.flag("firedoor_open"):
				# 广场还没去（帕特、叙事者都没见过）先不放下地下室：不然地下室里提到的人一个都不认识（试玩反馈 11/28）。
				if not Game.seen("s3_16"):
					await Story.play("x_missing_look")
					return
				await Story.play("s3_23")
				Game.set_flag("firedoor_open")
				Game.sfx("lock_tinker")
			else:
				go("basement:stairs")
				return
		"fog":
			await Story.play("s3_42" if Game.world == Game.MIND else "s3_43")
	_refresh()


func _process(delta: float) -> void:
	if hero == null or not hero.controllable():
		return
	_alarm_hint(delta)
	# 现实里走到米娅附近：姐妹那一段。
	if Game.world == Game.REAL and Game.seen("s3_34") and not Game.seen("s3_35"):
		_see_sisters()
		return
	# 驻留者：主角第一次走近时主动打招呼。
	if Game.seen("s3_01") or Game.world != Game.MIND:
		return
	var r := entity("resident")
	if absf(hero.position.x - r.position.x) < 90.0:
		r.face(int(signf(hero.position.x - r.position.x)))
		Story.play("s3_01")


## 卡在“怎么引开执事”时的碎碎念。台词是翻译表里的 ui.alarm_hint（策划写）；还空着就不冒。
func _alarm_hint(delta: float) -> void:
	if not Game.seen("s5_02") or Game.flag("alarm"):
		_alarm_wait = 0.0
		return
	_alarm_wait += delta
	if _alarm_wait < ALARM_HINT_AFTER:
		return
	_alarm_wait = ALARM_HINT_AFTER - ALARM_HINT_AGAIN
	var line := tr(&"ui.alarm_hint")
	if line != "" and line != "ui.alarm_hint":
		Game.main.bubble(hero, line, 3.6)
