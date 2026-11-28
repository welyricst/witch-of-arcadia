class_name CommStrip
extends Control
## 耳机通讯条：画面左上角一个小头像加一行字，不打断走动。排队一句一句出。

const CHARS_PER_SEC := 38.0
const WIDTH := 330.0

var _queue: Array = []
var _panel: PanelContainer
var _avatar: TextureRect
## 圆头像外面的一圈边框（试玩反馈 11/28：耳机头像连个包边都没有）：外层深色、里层跟世界换银 / 金。
var _ring: Control
var _name: Label
var _text: Label
var _state := 0   # 0 空闲 1 出字 2 停留
var _shown := 0.0
var _hold := 0.0
var _voice: Array = []
var _voiced := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	# 在任务提示下面，不和它叠在一起。
	_panel.position = Vector2(12, 40)
	_panel.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	add_child(_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	_panel.add_child(row)
	_avatar = TextureRect.new()
	_avatar.custom_minimum_size = Vector2(38, 38)
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_SCALE
	_avatar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/portrait.gdshader")
	m.set_shader_parameter(&"circle", 1.0)
	_avatar.material = m
	row.add_child(_avatar)
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.size = Vector2(38, 38)
	_ring.draw.connect(func() -> void:
		var c := Vector2(19, 19)
		_ring.draw_arc(c, 20.5, 0.0, TAU, 64, Color(0.05, 0.04, 0.07), 3.0, false)
		_ring.draw_arc(c, 19.5, 0.0, TAU, 64, UiSkin.color(Game.world, "name"), 1.5, false))
	_avatar.add_child(_ring)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override(&"font_size", 12)
	col.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = Main.wrap_mode()
	_text.add_theme_font_size_override(&"font_size", 12)
	_text.custom_minimum_size = Vector2(WIDTH - 70, 0)
	col.add_child(_text)


func push(key: String, line: Dictionary) -> void:
	_queue.append([key, line])
	Backlog.add(tr(line["name"]) + Main.comm_suffix(), tr(key), "comm")


## 现在屏幕上占了左上角多宽（没显示 = 0）：别的提示（获得收集物）要让开它。
func right_edge() -> float:
	return _panel.position.x + _panel.size.x if _panel.modulate.a > 0.01 else 0.0


func is_idle() -> bool:
	return _state == 0 and _queue.is_empty()


## 把还没出的都扔掉（换场景、进正式对话时）。
func clear() -> void:
	_queue.clear()
	_state = 0
	_panel.modulate.a = 0.0


func _process(delta: float) -> void:
	match _state:
		0:
			if _queue.is_empty():
				_panel.modulate.a = move_toward(_panel.modulate.a, 0.0, delta * 4.0)
			elif not Story.busy:
				_start(_queue.pop_front())
		1:
			_panel.modulate.a = move_toward(_panel.modulate.a, 1.0, delta * 6.0)
			_shown += delta * CHARS_PER_SEC * (DialogueBox.EN_SPEED if Main.english() else 1.0)
			_text.visible_characters = int(_shown)
			var n := mini(_text.visible_characters, _text.text.length())
			while _voiced < n:
				if _voiced % (DialogueBox.EN_VOICE_EVERY if Main.english() else 2) == 0 and not _voice.is_empty() and not DialogueBox.SILENT.contains(_text.text[_voiced]):
					Game.sfx(_voice[(_voiced / 2) % _voice.size()], -12.0)
				_voiced += 1
			if _text.visible_characters >= _text.get_total_character_count():
				_text.visible_ratio = 1.0
				_state = 2
				_hold = 1.6 + _text.text.length() * 0.07
		2:
			_hold -= delta
			if _hold <= 0.0:
				_state = 0


func _start(item: Array) -> void:
	var line: Dictionary = item[1]
	# 样式和对话框是同一套，跟着主角实际所在的世界换。
	_panel.add_theme_stylebox_override(&"panel", UiSkin.dialog(Game.world, [10, 9, 10, 9]))
	_name.add_theme_color_override(&"font_color", UiSkin.color(Game.world, "name"))
	_voice = Art.voice(line["who"])
	_voiced = 0
	_avatar.texture = Art.face(line["who"])
	_avatar.visible = _avatar.texture != null
	_ring.queue_redraw()
	_name.text = tr(line["name"]) + Main.comm_suffix()
	_text.text = tr(item[0])
	_text.visible_characters = 0
	_shown = 0.0
	_state = 1
	_panel.reset_size()
	Game.sfx("comm", -6.0)
