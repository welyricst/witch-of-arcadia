class_name Backlog
extends Control
## 剧情回顾：把这一局说过的话从旧到新列出来，可以往回翻。
## 另外管“哪些话读过”（快进默认只快进读过的）。已读记录不跟着存档走，所有存档共用一份。

const MAX := 300
const ACCENT := Color(0.96, 0.76, 0.28)
const NAME_W := 96.0
const TEXT_W := 520.0
const COLORS := {
	"say": Color(0.94, 0.94, 0.96),
	"comm": Color(0.94, 0.94, 0.96),
	"mono": Color(0.72, 0.8, 0.9),
	"narr": Color(0.93, 0.88, 0.76),
}
## 自检脚本在跑的时候用另一份，不碰玩家自己的记录。
static var READ_PATH := "user://test_read.json" if OS.get_environment("DRIVE_SCRIPT") != "" else "user://read.json"

## 这一局说过的话：[{name, text, kind}]。
static var entries: Array[Dictionary] = []
## 读过的台词编号。
static var read := {}
static var _dirty := false

var _scroll: ScrollContainer
var _col: VBoxContainer
var _empty: Label


# ---------------------------------------------------------------- 记录

## 记一句。text 是已经翻译好的正文（里面的 [停]、口误记号在这里去掉）。
static func add(speaker: String, text: String, kind: String) -> void:
	text = text.replace(DialogueBox.PAUSE_TAG, "")
	# 口误 {我>她}：回顾里只留改口以后的字
	var slip := RegEx.create_from_string("\\{[^>{}]+>([^>{}]+)\\}")
	text = slip.sub(text, "$1", true).strip_edges()
	if text == "":
		return
	entries.append({"name": speaker, "text": text, "kind": kind})
	if entries.size() > MAX:
		entries.pop_front()


static func clear() -> void:
	entries.clear()


static func is_read(id: String) -> bool:
	return read.has(id)


static func mark_read(id: String) -> void:
	if not read.has(id):
		read[id] = 1
		_dirty = true


static func load_read() -> void:
	read.clear()
	_dirty = false
	if FileAccess.file_exists(READ_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(READ_PATH))
		if d is Array:
			for id: Variant in d:
				read[String(id)] = 1


## 有新读过的才写文件（一段对话结束时调）。
static func save_read() -> void:
	if not _dirty:
		return
	var f := FileAccess.open(READ_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(read.keys()))
		_dirty = false


## 自检用：现在记了多少句、读过多少句。
func count() -> int:
	return entries.size()


func read_count() -> int:
	return read.size()


static func wipe_test() -> void:
	if FileAccess.file_exists("user://test_read.json"):
		DirAccess.remove_absolute("user://test_read.json")


# ---------------------------------------------------------------- 界面

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Main.VIEW
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.035, 0.88)
	dim.size = Main.VIEW
	add_child(dim)

	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", UiSkin.box("ui_backlog_panel_9patch"))
	panel.position = Vector2(36, 8)
	panel.size = Vector2(Main.VIEW.x - 72, Main.VIEW.y - 16)
	add_child(panel)

	var book := TextureRect.new()
	book.texture = Art.tex("ui/ui_btn_log.png")
	book.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	book.modulate = ACCENT
	book.position = Vector2(60, 24)
	add_child(book)
	var head := Label.new()
	head.text = tr(&"ui.log_title")
	head.add_theme_color_override(&"font_color", ACCENT)
	head.position = Vector2(78, 22)
	add_child(head)
	var line := TextureRect.new()
	line.texture = Art.tex("ui/ui_backlog_header_bar.png")
	line.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.position = Vector2(146, 20)
	add_child(line)

	var back := DialogueBox.make_button("back", tr(&"ui.back"))
	back.pressed.connect(close)
	add_child(back)
	back.reset_size()
	back.position = Vector2(Main.VIEW.x - 60 - back.size.x, 18)

	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(60, 52)
	_scroll.size = Vector2(Main.VIEW.x - 120, Main.VIEW.y - 52 - 44)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override(&"separation", 10)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_col)
	UiSkin.scroll_bar(_scroll.get_v_scroll_bar())

	_empty = Label.new()
	_empty.text = tr(&"ui.log_empty")
	_empty.add_theme_color_override(&"font_color", Color(0.6, 0.62, 0.68))
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.position = Vector2(0, 200)
	_empty.size = Vector2(Main.VIEW.x, 20)
	add_child(_empty)

	var note := Label.new()
	note.text = tr(&"ui.log_hint")
	note.add_theme_color_override(&"font_color", Color(0.6, 0.62, 0.68))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.position = Vector2(0, Main.VIEW.y - 30)
	note.size = Vector2(Main.VIEW.x, 20)
	add_child(note)


func open() -> void:
	for c in _col.get_children():
		c.queue_free()
	for e in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 16)
		var who := Label.new()
		who.text = e["name"]
		who.custom_minimum_size = Vector2(NAME_W, 0)
		who.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		who.add_theme_color_override(&"font_color", ACCENT)
		row.add_child(who)
		var text := Label.new()
		text.text = e["text"]
		text.autowrap_mode = Main.wrap_mode()
		text.custom_minimum_size = Vector2(TEXT_W, 0)
		text.add_theme_constant_override(&"line_spacing", 5)
		text.add_theme_color_override(&"font_color", COLORS.get(e["kind"], COLORS["say"]))
		row.add_child(text)
		_col.add_child(row)
	_empty.visible = entries.is_empty()
	visible = true
	Game.sfx("open", -10.0)
	_to_end()


## 等排好版再滚到最底下（最新的一句）。
func _to_end() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func close() -> void:
	visible = false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var mb := event as InputEventMouseButton
	if mb:
		if not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			# 右键：回到对话。（翻到底再往下滚不关：一打开就在最底下，一滚就关掉了。）
			get_viewport().set_input_as_handled()
			close()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			get_viewport().set_input_as_handled()
			_scroll.scroll_vertical -= 36
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			get_viewport().set_input_as_handled()
			_scroll.scroll_vertical += 36
		return
	if event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if Menu.is_esc(event):
		close()
	elif event.is_action_pressed(&"move_up", true) or event.is_action_pressed(&"ui_up", true):
		_scroll.scroll_vertical -= 36
	elif event.is_action_pressed(&"move_down", true) or event.is_action_pressed(&"ui_down", true):
		_scroll.scroll_vertical += 36
	elif Menu.is_key(event, [KEY_PAGEUP]):
		_scroll.scroll_vertical -= int(_scroll.size.y) - 40
	elif Menu.is_key(event, [KEY_PAGEDOWN]):
		_scroll.scroll_vertical += int(_scroll.size.y) - 40
