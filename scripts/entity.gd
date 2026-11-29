class_name Entity
extends Node2D
## 场景里的一个人或一个物件。位置是脚底（底边）中点。
## 两个世界各有一套样子，切换时一起换；也可以只在其中一个世界里存在。

## 剧情脚本里用的名字。
@export var id := ""
## ch = 小人，ob = 物件。
@export_enum("ch", "ob") var kind := "ch"
## 素材名。小人：ch_<名字>_…；物件：ob_<名字>.png。空着 = 没有单独的图（画在背景里的东西，只是一个可交互的点）。
@export var art := ""
## 物件在黄金乡里用另一张图的话写在这里（比如铁栅门 / 封锁的楼梯口）。
@export var art_mind := ""
## 在哪个世界里存在。
@export var in_real := true
@export var in_mind := true
## 在哪个世界里能交互（现实里的会员不理人）。
@export var talk_real := true
@export var talk_mind := true
## 交互提示上的字（翻译 key）。
@export var prompt := "ui.look"
## 提示文字里要填进去的东西（翻译 key），比如“前往%s”里的地名。
@export var prompt_arg := ""
## 图是朝右画的；勾上 = 朝左站。
@export var face_left := false
## 只在现实里朝右（米娅：现实里背对着身后的姐姐面朝墙，阿卡迪亚里朝着幻影姐姐）
@export var real_faces_right := false
## 整个人再乘一层颜色（执事压暗、后排人群压成暗影）。
@export var shade := Color.WHITE
## 往后站：脚比地面线高多少（游戏画面像素），再按 depth_scale 缩小。后排人群用（关卡吸地面线时算进去）。
@export var depth := 0.0
@export var depth_scale := 1.0
## 在哪个世界里挡路。
@export var block_real := false
@export var block_mind := false
## 是一扇门的话，按交互键去哪：“场景名:出生点”。
@export var door_to := ""
## 把图的下半截藏掉多少（游戏画面像素），用来让人“站在桌子后面”。
@export var hide_below := 0.0
## 桌子后面的人整个往下沉多少（游戏画面像素）：站着的小人放在桌子后面会显得浮在半空，沉下去像坐在椅子上；挡掉的部分跟着加。
@export var sink := 0.0
## 现实里闭着眼来回晃悠的范围（左右各多少像素）。0 = 站着不动。
@export var wander := 0.0
## 主角离它多近能交互。
@export var reach := 36.0
## 头顶的名字（翻译 key）：主角走近了才显示。
@export var label := ""
## 没有图的时候，提示标记离地多高。
@export var marker_height := 70.0
## 走近时不显示头顶的小菱形（整件家具都能交互的那种，只出“E 调查”）。
@export var no_marker := false

## 剧情可以把它关掉（不显示、不能交互）。
var enabled := true:
	set(v):
		enabled = v
		_refresh()

var _sprites := {}
var _marker: Sprite2D
var _name: Label
var _world: StringName = Game.REAL
var _tint := Color.WHITE
var _t := 0.0
var _home_x := 0.0
var _walking := false
var _hl := false
## 主角离多近才显示头顶的名字。
const NAME_NEAR := 110.0
## 是不是现在的剧情目标（Guide 每帧设；是的话由它画金色标记）。
var goal := false


func _ready() -> void:
	_home_x = position.x
	_t = randf() * 20.0
	# 没有单独图的东西走近时冒的小标记：和引导一样用四角星，现实金黄、阿卡迪亚紫（试玩反馈 11/28：菱形没包边、不统一）
	_marker = Sprite2D.new()
	_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_marker.scale = Vector2(2, 2)
	_marker.visible = false
	_marker.z_index = 50
	add_child(_marker)
	if label != "":
		_name = Label.new()
		_name.text = tr(label)
		# 物件是 Node2D，界面主题传不下来：像素字要自己指定（和右上角怀表同一个问题）
		_name.add_theme_font_override(&"font", load(Main.FONT_PATH))
		_name.add_theme_font_size_override(&"font_size", 12)
		_name.add_theme_color_override(&"font_color", Color(0.92, 0.92, 0.95))
		_name.add_theme_color_override(&"font_outline_color", Color(0.05, 0.05, 0.08))
		_name.add_theme_constant_override(&"outline_size", 4)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.size = Vector2(120, 16)
		_name.z_index = 40
		_name.modulate.a = 0.0
		add_child(_name)
	# 站在地上的人脚下有影子；坐在桌子后面的（下半截被挡住）没有。
	if kind == "ch" and hide_below <= 0.0:
		add_child(Art.make_shadow(48.0))
	_build()


