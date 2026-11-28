extends Node
## 全局状态：当前第几段、在哪个世界、已有的收集物、剧情 flag。
## 画面、界面、换场景由 Main 做，这里只留一个指向它的引用。

signal world_changed
signal items_changed

const REAL := &"real"
const MIND := &"mind"

## 当前第几段（1~7）。
var segment := 1
## 主角现在在哪个世界。界面上任何地方都不显示它。
var world: StringName = REAL
## 已有的收集物（item_01 这样的编号），按拿到的先后。
var items: Array[String] = []
## 剧情 flag。每播过一句台词会自动记一个 "seen.编号"。
var flags := {}
## 学会切换以后才是 true（第二段仪式小屋）。
var switch_unlocked := false
## 第六段被抓以后、第七段：切换键失效。
var switch_disabled := false
## 第六段广播室：切换键“看起来能按”，按满了却锁死（不会真的切过去）。
var switch_jam := false
## 按满切换键以后不走平时那一套，改成调这个函数（广播室里三次“切不过去”各有各的结果）。空的 = 平时。
var switch_hook := Callable()
## 法庭上正在等玩家出示：这时候 Tab 归法庭管，不走平时“翻看收集物”那一套。
var demanding := false
## 正在放一段不能被打断的演出（黑屏弹字、四句口令）：收集物栏不能开。
var busy_cutscene := false
## Main 场景，启动时由它自己填。
var main: Main

## 人物图鉴：编号 → {name, desc, unlock}；认识的顺序就是表里的顺序。
var person_defs := {}
var person_order: Array[String] = []

var item_defs := {}
var item_order: Array[String] = []
var _unlocked := {}


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	assert(parsed is Array, "data/items.json 读不出来，先跑一遍 tools/更新文案.bat")
	for it: Dictionary in parsed:
		item_defs[it["id"]] = it
		item_order.append(it["id"])
	var pp: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/people.json"))
	if pp is Array:
		for p: Dictionary in pp:
			person_defs[p["id"]] = p
			person_order.append(p["id"])


## 回到一局新游戏开始时的样子。
func reset() -> void:
	segment = 1
	world = REAL
	items.clear()
	flags.clear()
	_unlocked.clear()
	switch_unlocked = false
	switch_disabled = false
	switch_jam = false
	switch_hook = Callable()
	demanding = false
	busy_cutscene = false
	Art.pt_override.clear()
	Art.pt_mind_always = false
	items_changed.emit()


## 存档：把剧情进度打包成一个字典。
func to_dict() -> Dictionary:
	return {
		"segment": segment, "world": String(world), "items": items.duplicate(), "flags": flags.duplicate(),
		"unlocked": _unlocked.duplicate(), "switch_unlocked": switch_unlocked, "switch_disabled": switch_disabled,
		"pt": Art.pt_override.duplicate(),
	}


## 读档：从字典还原剧情进度。
func from_dict(d: Dictionary) -> void:
	reset()
	segment = int(d.get("segment", 1))
	world = MIND if d.get("world", "real") == "mind" else REAL
	for it: String in d.get("items", []):
		if item_defs.has(it):
			items.append(it)
	flags = (d.get("flags", {}) as Dictionary).duplicate()
	# 读档：档里看过的章节也算到过（老版本的设置文件里没有这一项）
	for k: String in flags:
		if k.begins_with("seen.") and flags[k]:
			Menu.note_line(k.substr(5))
	_unlocked = (d.get("unlocked", {}) as Dictionary).duplicate()
	switch_unlocked = bool(d.get("switch_unlocked", false))
	switch_disabled = bool(d.get("switch_disabled", false))
	Art.pt_override = (d.get("pt", {}) as Dictionary).duplicate()
	items_changed.emit()


## 已经认识的人（解锁台词播过的）。
func people() -> Array[String]:
	var out: Array[String] = []
	for id in person_order:
		var u: String = person_defs[id].get("unlock", "")
		if u == "" or seen(u):
			out.append(id)
	return out


func flag(key: String) -> bool:
	return bool(flags.get(key, false))


func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value
	# 看过某一章的第一句：章节目录里解锁那一章（见 Menu.note_line）
	if value and key.begins_with("seen."):
		Menu.note_line(key.substr(5))


func seen(line_id: String) -> bool:
	return flag("seen." + line_id)


func has_item(id: String) -> bool:
	return items.has(id)


## 拿到一件收集物。已经有了就什么都不做。
func add_item(id: String, quiet := false) -> void:
	if items.has(id) or not item_defs.has(id):
		return
	items.append(id)
	items_changed.emit()
	if main and not quiet:
		main.toast_item(id)
		sfx("item")
		# 第一次拿到东西：提示怎么打开图鉴
		if not flag("hint.inventory"):
			set_flag("hint.inventory")
			main.hint_for("ui.inventory_hint", 6.0)


## 锁着的收集物（咒语）不能出示。
func is_item_locked(id: String) -> bool:
	return bool(item_defs.get(id, {}).get("locked", false)) and not _unlocked.has(id)


func unlock_item(id: String) -> void:
	_unlocked[id] = true
	items_changed.emit()


func set_world(w: StringName) -> void:
	if w == world:
		return
	world = w
	world_changed.emit()


## 音效接口：audio/sfx/名字.ogg（或 .wav）。文件还没有的时候不出声。
func sfx(sfx_name: String, volume_db := 0.0) -> void:
	if main:
		main.play_sfx(sfx_name, volume_db)
