class_name CharSprite
extends Sprite2D
## 一个小人在一个世界里的样子：横排序列帧，原点在脚底中点，只有朝右的图。
## 帧数、帧率、原点都来自 art/sprites.json。

var _anims := {}
var _default := ""
var _cur := ""
var _t := 0.0
var _fps := 10.0
var _loop := true
var _static: Array = []
## 播放速度的倍数（主角跑起来的时候步子也跟着快）。
var rate := 1.0
var _mirror: Sprite2D
## 每张图头顶离脚底多少（原图像素），量过一次就记住。
static var _tops := {}


## anims：动作名 → sprites.json 里那一条。static_anims：只显示第一帧的动作
## （占位素材的待机几帧没对齐，播起来会抖）；素材那一条里写了 "live": true 的照常播（美术后来交的呼吸待机是对齐的）。
func setup(anims: Dictionary, static_anims: Array = []) -> void:
	_anims = anims
	_static = static_anims
	centered = false
	material = Art.new_material()
	for a: String in Art.IDLE_FALLBACK:
		if anims.has(a):
			_default = a
			break
	if _default == "":
		_default = anims.keys()[0]
	play(_default)
	# 待机从随机的一帧开始：一屏人不会齐刷刷一起动（策划 11/27：回忆里三个人跟着一起晃）
	var a: Dictionary = anims[_default]
	if bool(a.get("loop", true)) and int(a.get("frames", 1)) > 1:
		_t = randf() * float(a["frames"]) / maxf(0.1, float(a.get("fps", 10.0)))


## 平常是站着的（待机动作是站姿）。
func stands() -> bool:
	return _default == "idle" or _default == "sleepwalk"


func has_anim(anim: String) -> bool:
	return _anims.has(anim)


## 播一个动作；没有这个动作就播待机。
func play(anim: String) -> void:
	if not _anims.has(anim):
		anim = _default
	if anim == _cur:
		return
	_cur = anim
	_t = 0.0
	var a: Dictionary = _anims[anim]
	texture = Art.tex(a["file"])
	# 光影加强版：带上凹凸图（art/ch/xxx_n.png，tools/make_normals.py 生成），灯才分得出受光面
	if Art.rich_light:
		var n_file := String(a["file"]).trim_suffix(".png") + "_n.png"
		if ResourceLoader.exists("res://art/" + n_file):
			var ct := CanvasTexture.new()
			ct.diffuse_texture = texture
			ct.normal_texture = Art.tex(n_file)
			texture = ct
			(material as ShaderMaterial).set_shader_parameter(&"round_light", 2.4)
	hframes = int(a["frames"])
	frame = 0
	_fps = float(a.get("fps", 10))
	_loop = bool(a.get("loop", true))
	var o: Array = a["origin"]
	offset = Vector2(-float(o[0]), -float(o[1]))


## 定在当前动作的第 n 帧不动。
func hold_frame(n: int) -> void:
	rate = 0.0
	frame = clampi(n, 0, hframes - 1)


## 地上的倒影：把同一张图上下翻过来贴在脚下，压暗、半透明。积水的场景才开。
func set_reflect(on: bool) -> void:
	if on and _mirror == null:
		_mirror = Sprite2D.new()
		_mirror.centered = false
		_mirror.show_behind_parent = true
		_mirror.scale = Vector2(1, -0.82)
		_mirror.modulate = Color(0.5, 0.6, 0.8, 0.3)
		add_child(_mirror)
	if _mirror:
		_mirror.visible = on
	_sync_mirror()


func _sync_mirror() -> void:
	if _mirror == null or not _mirror.visible:
		return
	_mirror.texture = texture
	_mirror.hframes = hframes
	_mirror.frame = frame
	_mirror.flip_h = flip_h
	# 倒影从脚底开始往下：图里脚底到画布底边还空着几像素，补回来，让倒影贴着脚
	var a: Dictionary = _anims[_cur]
	var gap := float(a["frame_h"]) - float(a["origin"][1])
	_mirror.offset = offset
	_mirror.position = Vector2(0, -gap * 2.0 * 0.82 + 1.0)


func _process(delta: float) -> void:
	_sync_mirror()
	if hframes <= 1 or (_static.has(_cur) and not bool(_anims[_cur].get("live", false))):
		return
	if rate <= 0.0:
		return
	_t += delta * rate
	var f := int(_t * _fps)
	frame = f % hframes if _loop else mini(f, hframes - 1)


## 头顶大概多高（游戏画面像素），放提示用。
func height() -> float:
	var a: Dictionary = _anims[_cur]
	return float(a["origin"][1]) * 0.78 * scale.y


## 头顶实际多高（游戏画面像素）：量第一帧里真画了东西的最上面一行。名字、交互提示贴着它放。
func head_top() -> float:
	var a: Dictionary = _anims[_cur]
	var file: String = a["file"]
	if not _tops.has(file):
		var top := float(a["origin"][1]) * 0.78
		var src := Art.tex(file)
		if src:
			var img := src.get_image()
			if img.is_compressed():
				img.decompress()
			var used := img.get_region(Rect2i(0, 0, int(a["frame_w"]), int(a["frame_h"]))).get_used_rect()
			if used.size.y > 0:
				top = float(a["origin"][1]) - float(used.position.y)
		_tops[file] = top
	return float(_tops[file]) * scale.y


## 把下半截藏掉 px（游戏画面像素）：人站在桌子、台子后面时用。
func hide_bottom(px: float) -> void:
	var a: Dictionary = _anims[_cur]
	var foot_gap := float(a["frame_h"]) - float(a["origin"][1])
	(material as ShaderMaterial).set_shader_parameter(&"clip_bottom", (px / scale.y + foot_gap) / float(a["frame_h"]))


func set_outline(v: float) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"outline", v)
