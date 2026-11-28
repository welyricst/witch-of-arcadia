extends Node
## 台词播放：读 data/story.json（由文案表生成），按编号播一段“接上句”串起来的台词。
## 哪一句在什么时候播，由各个场景的脚本决定；这里只管怎么播。

signal finished
## 一句话开始显示（场景脚本用它卡演出的时间点）。
signal line_started(id: String)

var lines := {}
var chains := {}
var court: Array = []
## 正在播正式对话（主角不能走、不能切换）。
var busy := false
## 播到这一句开始，玩家可以切换世界（一切换，对话就中止）。每次播之前由场景脚本设，播完自动清掉。
var switch_from := ""
## 现在这一句能不能切换。
var allow_switch := false

var _item_by_source := {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	assert(parsed is Dictionary, "data/story.json 读不出来，先跑一遍 tools/更新文案.bat")
	lines = parsed["lines"]
	chains = parsed["chains"]
	court = parsed["court"]
	for id: String in Game.item_defs:
		var src: String = Game.item_defs[id].get("source", "")
		if src != "":
			if not _item_by_source.has(src):
				_item_by_source[src] = []
			_item_by_source[src].append(id)


## 播以 head 开头的一段。present：对话的最后一句可以出示收集物时传进来，
## 形如 func(item_id) -> String，返回接下来要播的那一段的编号（返回 "" 表示不理会）。
## 返回 true = 播完了；false = 中途被切换世界打断了。
func play(head: String, present := Callable()) -> bool:
	if not lines.has(head):
		push_error("没有这句台词：" + head)
		return true
	var ids: Array = chains.get(head, [head])
	if not present.is_valid() and _is_repeat_look(ids):
		# 物品已经查过一遍：再交互只放开头的描述，后面的对话不重复
		var desc: Array = []
		for id: String in ids:
			if lines[id]["kind"] != "narr":
				break
			desc.append(id)
		ids = desc
	return await play_ids(ids, present)


## 这一段是“调查物品”，而且之前已经完整播过：开头是旁白描述，后面还跟着对话。
func _is_repeat_look(ids: Array) -> bool:
	if ids.size() < 2 or lines[ids[0]]["kind"] != "narr":
		return false
	if lines[ids[0]].get("trigger", {}).get("type", "") not in ["look", "other"]:
		return false
	return Game.seen(ids[-1])


## 切换世界时由 Main 调：把正在播的对话中止掉。
func abort() -> void:
	if busy:
		Game.main.dialogue.cancel()


## 文案表里被清空的句子（编号还在、字没了）：不显示，只记“看过”。
func _blank(id: String) -> bool:
	if lines[id]["kind"] not in ["say", "mono", "narr", "comm"]:
		return false
	var t := tr(id)
	return t == "" or t == id


func play_ids(ids: Array, present := Callable()) -> bool:
	if ids.any(_blank):
		for id: String in ids:
			if _blank(id):
				_after(id)
		ids = ids.filter(func(id: String) -> bool: return not _blank(id))
		if ids.is_empty():
			return true
	# 整段都是耳机里的话：走通讯条，不打断走动。
	if ids.all(func(id: String) -> bool: return lines[id]["kind"] == "comm"):
		for id: String in ids:
			Game.main.comm.push(id, lines[id])
			_after(id)
		return true

	# 上一段还没播完就又来一段：排在后面等，不然两段抢同一个对话框会卡死。
	while busy:
		await finished
	busy = true
	var box := Game.main.dialogue
	# 最后一句“正式的话”才能出示（后面跟着的按键提示不算）。
	var last_say := -1
	for i in ids.size():
		if lines[ids[i]]["kind"] in ["say", "mono", "narr", "comm"]:
			last_say = i

	for i in ids.size():
		var id: String = ids[i]
		var line: Dictionary = lines[id]
		if id == switch_from:
			allow_switch = true
			Game.main.show_hint("ui.hold_shift")
		match line["kind"]:
			"hint":
				box.close()
				Game.main.show_hint(id)
			"title":
				box.close()
				await Game.main.slam_title(id)
			"black":
				box.close()
				await Game.main.black_text(id)
			"stage":
				# 只是演出说明，不显示文字
				pass
			_:
				line_started.emit(id)
				var can_present := present.is_valid() and i == last_say
				var instant := false
				while true:
					var r: StringName = await box.say(id, line, can_present, instant)
					if r == &"abort":
						_end(box)
						return false
					if r != &"present":
						break
					var item: String = await Game.main.inventory.choose()
					instant = true
					if item == "":
						continue
					var next: String = present.call(item)
					if next == "":
						continue
					_after(id)
					return await play(next)
		_after(id)

	_end(box)
	return true


func _end(box: DialogueBox) -> void:
	if allow_switch:
		Game.main.clear_hint()
	allow_switch = false
	switch_from = ""
	box.close()
	busy = false
	finished.emit()


## 播完一句：记 flag，这一句给收集物的话就给。
func _after(id: String) -> void:
	Game.set_flag("seen." + id)
	for item: String in _item_by_source.get(id, []):
		Game.add_item(item)
