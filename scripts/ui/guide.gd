class_name Guide
extends Control
## 引导：左上角一句话的任务提示；当前剧情要找的人或物件头顶一个金色标识；
## 要切换世界才能继续时，弹出“按住 Shift”。
## “现在该做什么”都写在 stage() 里，按剧情顺序从上往下，第一条没做完的就是。

const GOLD := Color(1.0, 0.84, 0.36)
const DARK := Color(0.08, 0.06, 0.1, 0.85)
## 阿卡迪亚里引导用的紫（和星标紫色版一致）
const MIND_COL := Color(0.78, 0.52, 1.0)

## 每个场景能去哪些场景、怎么去：left / right = 走到那一头；其他 = 场景里那个物件（门）的名字。
const ROUTES := {
	"council_door": {"campus": "right"},
	"campus": {"council_door": "left", "path": "right"},
	"path": {"campus": "left", "oldhouse_front": "right"},
	"oldhouse_front": {"path": "left", "reception": "door"},
	"reception": {"oldhouse_front": "exit", "quiet_room": "inner_door"},
	"quiet_room": {"street": "arch"},
	"street": {"quiet_room": "door_quiet", "corner": "arch", "basement": "barrier", "stairs": "stairs"},
	"corner": {"street": "left", "plaza": "right"},
	"plaza": {"corner": "left", "backdoor": "door_back"},
	"backdoor": {"plaza": "door"},
	"power_room": {"basement": "exit"},
	"basement": {"street": "left", "power_room": "right", "lab": "door"},
	"lab": {"basement": "exit"},
	"stairs": {"street": "down", "corridor2": "up"},
	"corridor2": {"stairs": "left", "office2": "office_door"},
	"office2": {"corridor2": "exit"},
	"path_night": {"library": "right"},
	"library": {"aisle": "door"},
	"aisle": {"broadcast": "right"},
}
## 这几扇门只有现实里才走得过去。
const REAL_ONLY_DOORS := ["barrier", "door_back"]

var _t := 0.0
## [屏幕位置, 出口方向]：出口方向 -1 / 1 = 场景两头的出口（画成箭头），0 = 普通目标（画四角星）。
var _marks: Array = []
## 现在这个世界里碰不了的目标（要切到另一个世界）：画成空心的暗标记。
var _marks_dim: Array = []
## 目标星标（美术 FX14 四角星，两帧闪烁）：现实金黄、阿卡迪亚紫（试玩反馈 11/28：菱形太突兀，换成契合主题的四角星）。
var _stars := {}
var _hinting := false
## 第一次切换的键帽引导是不是这里放出来的。
var _icon_guide := false
## 右上角常驻的双界怀表：现在显示多少、亮多少。
var _badge_a := 0.0
var _badge_lit := 0.0
## 右上角的双界怀表（策划 11/27 起替换左下角那块小怀表；按键提示挪到右下角，见 main.gd）。
var _badge: WorldDial
var _quest: Label
## 任务提示条左边的指南星（两帧，每帧 0.42 秒）和现在用的是哪个世界的皮。
var _quest_icon: TextureRect
var _quest_frames: Array = []
var _quest_world: StringName = &""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge = WorldDial.new()
	_badge.position = Vector2(Main.VIEW.x - 82.0, 8.0)
	_badge.modulate.a = 0.0
	add_child(_badge)
	_quest = Label.new()
	_quest.position = Vector2(12, 10)
	_quest.add_theme_font_size_override(&"font_size", 12)
	_quest.add_theme_color_override(&"font_color", Color(0.95, 0.93, 0.86))
	_quest.visible = false
	add_child(_quest)
	_quest_icon = TextureRect.new()
	_quest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_quest_icon.position = Vector2(10, 6)
	_quest_icon.size = Vector2(12, 12)
	_quest.add_child(_quest_icon)
	for i in 2:
		_quest_frames.append(UiSkin.frame("ui_quest_icon_sheet", i))