func _build() -> void:
	for k: StringName in _sprites:
		_sprites[k].queue_free()
	_sprites.clear()
	for w: StringName in [Game.REAL, Game.MIND]:
		var a := art_mind if w == Game.MIND and art_mind != "" else art
		if a == "" or not _exists_in(w):
			continue
		var sp: Node2D = Art.make_char(a, w) if kind == "ch" else Art.make_ob(a)
		if sp:
			sp.set(&"flip_h", face_left and not (w == Game.REAL and real_faces_right))
			sp.set(&"self_modulate", _tint * shade)
			add_child(sp)
			move_child(sp, 0)
			_sprites[w] = sp
			if hide_below > 0.0 and sp is CharSprite:
				sp.position.y += sink
				sp.hide_bottom(hide_below + sink)
	_refresh()


## 换一张图（电闸从关到开）。
func set_art(new_art: String, new_art_mind := "") -> void:
	art = new_art
	art_mind = new_art_mind
	_build()


func _exists_in(w: StringName) -> bool:
	return in_real if w == Game.REAL else in_mind


func present_in(w: StringName) -> bool:
	return enabled and _exists_in(w)


func can_interact(w: StringName) -> bool:
	return present_in(w) and not _walking and (talk_real if w == Game.REAL else talk_mind)


func blocks(w: StringName) -> bool:
	return present_in(w) and (block_real if w == Game.REAL else block_mind)


func apply_world(w: StringName, tint: Color) -> void:
	_world = w
	_tint = tint
	for k: StringName in _sprites:
		_sprites[k].self_modulate = tint * shade
	if w == Game.MIND and wander > 0.0 and not _walking:
		position.x = _home_x
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	for k: StringName in _sprites:
		_sprites[k].visible = k == _world
	visible = present_in(_world)
	if _name:
		_name.position = Vector2(-60, -_name_h() - 20.0)
	if not visible:
		set_highlight(false)


## 提示标记或头顶的高度。
## 头顶有名字的人：交互提示、任务标记要再往上让出一行。
func tag_gap() -> float:
	return 16.0 + maxf(_name_h() - head_height(), 0.0) if _name != null else 0.0


func has_name() -> bool:
	return _name != null


## 自己的头顶多高：按小人整个的高度算，不管下半截有没有被桌子挡住。
func head_height() -> float:
	var sp: Node2D = _sprites.get(_world)
	return (sp as CharSprite).head_top() - _sunk() if sp is CharSprite else top()


## 整个人往下沉了多少（站在桌子、讲台后面的人：sink 正的往下沉、负的往上抬）。下半身被挡掉不影响头顶高度。
func _sunk() -> float:
	return sink if hide_below > 0.0 else 0.0


## 名字放多高：同一个场景里大家一样高。own_name_height = 按自己的头顶放（坐在墙根的魔女：不然名字悬在半空，策划 11/28）。
var own_name_height := false


func _name_h() -> float:
	var lv: Level = Game.main.level if Game.main else null
	return maxf(lv.name_height(), head_height()) if lv and not own_name_height else head_height()


func top() -> float:
	var sp: Node2D = _sprites.get(_world)
	if sp is CharSprite:
		return sp.head_top() - _sunk()
	if sp is Sprite2D and sp.texture:
		return sp.texture.get_height() * sp.scale.y
	return marker_height


## 主角走近时亮起：有图的描边。（头顶的小标记在 _process 里管。）
func set_highlight(on: bool) -> void:
	_hl = on
	for k: StringName in _sprites:
		var m := _sprites[k].material as ShaderMaterial
		if m:
			m.set_shader_parameter(&"outline", 1.0 if on and k == _world else 0.0)
	if on:
		_outline_color()


## 描边统一成一个暖白色：场景的环境色会整个乘上来，这里先除掉（暗的场景补不满就算了）。
const OUTLINE := Color(1.0, 0.95, 0.8)


func _outline_color() -> void:
	var lv: Level = Game.main.level if Game.main else null
	var amb := lv.ambient_color() if lv else Color.WHITE
	var c := Color(OUTLINE.r / maxf(amb.r, 0.2), OUTLINE.g / maxf(amb.g, 0.2), OUTLINE.b / maxf(amb.b, 0.2))
	var k: StringName = _world
	if _sprites.has(k):
		var m := _sprites[k].material as ShaderMaterial
		if m:
			m.set_shader_parameter(&"outline_color", c)


