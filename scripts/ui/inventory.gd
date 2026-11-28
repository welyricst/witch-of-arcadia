class_name Inventory
extends Control
## 图鉴：两页，收集图鉴和人物图鉴，页签并排在左上角，Tab（或者点页签）在两页之间切，Esc 关闭。
## 左边一格一格的图标，右边是选中那件（那个人）的名字和说明文字。
## 两种用法：平时按 Tab 打开翻看；法庭上出示时用 choose() 选一件收集物或者一个人。

signal _chosen(item: String)

const COLS := 5
## 一格 48×48（美术的槽位图），图标在里面缩进 8 像素。
const SLOT := 48.0
const GAP := 4.0
const ACCENT := Color(0.96, 0.76, 0.28)

var _panel: Panel
var _grid: Control
var _icon: TextureRect
var _name: Label
var _desc: RichTextLabel
var _foot: Label
var _divider: TextureRect
var _empty: Label
var _sel := 0
## 0 = 收集物，1 = 人物。
var _page := 0
var _tabs: Array[Button] = []
var _choosing := false
## 法庭上连错两次以后，正确的那件微微发亮。
var glow_item := ""
var _t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 点面板外面的空白处关闭。
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close())
	add_child(dim)

	_panel = Panel.new()
	_panel.position = Vector2(84, 26)
	_panel.size = Vector2(600, 380)
	_panel.add_theme_stylebox_override(&"panel", UiSkin.box("ui_panel_codex_9patch"))
	add_child(_panel)

	# 两个页签并排：收集图鉴 / 人物图鉴。当前那页是金色，另一页是灰的，可以点。
	for i in 2:
		var tab := Button.new()
		tab.focus_mode = Control.FOCUS_NONE
		tab.text = tr(&"ui.inventory") if i == 0 else tr(&"ui.people")
		tab.icon = Art.tex("ui/ui_codex_icon_%s.png" % ("evidence" if i == 0 else "people"))
		tab.add_theme_constant_override(&"h_separation", 4)
		tab.add_theme_font_size_override(&"font_size", 12)
		tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tab.position = Vector2(20 + i * 104, 10)
		tab.size = Vector2(100, 28)
		tab.pressed.connect(_set_page.bind(i))
		_panel.add_child(tab)
		_tabs.append(tab)

	var x := Button.new()
	x.text = "×"
	x.flat = true
	x.focus_mode = Control.FOCUS_NONE
	x.add_theme_font_size_override(&"font_size", 12)
	x.add_theme_color_override(&"font_color", ACCENT)
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.position = Vector2(560, 10)
	x.size = Vector2(28, 28)
	x.pressed.connect(close)
	_panel.add_child(x)

	_grid = Control.new()
	_grid.position = Vector2(20, 44)
	_grid.size = Vector2(COLS * (SLOT + GAP), 3 * (SLOT + GAP))
	_grid.draw.connect(_draw_grid)
	_grid.gui_input.connect(_grid_input)
	_panel.add_child(_grid)

	_icon = TextureRect.new()
	_icon.position = Vector2(300, 44)
	_icon.size = Vector2(56, 56)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_icon)

	_name = Label.new()
	_name.position = Vector2(366, 50)
	_name.size = Vector2(220, 44)
	_name.autowrap_mode = Main.wrap_mode()
	_name.add_theme_font_size_override(&"font_size", 12)
	_name.add_theme_color_override(&"font_color", UiSkin.color(Game.MIND, "text"))
	_panel.add_child(_name)
	# 名字和说明之间的一条分隔线
	_divider = TextureRect.new()
	_divider.texture = Art.tex("ui/ui_codex_divider.png")
	_divider.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider.position = Vector2(366, 88)
	_panel.add_child(_divider)

	_desc = RichTextLabel.new()
	_desc.position = Vector2(300, 108)
	_desc.size = Vector2(284, 236)
	_desc.add_theme_font_size_override(&"normal_font_size", 12)
	_desc.add_theme_color_override(&"default_color", Color(0.82, 0.83, 0.87))
	_desc.add_theme_constant_override(&"line_separation", 3)
	_panel.add_child(_desc)
	UiSkin.scroll_bar(_desc.get_v_scroll_bar())

	_foot = Label.new()
	_foot.position = Vector2(20, 350)
	_foot.size = Vector2(560, 20)
	_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_foot.add_theme_font_size_override(&"font_size", 12)
	_foot.add_theme_color_override(&"font_color", ACCENT)
	_panel.add_child(_foot)

	_empty = Label.new()
	_empty.text = tr(&"ui.inventory_empty")
	_empty.position = Vector2(20, 120)
	_empty.size = Vector2(560, 24)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override(&"font_color", Color(0.6, 0.62, 0.68))
	_panel.add_child(_empty)


## 现在这一页列的是哪些编号：第 0 页收集物，第 1 页认识的人。
func _set_page(p: int) -> void:
	if p == _page:
		return
	_page = p
	_sel = 0
	_refresh()
	Game.sfx("move", -12.0)


func _ids() -> Array[String]:
	return Game.items if _page == 0 else Game.people()


## 平时翻看。
func open() -> void:
	_choosing = false
	_show()


## 出示：等玩家选一件收集物、或者在人物页里选一个人，返回编号；取消返回 ""。
func choose() -> String:
	_choosing = true
	_show()
	var item: String = await _chosen
	return item


func _show() -> void:
	_page = 0
	_sel = clampi(_sel, 0, maxi(_ids().size() - 1, 0))
	visible = true
	_t = 0.0
	_refresh()
	Game.sfx("open", -8.0)


func close() -> void:
	visible = false
	if _choosing:
		_choosing = false
		_chosen.emit("")


