class_name UiSkin
extends RefCounted
## 界面的皮：美术交的《全套 UI 像素素材 v1.2》（art/ui/）怎么切、怎么用，都在这里。
## 现实是冷银色的档案框，阿卡迪亚是鎏金加莓紫。只管长相，不管布局和功能。
## 九宫格的切边（左 / 上 / 右 / 下）照交付包里的 README 第三节。

const MARGINS := {
	"ui_dialog_real_9patch": [12, 12, 12, 12],
	"ui_dialog_arcadia_9patch": [12, 12, 12, 12],
	"ui_nameplate_real_9patch": [8, 6, 8, 6],
	"ui_nameplate_arcadia_9patch": [8, 6, 8, 6],
	"ui_panel_codex_9patch": [16, 16, 16, 16],
	"ui_codex_tab_active_9patch": [10, 10, 10, 10],
	"ui_codex_tab_inactive_9patch": [10, 10, 10, 10],
	"ui_codex_scroll_track_9patch": [3, 5, 3, 5],
	"ui_codex_scroll_thumb_9patch": [3, 6, 3, 6],
	"ui_title_btn_normal": [12, 6, 12, 6],
	"ui_title_btn_hover": [12, 6, 12, 6],
	"ui_title_btn_pressed": [12, 6, 12, 6],
	"ui_quest_bar_real_9patch": [10, 4, 10, 4],
	"ui_quest_bar_arcadia_9patch": [10, 4, 10, 4],
	"ui_dialog_btn_real_normal_9patch": [5, 5, 5, 5],
	"ui_dialog_btn_real_hover_9patch": [5, 5, 5, 5],
	"ui_dialog_btn_real_pressed_9patch": [5, 5, 5, 5],
	"ui_dialog_btn_arcadia_normal_9patch": [5, 5, 5, 5],
	"ui_dialog_btn_arcadia_hover_9patch": [5, 5, 5, 5],
	"ui_dialog_btn_arcadia_pressed_9patch": [5, 5, 5, 5],
	"ui_backlog_panel_9patch": [16, 16, 16, 16],
}
## 名字、强调色 / 正文 / 次要提示 / 框里的底色（盖字用）。
const COLORS := {
	"real": {"name": Color("#BCD4EE"), "text": Color("#E9EEF5"), "hint": Color("#8C9DB2"), "bg": Color("#161C27"),
			"mid": Color("#8CA0B8"), "bright": Color("#C7D6E6")},
	"arcadia": {"name": Color("#F3CF80"), "text": Color("#F6EFE0"), "hint": Color("#B5A2BA"), "bg": Color("#1D1423"),
			"mid": Color("#DFBC7A"), "bright": Color("#F7E6B2")},
}

static var _boxes := {}


## 世界的名字 → 素材文件名里用的那个词。
static func key(world: StringName) -> String:
	return "arcadia" if world == Game.MIND else "real"


static func color(world: StringName, what: String) -> Color:
	return COLORS[key(world)][what]


## 一张九宫格贴图做成的框。pad = 里面的字离边多远（左、上、右、下；不写就用切边的宽度）。
## 每次给一份新的（调用的地方可能再改内距），贴图是共用的。
static func box(file: String, pad: Array = []) -> StyleBoxTexture:
	if not _boxes.has(file):
		var sb := StyleBoxTexture.new()
		sb.texture = Art.tex("ui/%s.png" % file)
		sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		var m: Array = MARGINS[file]
		sb.texture_margin_left = m[0]
		sb.texture_margin_top = m[1]
		sb.texture_margin_right = m[2]
		sb.texture_margin_bottom = m[3]
		_boxes[file] = sb
	var out: StyleBoxTexture = _boxes[file].duplicate()
	var p: Array = pad if pad.size() == 4 else MARGINS[file]
	out.content_margin_left = p[0]
	out.content_margin_top = p[1]
	out.content_margin_right = p[2]
	out.content_margin_bottom = p[3]
	return out


## 对话框（耳机通讯条也用它）。
static func dialog(world: StringName, pad: Array = []) -> StyleBoxTexture:
	return box("ui_dialog_%s_9patch" % key(world), pad)


static func nameplate(world: StringName) -> StyleBoxTexture:
	return box("ui_nameplate_%s_9patch" % key(world))


static func quest_bar(world: StringName, pad: Array = []) -> StyleBoxTexture:
	return box("ui_quest_bar_%s_9patch" % key(world), pad)


## 小按钮（回顾 / 自动 / 快进 / 设置 / 返回、右上角的图鉴）：换成这个世界的底板和颜色。
## 按下去会保持的（自动、快进）：开着的时候用亮的那一张。
static func small_button(b: Button, world: StringName) -> void:
	var k := key(world)
	var pad := [6, 3, 7, 3]
	var normal := box("ui_dialog_btn_%s_normal_9patch" % k, pad)
	var hover := box("ui_dialog_btn_%s_hover_9patch" % k, pad)
	var pressed := box("ui_dialog_btn_%s_pressed_9patch" % k, pad)
	b.add_theme_stylebox_override(&"normal", normal)
	b.add_theme_stylebox_override(&"hover", hover)
	b.add_theme_stylebox_override(&"pressed", hover if b.toggle_mode else pressed)
	b.add_theme_stylebox_override(&"hover_pressed", hover)
	b.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	var mid: Color = COLORS[k]["mid"]
	var bright: Color = COLORS[k]["bright"]
	for pair: Array in [[&"font_color", mid], [&"font_hover_color", bright],
			[&"font_pressed_color", bright], [&"font_hover_pressed_color", bright],
			[&"icon_normal_color", mid], [&"icon_hover_color", bright],
			[&"icon_pressed_color", bright], [&"icon_hover_pressed_color", bright]]:
		b.add_theme_color_override(pair[0], pair[1])
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## 标题画面和各个菜单里的一行：选中的那一行用亮的那张。
static func menu_row(b: Button, selected: bool) -> void:
	var pad := [16, 5, 16, 5]
	var sb := box("ui_title_btn_hover" if selected else "ui_title_btn_normal", pad)
	for n: StringName in [&"normal", &"hover", &"focus"]:
		b.add_theme_stylebox_override(n, sb)
	b.add_theme_stylebox_override(&"pressed", box("ui_title_btn_pressed", pad))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## 滚动条：图鉴的长简介、剧情回顾。
static func scroll_bar(bar: ScrollBar) -> void:
	bar.add_theme_stylebox_override(&"scroll", box("ui_codex_scroll_track_9patch", [4, 0, 4, 0]))
	for n: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		bar.add_theme_stylebox_override(n, box("ui_codex_scroll_thumb_9patch"))


## 横排的序列帧里的第几帧（整张图的高就是一帧的边长）。
static func frame(file: String, index: int) -> AtlasTexture:
	var sheet := Art.tex("ui/%s.png" % file)
	var at := AtlasTexture.new()
	at.atlas = sheet
	var side := sheet.get_height()
	at.region = Rect2(index * side, 0, side, side)
	return at


## 鼠标指针：普通的箭头，和指在能点的东西上的那一个。原图 16×16，窗口是 2 倍放大，所以也放大 2 倍。
static func register_cursors() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for pair: Array in [["ui_cursor_default", Input.CURSOR_ARROW], ["ui_cursor_pointer", Input.CURSOR_POINTING_HAND]]:
		var t := Art.tex("ui/%s.png" % pair[0])
		if t == null:
			continue
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), pair[1], Vector2(2, 2))
