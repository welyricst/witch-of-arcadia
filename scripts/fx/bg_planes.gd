class_name BgPlanes
extends Node2D
## 一张分了层的背景（远景 / 中远景 / 中景 / 前景）。镜头横着走的时候各层走得不一样快（视差）：
## 远的慢，近的快，中景和人物一起走。
## 全程匀速：镜头走 1，这一层走“速度”那么多；各层在场景正中间和中景对齐，越往两头错开越多。
## （美术 README 第 4 节的写法是两头 24 个原像素内强行对齐、速度差也更大——远 0.76、前 1.075；
##   实际走起来镜头一离开两头远景就猛追一截，看着和人的速度对不上，所以改成匀速。
##   速度见 art.gd 的 plane_rates，11/28 按策划看过的对比视频加大成 0.75 / 0.87 / 1.15。）
## 比中景快的层（前景）走到两头时会比自己的图多走出去一截；不拦它（拦了到头会顿一下），
## 露出来的那一条用图边上的画面镜像补上（横梁、树冠这种横贯全幅的东西能接上）。
## （原来是把图最边上那一列像素往外拉长来补；11/28 速度加大到 1.15 以后要补 100 多像素，路灯、柱子拉成一片条纹；
##   留空又会在横梁、灯带断开的地方露出一道硬边，所以改成镜像。）

## 一屏多宽（游戏画面像素）。
const VIEW_W := 768.0
## [[这一层的图, 速度, 是不是中远景, 对齐点], ...]
## 对齐点 = 这一层画着东西的地方的中心（关卡坐标）：镜头正对着它时这一层和中景对得严丝合缝，走开才错开。
## NAN = 整幅都画满的层，在场景正中间对齐。
var planes: Array = []
var world_w := VIEW_W
var _padded := false


func add_plane(sp: Sprite2D, rate: float, is_midfar := false, focus_x := NAN) -> void:
	planes.append([sp, rate, is_midfar, focus_x])


## 给比中景快的层两头各补一截：取样超出图的部分镜像回来。
func _pad_fast_planes(end: float) -> void:
	_padded = true
	for p: Array in planes:
		var pad := ceilf(end * 0.5 * (float(p[1]) - 1.0))
		if pad <= 0.0:
			continue
		var sp := p[0] as Sprite2D
		sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		sp.region_enabled = true
		sp.region_rect = Rect2(-pad, 0, sp.texture.get_width() + pad * 2.0, sp.texture.get_height())
		sp.offset.x = -pad


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var end := maxf(0.0, world_w - VIEW_W)
	if not _padded:
		_pad_fast_planes(end)
	var main := clampf(cam.get_screen_center_position().x - VIEW_W * 0.5 - global_position.x, 0.0, end)
	for p: Array in planes:
		var anchor := end * 0.5 if is_nan(float(p[3])) else clampf(float(p[3]) - VIEW_W * 0.5, 0.0, end)
		var left := main + (main - anchor) * (float(p[1]) - 1.0)
		# 这一层的图上 left 那一列，要正好画在镜头的最左边
		(p[0] as Sprite2D).position.x = roundf(main - left)