func _refresh() -> void:
	var ids := _ids()
	_sel = clampi(_sel, 0, maxi(ids.size() - 1, 0))
	var has := not ids.is_empty()
	for i in _tabs.size():
		var col := UiSkin.color(Game.MIND, "bright") if i == _page else UiSkin.color(Game.MIND, "hint")
		for n: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color",
				&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color", &"icon_focus_color"]:
			_tabs[i].add_theme_color_override(n, col)
		var tab_sb := UiSkin.box("ui_codex_tab_%s_9patch" % ("active" if i == _page else "inactive"), [10, 5, 10, 5])
		for n: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
			_tabs[i].add_theme_stylebox_override(n, tab_sb)
	_empty.text = tr(&"ui.inventory_empty") if _page == 0 else tr(&"ui.people_empty")
	_empty.visible = not has
	_icon.visible = has and (_page == 0 or Art.head(ids[_sel]) != null)
	_name.visible = has
	_divider.visible = has
	_desc.visible = has
	# Tab 在两页之间切；Esc 关闭。
	var foot := "Tab  " + (tr(&"ui.people") if _page == 0 else tr(&"ui.inventory")) + "      Esc  " + tr(&"ui.close")
	if has:
		var id := ids[_sel]
		var locked := false
		if _page == 0:
			locked = Game.is_item_locked(id)
			_icon.texture = Art.icon(id, locked)
			_name.text = tr(Game.item_defs[id]["name"])
			_desc.text = tr(Game.item_defs[id]["desc"]) + ("\n" + tr(&"ui.locked") if locked else "")
		else:
			_icon.texture = Art.head(id)
			_name.text = tr(Game.person_defs[id]["name"])
			# 简介还没写的（翻译表里是空的，tr 会把编号原样吐回来）：空着
			var dk: String = Game.person_defs[id]["desc"]
			var body := "" if tr(dk) == dk else tr(dk)
			# 动态更新：剧情播过那一句以后，多出来的一段接在下面
			for u: Dictionary in Game.person_defs[id].get("updates", []):
				if Game.seen(u["after"]) and tr(u["key"]) != u["key"]:
					body += ("\n\n" if body != "" else "") + tr(u["key"])
			_desc.text = body
		if _choosing and not locked:
			# 人物页上叫“指认此人”（试玩反馈 11/28：出示一个人听着奇怪）
			foot = "E  " + tr(&"ui.present_to" if _page == 0 else &"ui.identify") + "      " + foot
	_foot.text = foot
	_grid.queue_redraw()


func _draw_grid() -> void:
	var ids := _ids()
	for i in ids.size():
		var r := _slot_rect(i)
		var id := ids[i]
		_grid.draw_texture_rect(Art.tex("ui/ui_codex_slot_48.png"), r, false)
		if _page == 1:
			# 人物：小人的头像；没有小人的（塞缪尔）画名字的第一个字
			var head := Art.head(id)
			if head:
				_grid.draw_texture_rect(head, r.grow(-4), false)
			else:
				var f := get_theme_default_font()
				var ch: String = tr(Game.person_defs[id]["name"]).substr(0, 1)
				_grid.draw_string(f, r.position + Vector2(12, 35), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.86, 0.72))
		else:
			var locked := Game.is_item_locked(id)
			var t := Art.icon(id, locked)
			if t:
				_grid.draw_texture_rect(t, r.grow(-8), false)
			else:
				# 没有图标的先画一张纸
				var paper := r.grow(-11)
				_grid.draw_rect(paper, Color(0.85, 0.82, 0.72, 0.35 if locked else 0.9))
				for k in 3:
					_grid.draw_line(paper.position + Vector2(4, 6 + k * 6), paper.position + Vector2(paper.size.x - 4, 6 + k * 6),
							Color(0.3, 0.3, 0.35, 0.8), 1.0)
		if id == glow_item:
			var a := 0.45 + sin(_t * 3.0) * 0.25
			_grid.draw_rect(r.grow(1), Color(1.0, 0.95, 0.7, a), false, 2.0)
		if i == _sel:
			# 选中框：两帧，每帧 0.36 秒
			_grid.draw_texture_rect(UiSkin.frame("ui_codex_selected_48_sheet", int(_t / 0.36) % 2), r, false)


func _slot_rect(i: int) -> Rect2:
	return Rect2(Vector2(i % COLS, i / COLS) * (SLOT + GAP), Vector2(SLOT, SLOT))


func _grid_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _ids().size():
			if _slot_rect(i).has_point(event.position):
				if i == _sel and _choosing:
					_confirm()
				else:
					_sel = i
					_refresh()
				return


func _confirm() -> void:
	var ids := _ids()
	if not _choosing or ids.is_empty() or (_page == 0 and Game.is_item_locked(ids[_sel])):
		return
	_choosing = false
	visible = false
	_chosen.emit(ids[_sel])


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_grid.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# 鼠标交给控件自己处理；键盘和手柄在这里全部吃掉，不漏给后面的对话框和主角。
	if event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	var n := _ids().size()
	var step := 0
	if event.is_action_pressed(&"move_right", true):
		step = 1
	elif event.is_action_pressed(&"move_left", true):
		step = -1
	elif event.is_action_pressed(&"move_down", true):
		step = COLS
	elif event.is_action_pressed(&"move_up", true):
		step = -COLS
	if step != 0 and n > 0:
		var ns := _sel + step
		if ns >= 0 and ns < n:
			_sel = ns
			_refresh()
			Game.sfx("move", -12.0)
	elif event.is_action_pressed(&"inventory"):
		# Tab：换一页
		_set_page(1 - _page)
	elif event.is_action_pressed(&"cancel"):
		close()
	elif event.is_action_pressed(&"advance"):
		_confirm()
