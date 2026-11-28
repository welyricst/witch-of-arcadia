class_name Hero
extends Node2D
## 主角：左右走，靠近人或物件按 E 交互。位置是脚底中点。

## 走路速度（游戏画面像素 / 秒）。
const SPEED := 175.0
## 按住 Ctrl 疾跑：速度乘多少。
const RUN_MULT := 1.75
## 空格跳：起跳速度和重力（跳起来大约 45 像素高）。
const JUMP_SPEED := 290.0
const GRAVITY := 950.0
## 走路时多久一步（秒）；跑起来更密。
const STEP_EVERY := 0.34
const STEP_DB := -13.0
## 离场景两头留多少。
const MARGIN := 20.0
## 和人说话时站得离对方多远。
const TALK_GAP := 50.0

var level: Level
## 过场里不让玩家动。
var frozen := false
## 现在能交互的那个人或物件。
var target: Entity

var _sprites := {}
var _world: StringName = Game.REAL
var _facing := 1
var _auto_x := NAN
var _air := 0.0
var _vy := 0.0
## 正从高处掉下来（法庭开场）：空中用站姿，不用“跳”那套。
var _drop_pose := 0
var _free_time := 0.0
var _bob := 0.0
var _step_left := 0.0
var _glow: Lamp
## 双击 A / D（或方向键）疾跑：上一次按下的方向、按下的时刻（秒）；疾跑一直保持到松开方向键（试玩反馈 11/28）。
const DOUBLE_TAP := 0.3
var _tap_dir := 0
var _tap_time := -10.0
var _dash := false
var _shadow: ActorShadow


func _ready() -> void:
	z_index = 10
	_shadow = Art.make_shadow()
	add_child(_shadow)
	for w: StringName in [Game.REAL, Game.MIND]:
		var sp := Art.make_char("hero", w)
		if sp:
			add_child(sp)
			_sprites[w] = sp


func apply_world(w: StringName, tint: Color) -> void:
	_world = w
	for k: StringName in _sprites:
		_sprites[k].visible = k == w
		_sprites[k].self_modulate = tint


## 身上的一圈淡光：场景太暗的时候才亮，保证人在哪都看得清。k = 0（不亮）~ 1（最亮）。
func set_glow(k: float, energy := 0.2) -> void:
	if _glow == null:
		_glow = Lamp.make({"x": 0, "y": -44, "r": 56, "color": [1.0, 0.94, 0.84], "power": 0.0}, 1.0, true)
		_glow.height = 70.0
		_glow.range_item_cull_mask = 3
		add_child(_glow)
	create_tween().tween_property(_glow, ^"energy", energy * clampf(k, 0.0, 1.0), 0.4)


## 地上的倒影（积水的场景）。
func set_reflect(on: bool) -> void:
	for k: StringName in _sprites:
		_sprites[k].set_reflect(on)


func controllable() -> bool:
	return not frozen and not Story.busy and Game.main.player_free()


func height() -> float:
	var sp: CharSprite = _sprites.get(_world)
	return sp.height() if sp else 90.0


func face(dir: int) -> void:
	if dir == 0:
		return
	_facing = dir
	for k: StringName in _sprites:
		_sprites[k].flip_h = dir < 0


## 从 height 这么高的地方掉下来（法庭开场）。
func drop_from(height: float) -> void:
	_air = height
	_vy = -1.0
	# 掉下来不用“跳”那套（那是往上起跳的动作，披风横甩出去，往下掉时看着像头和身子错开）。
	# “踉跄/坠落”那套也先不用（策划 11/26：让美术重做），空中就用站姿
	_drop_pose = 1


## 过场里自己走到某个位置。
func walk_to(x: float) -> void:
	_auto_x = x
	while not is_nan(_auto_x):
		await get_tree().process_frame


