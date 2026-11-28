class_name Save
extends RefCounted
## 存档。0 号是自动存档（每次换场景存一次），1~3 号是玩家自己存的。
## 存的东西：剧情进度（Game 里的 flag、收集物、当前世界……）、在哪个场景、从哪个出生点进来的、主角站在哪。
## 文件在 user://save_N.json（Windows 上是 %APPDATA%/Godot/app_userdata/项目名/）。

const SLOTS := 3


static func path(slot: int) -> String:
	# 自检脚本在跑的时候用另一套文件，不碰玩家自己的存档
	if OS.get_environment("DRIVE_SCRIPT") != "":
		return "user://test_save_%d.json" % slot
	return "user://save_%d.json" % slot


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(path(slot))


static func write(slot: int) -> bool:
	var main := Game.main
	if main == null or main.level == null:
		return false
	var d := Game.to_dict()
	d["level"] = main.level_path
	d["spawn"] = main.level_spawn
	d["x"] = main.hero.position.x if main.hero else 0.0
	d["place"] = "place." + main.level_path.get_file().get_basename()
	d["time"] = Time.get_datetime_string_from_system(false, true)
	var f := FileAccess.open(path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	return true


static func read(slot: int) -> Dictionary:
	if not exists(slot):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(slot)))
	return parsed if parsed is Dictionary and parsed.has("level") else {}


## 存档列表里显示的一行：在哪、什么时候存的。空档返回 ""。
static func label(slot: int) -> String:
	var d := read(slot)
	if d.is_empty():
		return ""
	var place: String = d.get("place", "")
	if d.get("world", "real") == "mind" and TranslationServer.translate(place + ".mind") != place + ".mind":
		place += ".mind"
	return "%s　%s" % [Main.place_title(place), d.get("time", "")]


## 自检开始前把上一次自检留下的测试存档清掉。
static func wipe_test() -> void:
	Backlog.wipe_test()
	for slot in SLOTS + 1:
		if FileAccess.file_exists("user://test_save_%d.json" % slot):
			DirAccess.remove_absolute("user://test_save_%d.json" % slot)