## 现在的任务：{quest: 任务提示的翻译 key（空 = 不显示）, targets: [[场景名, 物件名（空 = 到那个场景就行）, 要在哪个世界（&"" = 都行）]]}。
static func stage() -> Dictionary:
	var R := Game.REAL
	var M := Game.MIND
	var A := &""
	if not Game.seen("s1_05"):
		return {"quest": "", "targets": []}
	# 法庭和她的内心里一律不显示（哪怕是从开发菜单直接跳进来、前面的剧情标记不全）
	if Game.main and Game.main.level and Game.main.level.scene_file_path.get_file().get_basename() in ["court", "memory"]:
		return {"quest": "", "targets": []}
	# 第一段
	if not Game.seen("s1_12"):
		return {"quest": "q.find_asta", "targets": [["campus", "asta", R]]}
	if not Game.seen("s1_17"):
		return {"quest": "q.reception", "targets": [["reception", "thomas", R]]}
	if not Game.seen("s1_18"):
		return {"quest": "", "targets": [["reception", "thomas", R]]}
	# 第二段
	if not Game.switch_unlocked:
		return {"quest": "q.quiet_room", "targets": [["quiet_room", "desk", R]]}
	if not Game.seen("s2_06"):
		return {"quest": "q.first_switch", "targets": [["quiet_room", "", M]]}
	if not Game.seen("s2_09"):
		return {"quest": "q.arch", "targets": [["quiet_room", "arch", M]]}
	if not Game.seen("s3_01"):
		return {"quest": "q.look_around", "targets": [["street", "", A]]}
	# 第三段：先去广场
	var g: Array = []
	if not Game.seen("s3_16"):
		if not Game.seen("s3_02"):
			g.append(["plaza", "bust", M])
		if not Game.seen("s3_10"):
			g.append(["plaza", "pat", M])
		if not Game.seen("s3_15"):
			g.append(["plaza", "narrator", M])
		return {"quest": "q.plaza", "targets": g}
	if not Game.seen("s3_17"):
		return {"quest": "q.see_real", "targets": [["street", "", R], ["corner", "", R], ["plaza", "", R]]}
	# 然后两个世界来回查
	if not Game.seen("s3_18"):
		g.append(["plaza", "pat", R])
	if not Game.seen("s3_19"):
		g.append(["street", "", M])
	if not Game.flag("firedoor_open"):
		g.append(["street", "barrier", R if Game.seen("s3_22") else M])
	elif not Game.seen("s3_24"):
		g.append(["street", "", M])
	elif not Game.flag("power_on"):
		g.append(["power_room", "switch", R])
	elif not Game.seen("s3_21"):
		g.append(["street", "", M])
	if not Game.seen("s3_30"):
		g.append(["backdoor", "eileen", R])
	elif not Game.seen("s3_34"):
		g.append(["street", "mia", M])
	elif not Game.seen("s3_41"):
		g.append(["street", "mia", R])
	if not Game.seen("s3_43"):
		g.append(["street", "fog", R if Game.seen("s3_42") else M])
	if not Game.seen("s3_50"):
		g.append(["plaza", "noah", M])
	if not Game.seen("s3_51"):
		g.append(["corner", "outreach", M])
	if not g.is_empty():
		return {"quest": "q.investigate", "targets": g, "subs": _subs3()}
	# 第四段：地下室
	if not Game.seen("s4_15"):
		if not Game.seen("s4_01"):
			return {"quest": "q.basement", "targets": [["lab", "", A]]}
		if not Game.seen("s4_02"):
			return {"quest": "q.lab", "targets": [["lab", "", M]]}
		if not Game.seen("s4_10"):
			g.append(["lab", "bench", M])
		if not Game.has_item("item_05"):
			g.append(["lab", "gap", M])
		if not g.is_empty():
			return {"quest": "q.lab", "targets": g}
		return {"quest": "q.report", "targets": [["basement", "", A]]}
	# 第五段：引开执事上二楼
	if not Game.flag("deacons_gone"):
		if not Game.seen("s5_02"):
			return {"quest": "q.upstairs", "targets": [["street", "stairs", A]]}
		# 看到守卫以后才冒出“引开守卫”这条支线
		return {"quest": "q.upstairs", "targets": [["street", "alarm", R]], "subs": [["q.s_guards", false]]}
	if not Game.seen("s5_08") or not Game.seen("s3_52"):
		if not Game.has_item("item_06"):
			g.append(["office2", "desk", M])
		if not Game.has_item("item_07"):
			g.append(["office2", "drawer", M])
		if not Game.has_item("item_08"):
			g.append(["office2", "cabinet", R])
		if not Game.seen("s3_52"):
			g.append(["corridor2", "gate", R])
		return {"quest": "q.office", "targets": g, "subs": [
			["q.s_search", Game.has_item("item_06") and Game.has_item("item_07") and Game.has_item("item_08")],
			["q.s_gate", Game.seen("s3_52")]]}
	if not Game.seen("s5_10"):
		return {"quest": "q.retreat", "targets": [["reception", "", A]]}
	if not Game.seen("s5_20"):
		return {"quest": "q.report_asta", "targets": [["oldhouse_front", "asta", R]]}
	# 第六段：潜入旧图书馆；掉进大厅以后是法庭。
	if not Game.seen("s6_06"):
		return {"quest": "q.broadcast", "targets": [["broadcast", "", A]]}
	# 进了广播室：要做的事是切回现实
	if not Game.seen("x_broadcast_2"):
		return {"quest": "q.cut_broadcast", "targets": []}
	if not Game.seen("s6_08"):
		return {"quest": "q.leave_broadcast", "targets": [["broadcast", "door", A]]}
	# 掉进法庭以后（法庭、空洞、她的内心）不再有任务提示和标记：用不到了
	return {"quest": "", "targets": []}