## 地上的倒影（积水的场景）。坐在桌子后面的不要。
## 是不是站在地上的人（坐着的、蹲着的、下半身被桌子挡住的不算，他们留在墙脚线上）。
func stands() -> bool:
	if hide_below > 0.0:
		return false
	for k: StringName in _sprites:
		if _sprites[k] is CharSprite:
			return (_sprites[k] as CharSprite).stands()
	return true


func set_reflect(on: bool) -> void:
	for k: StringName in _sprites:
		if _sprites[k] is CharSprite:
			_sprites[k].set_reflect(on and hide_below <= 0.0)


## 播一个动作（没有就播待机）。
func play(anim: String) -> void:
	for k: StringName in _sprites:
		if _sprites[k] is CharSprite:
			_sprites[k].play(anim)


func face(dir: int) -> void:
	if dir == 0:
		return
	for k: StringName in _sprites:
		_sprites[k].set(&"flip_h", dir < 0)


## 自己走到某个位置（向导带路、干部跑出办公室）。
func walk_to(x: float, speed := 80.0) -> void:
	_walking = true
	set_highlight(false)
	face(int(signf(x - position.x)))
	play("walk")
	# 没有走路动画的（群众的图顶替的执事）：走的时候一步一颠，不然像在地上滑。
	var bob := not _sprites.values().any(func(s: Node) -> bool: return s is CharSprite and s.has_anim("walk"))
	var base_y := {}
	for k: StringName in _sprites:
		base_y[k] = _sprites[k].position.y
	var walked := 0.0
	var step_left := 0.0
	var step_every := 0.34 if speed <= 120.0 else 0.22
	while absf(x - position.x) > 0.5:
		step_left -= get_process_delta_time()
		if step_left <= 0.0 and visible and Game.main and Game.main.level:
			step_left = step_every
			Game.main.play_sfx("step_%s_%d" % [Game.main.level.ground_now(), randi_range(1, 5)], -17.0, randf_range(0.94, 1.06))
		var dx := speed * get_process_delta_time()
		position.x = move_toward(position.x, x, dx)
		walked += dx
		if bob:
			var up := -roundf(absf(sin(walked / 22.0 * PI))) * 3.0
			for k: StringName in _sprites:
				_sprites[k].position.y = base_y[k] + up
		await get_tree().process_frame
	for k: StringName in _sprites:
		_sprites[k].position.y = base_y[k]
	_home_x = x
	play("idle")
	_walking = false


func _process(delta: float) -> void:
	_t += delta
	# 名字：说话、过场的时候收起来（不然会挂在立绘和对话框后面）
	if _name:
		# 主角走近了才显示；法庭那样的场景整个不显示。
		var lv: Level = Game.main.level if Game.main else null
		var hero: Hero = Game.main.hero if Game.main else null
		# 这个世界里不能交互的人不显示名字（试玩反馈 11/28：光飘个名字、点不了，很突兀）；另一个世界能交互的照旧有空心星标。
		var talkable := talk_real if _world == Game.REAL else talk_mind
		var show_name := not Story.busy and not Game.busy_cutscene and lv != null and lv.show_names \
				and hero != null and absf(hero.position.x - position.x) < NAME_NEAR and talkable
		_name.modulate.a = move_toward(_name.modulate.a, 1.0 if show_name else 0.0, delta * 5.0)
		_name.position.y = -_name_h() - 20.0
	# 亮着描边的时候环境色可能在变（切换世界、闪电）：跟着重算
	if _hl:
		_outline_color()
	# 没有单独图的东西（画在背景里的）：主角走近时亮一个小标记。
	_marker.visible = visible and _hl and _sprites.get(_world) == null and not no_marker
	if _marker.visible:
		_marker.texture = Art.tex("fx/guide/star_%s_%d.png" % ["mind" if _world == Game.MIND else "real", int(_t / 0.4) % 2])
		_marker.position = Vector2(0, roundf(-marker_height + sin(_t * 3.0) * 2.0))
		_marker.modulate.a = 0.75 + sin(_t * 3.0) * 0.25
	# 现实里的会员闭着眼来回晃悠。
	if wander > 0.0 and _world == Game.REAL and visible and not _walking:
		var x := _home_x + sin(_t * 0.35) * wander
		if absf(x - position.x) > 0.01:
			face(int(signf(x - position.x)))
		position.x = x


## 慢慢显出来。
func appear(duration := 1.0) -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, ^"modulate:a", 1.0, duration)
