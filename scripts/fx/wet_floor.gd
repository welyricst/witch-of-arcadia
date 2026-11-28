class_name WetFloor
extends ColorRect
## 湿地面倒影：盖在地面那一条上，实时倒映墙脚，再加上每盏灯在地上映出来的一片光（灯闪，地上跟着闪）。
## 具体怎么算见 shaders/wet_floor.gdshader。
## 哪些背景的地面是湿的、反得多亮，看那张背景的光影设定里的 "wet"（tools/lights_manual.json 的 "_fx"）。
## 人的倒影不在这里：用的是人脚下投影着色器里自带的那套（见 ActorShadow）。

const SHADER := preload("res://shaders/wet_floor.gdshader")
## 地面线（墙脚）的 y：美术 README 写的原生 124 × 3。个别场景不一样的，在设定里写 "line"。
const LINE_Y := 372.0
## 着色器里最多算几盏灯。
const MAX_LAMPS := 8

var level: Level
var _for := "?"
var _mat: ShaderMaterial


## 现在这张背景的湿地面设定（{mirror, streak, actor, line}）；不湿就是空的。
static func wet_now(lv: Level) -> Dictionary:
	return Art.fx_of(lv.bg_id_now()).get("wet", {}) if lv != null else {}


func _init() -> void:
	color = Color.WHITE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 画在背景中景（-40）上面、所有人和物件下面：人和椅子腿会挡住地上的反光
	z_index = -30
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	material = _mat
	visible = false


func _process(_delta: float) -> void:
	var id := level.bg_id_now()
	if id != _for:
		_for = id
		var wet := wet_now(level)
		visible = not wet.is_empty()
		if visible:
			var line := float(wet.get("line", LINE_Y))
			position = Vector2(0, line)
			size = Vector2(level.width, 432.0 - line)
			_mat.set_shader_parameter(&"rect_px", size)
			_mat.set_shader_parameter(&"mirror", float(wet.get("mirror", 0.22)))
			_mat.set_shader_parameter(&"streak", float(wet.get("streak", 0.16)))
	if not visible:
		return
	# 每盏亮着的灯：位置、半宽、颜色 × 此刻的亮度。灯闪的那一下掉得比灯本身更狠一点（地上的反光对亮度更敏感）
	var xs := PackedVector2Array()
	var cols := PackedVector3Array()
	for n in get_tree().get_nodes_in_group(&"lamp"):
		var l := n as Lamp
		var d := l.info
		if xs.size() >= MAX_LAMPS or not l.is_visible_in_tree() or d.get("fill", false) or float(d.get("power", 0.0)) <= 0.0:
			continue
		xs.append(Vector2(l.global_position.x - global_position.x, float(d.get("w", 0.0)) * 0.5))
		var k := pow(l.flicker, 2.5) * (0.5 + float(d["power"]))
		cols.append(Vector3(l.color.r, l.color.g, l.color.b) * k)
	_mat.set_shader_parameter(&"lamp_count", xs.size())
	xs.resize(MAX_LAMPS)
	cols.resize(MAX_LAMPS)
	_mat.set_shader_parameter(&"lamp_x", xs)
	_mat.set_shader_parameter(&"lamp_col", cols)