## 支线：[[翻译 key, 做完了没有]]。玩家撞见了线索才冒出来（不提前剧透），做完了就从列表里消失。
## 第三段：[支线, 看到哪一句以后冒出来, 看到哪一句算做完]。
const SUBS3 := [
	["q.s_pat", "s3_17", "s3_18"],
	["q.s_cloud", "s3_19", "s3_21"],
	["q.s_barrier", "s3_22", "s3_24"],
	["q.s_sister", "s3_30", "s3_41"],
	["q.s_fog", "s3_42", "s3_43"],
]


static func _subs3() -> Array:
	var out: Array = []
	for s: Array in SUBS3:
		if Game.seen(s[1]):
			out.append([s[0], Game.seen(s[2])])
	return out


## 第三段要查的是不是都查完了（第五段开始的条件之一）。
static func seg3_done() -> bool:
	for id: String in ["s3_15", "s3_18", "s3_21", "s3_24", "s3_30", "s3_41", "s3_43", "s3_50", "s3_51"]:
		if not Game.seen(id):
			return false
	return true


static func targets() -> Array:
	return stage()["targets"]


func _links(from: String) -> Dictionary:
	# 第五段办公室查完：从楼梯间往下直接回接待处。
	if from == "stairs" and Game.seen("s5_09") and not Game.seen("s5_10"):
		return {"reception": "down", "corridor2": "up"}
	return ROUTES.get(from, {})


## 从 from 去 to，第一步怎么走（left / right / 物件名）。走不到返回 ""。
func _next_hop(from: String, to: String) -> String:
	var first := {from: ""}
	var queue: Array[String] = [from]
	while not queue.is_empty():
		var cur: String = queue.pop_front()
		var links := _links(cur)
		for nb: String in links:
			if first.has(nb):
				continue
			first[nb] = links[nb] if cur == from else first[cur]
			if nb == to:
				return first[nb]
			queue.append(nb)
	return ""


func _process(delta: float) -> void:
	_t += delta
	_marks.clear()
	_marks_dim.clear()
	var main: Main = Game.main
	var want_hint := false
	# 任务提示：对话、过场的时候收起来。
	var q: String = stage()["quest"]
	var show_quest := q != "" and main != null and main.hero != null and main.hero.controllable() and not Game.busy_cutscene
	_quest.modulate.a = move_toward(_quest.modulate.a, 1.0 if show_quest else 0.0, delta * 4.0)
	_quest.visible = _quest.modulate.a > 0.01
	# 任务条的底板跟着世界换（现实冷银、阿卡迪亚鎏金）
	if _quest_world != Game.world:
		_quest_world = Game.world
		_quest.add_theme_stylebox_override(&"normal", UiSkin.quest_bar(Game.world, [27, 4, 14, 4]))
		_quest.add_theme_color_override(&"font_color", UiSkin.color(Game.world, "text"))
	_quest_icon.texture = _quest_frames[int(_t / 0.42) % 2]
	if show_quest:
		# 主任务一行；下面是分支和进度（做完的打实心菱形）
		var text := tr(q)
		# 支线：做完的就不再列出来
		for s: Array in stage().get("subs", []):
			if not s[1]:
				text += "\n◇ %s" % tr(s[0])
		_quest.text = text
		_quest.reset_size()
	# 法庭上面压着黑边：任务提示挪到黑边下面
	if main:
		_quest.position.y = 10.0 + main.bar_height()
	if main and main.level and main.hero and main.hero.controllable():
		var lv := main.level
		var hero := main.hero
		var here := lv.scene_file_path.get_file().get_basename()
		for e in lv.entities():
			e.goal = false
		var doable := 0
		var world_goal := false
		for t: Array in targets():
			var ent_id: String = t[1]
			var world: StringName = t[2]
			if t[0] != here:
				var via := _next_hop(here, t[0])
				if via == "":
					continue
				if via == "left" or via == "right":
					via = "exit_" + via
				ent_id = via
				world = Game.REAL if via in REAL_ONLY_DOORS else &""
			if ent_id == "":
				if world != &"" and world != Game.world:
					world_goal = true
				continue
			var e := lv.entity(ent_id)
			if e == null or not e.enabled:
				continue
			e.goal = true
			var wrong_world := not e.can_interact(Game.world) or (world != &"" and world != Game.world)
			if not wrong_world:
				doable += 1
			if wrong_world and absf(hero.position.x - e.position.x) <= e.reach + 30.0:
				want_hint = true
			if hero.target == e:
				continue
			var p := main.to_screen(e.position - Vector2(0, e.top() + 16.0 + e.tag_gap()))
			var dir := 0
			if e.id.begins_with("exit_"):
				# 场景两头的出口只是一块看不见的交互区：标记画成指向出口的箭头，放低到人的高度
				dir = -1 if e.id == "exit_left" else 1
				p = main.to_screen(e.position - Vector2(0, 52.0))
			if p.x > -10.0 and p.x < Main.VIEW.x + 10.0:
				if wrong_world:
					_marks_dim.append([p, dir])
				else:
					_marks.append([p, dir])
		if world_goal and doable == 0:
			want_hint = true
		if not (Game.switch_unlocked and lv.has_mind() and main.can_switch()):
			want_hint = false
	# 刚学会切换、还没切过：用大的键帽图标引导（“按住 Shift 进入阿卡迪亚”），不用下面那行小字
	var first := main != null and main.level != null and Game.switch_unlocked and not Game.seen("s2_06") \
			and Game.world == Game.REAL and main.level.has_mind()
	if first:
		want_hint = false
		# 图标被别处收掉了（读档）：重新放出来
		if not _icon_guide or not main.switch_icon.hinting():
			_icon_guide = true
			main.switch_icon.appear(&"ui.switch_enter")
	elif _icon_guide:
		_icon_guide = false
		if main:
			main.switch_icon.vanish()
	# 左下角的切换图标：学会切换以后一直在；这里切不了（只有现实的场景、剧情不让切）就是灰的
	# 切换的时候也留着（要看它转过去）；对话、过场的时候收起来
	var badge := main != null and main.hero != null and Game.switch_unlocked and not Story.busy and not Game.busy_cutscene
	_badge_a = move_toward(_badge_a, 1.0 if badge else 0.0, delta * 4.0)
	var can := badge and (main.can_switch() or (main.level != null and main.level.switch_ready()))
	_badge_lit = move_toward(_badge_lit, 1.0 if can else 0.0, delta * 5.0)
	if want_hint:
		if not main.hint_visible():
			main.show_hint("ui.hold_shift")
			_hinting = true
	elif _hinting:
		_hinting = false
		if main:
			main.clear_hint()
	_update_badge()
	queue_redraw()