func _process(delta: float) -> void:
	var dir := 0.0
	if not is_nan(_auto_x):
		dir = signf(_auto_x - position.x)
		if absf(_auto_x - position.x) <= SPEED * delta:
			position.x = _auto_x
			_auto_x = NAN
			dir = 0.0
	elif controllable():
		dir = Input.get_axis(&"move_left", &"move_right")
		var tap := -1 if Input.is_action_just_pressed(&"move_left") else (1 if Input.is_action_just_pressed(&"move_right") else 0)
		if tap != 0:
			var now := Time.get_ticks_msec() / 1000.0
			_dash = tap == _tap_dir and now - _tap_time < DOUBLE_TAP
			_tap_dir = tap
			_tap_time = now
	if dir == 0.0 or not is_nan(_auto_x):
		_dash = false

	# 空格跳。对话刚结束的那一下不算（空格也是“下一句”）。
	_free_time = _free_time + delta if controllable() else 0.0
	if _free_time > 0.2 and _air <= 0.0 and Input.is_action_just_pressed(&"jump"):
		_vy = JUMP_SPEED
		Game.main.play_sfx("jump_cloth", -14.0)
	if _vy != 0.0 or _air > 0.0:
		_air += _vy * delta
		_vy -= GRAVITY * delta
		if _air <= 0.0:
			_air = 0.0
			_vy = 0.0
			_drop_pose = 0
	position.y = level.floor_y() - _air
	# 影子留在地上；跳起来的时候变小变淡。
	# 跳起来时影子留在地上，人越高影子越淡
	_shadow.position.y = -ActorShadow.FOOT.y * ActorShadow.SCALE + _air
	_shadow.modulate.a = 1.0 - clampf(_air / 120.0, 0.0, 0.6)

	var speed := SPEED
	if is_nan(_auto_x) and (Input.is_action_pressed(&"run") or _dash):
		speed *= RUN_MULT
	if dir != 0.0:
		face(int(signf(dir)))
		var nx := position.x + dir * speed * delta
		nx = clampf(nx, level.left_limit(), level.right_limit())
		for e in level.entities():
			if e.blocks(_world):
				if position.x < e.position.x:
					nx = minf(nx, e.position.x - 14.0)
				else:
					nx = maxf(nx, e.position.x + 14.0)
		position.x = nx
	_footsteps(delta, dir != 0.0 and _air <= 0.0, speed > SPEED)
	var sp: CharSprite = _sprites.get(_world)
	if sp:
		# 跳起来有专门的动作；按住 Ctrl 疾跑播“跑步”那套（11/27 美术包起走路、跑步分开了）
		var jumping := _air > 0.0 and _drop_pose == 0 and sp.has_anim("jump")
		var running := dir != 0.0 and speed > SPEED and sp.has_anim("run")
		sp.play("jump" if jumping else ("run" if running else ("walk" if dir != 0.0 else "idle")))
		sp.rate = 1.0 if running else speed / SPEED
		# 美术还没给走路动画：走的时候让小人一步一颠，不然像平移。
		if not sp.has_anim("walk"):
			_bob = _bob + delta * 13.0 if dir != 0.0 else 0.0
			sp.position.y = -absf(sin(_bob)) * 3.0 if _air <= 0.0 else 0.0
	_pick_target()


## 脚步声：按地面材质放。现实里每一步随机挑一条、音高略有高低；
## 阿卡迪亚里永远是同一条、一模一样（那边的一切都太整齐了）。地上有积水的话再垫一层水声。
func _footsteps(delta: float, walking: bool, running: bool) -> void:
	if not walking:
		_step_left = 0.12
		return
	_step_left -= delta
	if _step_left > 0.0:
		return
	_step_left = STEP_EVERY * (0.68 if running else 1.0)
	var mat := level.ground_now()
	if _world == Game.MIND:
		Game.main.play_sfx("step_%s_1" % mat, STEP_DB)
	else:
		Game.main.play_sfx("step_%s_%d" % [mat, randi_range(1, 5)], STEP_DB, randf_range(0.94, 1.06))
	if level.is_wet():
		# 积水：垫一层踩水的录音（阿卡迪亚里同样永远是同一条）
		if _world == Game.MIND:
			Game.main.play_sfx("step_water_1", STEP_DB - 2.0)
		else:
			Game.main.play_sfx("step_water_%d" % randi_range(1, 5), STEP_DB - 2.0, randf_range(0.92, 1.08))


func _pick_target() -> void:
	var best: Entity = null
	if controllable():
		var best_d := INF
		for e in level.entities():
			var d := absf(e.position.x - position.x)
			if e.can_interact(_world) and d <= e.reach and d < best_d:
				best = e
				best_d = d
	if best != target:
		if target and is_instance_valid(target):
			target.set_highlight(false)
		target = best
		if target:
			target.set_highlight(true)
	Game.main.set_prompt(target)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and target and controllable():
		get_viewport().set_input_as_handled()
		_approach(target)


## 和人说话前先站到对方旁边，不和对方叠在一起；然后面朝对方，开始交互。
func _approach(e: Entity) -> void:
	# 场景两头“前往某地”的交互点
	if e.id == "exit_left" or e.id == "exit_right":
		level.try_exit(e.id.trim_prefix("exit_"))
		return
	# 柜台、讲台后面的人也一样（原来排除了他们，主角会站进托马斯身体里，策划 11/28）
	if e.kind == "ch" and absf(e.position.x - position.x) < TALK_GAP - 4.0:
		var side := -1.0 if position.x <= e.position.x else 1.0
		var x := e.position.x + side * TALK_GAP
		if x < MARGIN or x > level.width - MARGIN:
			x = e.position.x - side * TALK_GAP
		frozen = true
		await walk_to(x)
		frozen = false
	if absf(e.position.x - position.x) > 4.0:
		face(int(signf(e.position.x - position.x)))
	level.interact(e)