func _draw() -> void:
	var bob := sin(_t * 4.0) * 3.0
	var here := "mind" if Game.world == Game.MIND else "real"
	var there := "real" if here == "mind" else "mind"
	var frame := int(_t / 0.4) % 2
	for m: Array in _marks:
		_mark(m, bob, here, frame, 1.0)
	# 这个世界里碰不了、另一个世界能碰的：画成另一个世界的颜色，半透明
	for m: Array in _marks_dim:
		_mark(m, bob, there, frame, 0.55)


func _mark(m: Array, bob: float, world: String, frame: int, alpha: float) -> void:
	var p: Vector2 = m[0]
	var dir: int = m[1]
	var c := Vector2(roundf(p.x), roundf(clampf(p.y, 22.0, Main.VIEW.y - 60.0) + bob))
	var col := GOLD if world == "real" else MIND_COL
	if dir != 0:
		# 箭头往出口方向一探一探
		c.x += dir * (sin(_t * 4.0) * 2.0 + 2.0)
		var pts := PackedVector2Array([Vector2(-4, -7), Vector2(5, 0), Vector2(-4, 7), Vector2(-1, 0)])
		var outline := PackedVector2Array([Vector2(-6, -10), Vector2(8, 0), Vector2(-6, 10), Vector2(-2.5, 0)])
		for i in pts.size():
			pts[i] = c + Vector2(pts[i].x * dir, pts[i].y)
			outline[i] = c + Vector2(outline[i].x * dir, outline[i].y)
		draw_colored_polygon(outline, Color(DARK, 0.9 * alpha))
		draw_colored_polygon(pts, Color(col, alpha))
		return
	var key := "%s_%d" % [world, frame]
	if not _stars.has(key):
		_stars[key] = Art.tex("fx/guide/star_%s.png" % key)
	var t: Texture2D = _stars[key]
	# 放大 3 倍（策划 11/28：2 倍太小不显眼，要和原来的黄色菱形差不多大）
	draw_texture_rect(t, Rect2(c - t.get_size() * 1.5, t.get_size() * 3.0), false, Color(1, 1, 1, alpha))


## 右上角的双界怀表：世界一换就转过去。灰的 = 这里切不了。
func _update_badge() -> void:
	_badge.modulate.a = _badge_a * lerpf(0.6, 1.0, _badge_lit)
	# 按住切换时右上角这块飞到正中去了（SwitchIcon），这里跟着隐去
	if Game.main and Game.main.switch_icon:
		_badge.modulate.a *= 1.0 - Game.main.switch_icon.away
	_badge.grey = 1.0 - _badge_lit
	# 结尾催切换（memory.gd 填在 main 上）：心跳、按住时跟着转
	var main := Game.main
	_badge.urge = main.shift_glow if main else 0.0
	_badge.turn = main.dial_turn if main else -1.0

