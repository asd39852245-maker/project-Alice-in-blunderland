extends ColorRect
## แสงวาบวิ่งตามเส้นขอบทองของกรอบ UI (ใช้ shaders/ui_gold_shine.gdshader)
## วิธีใช้: preload สคริปต์นี้แล้ว .new().setup(กรอบ, มุมมน, ความหนาเส้น)
## ตัวมันจะไปวางเป็นพี่น้องถัดจากกรอบ และตามตำแหน่ง ขนาด สเกล ความจางของกรอบเองทุกเฟรม
## (ไม่เป็นลูกของกรอบ เพราะ PanelContainer จะจัดวางลูกทุกตัวเข้าไปในเนื้อหา)

const SHADER := preload("res://shaders/ui_gold_shine.gdshader")

var target: Control
var glow_margin := 12.0
var _last_size := Vector2.ZERO

func setup(frame: Control, radius: float, border: float, glow_margin_px: float = 12.0, time_offset: float = 0.0) -> ColorRect:
	target = frame
	glow_margin = glow_margin_px
	name = "GoldShine"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	process_mode = Node.PROCESS_MODE_ALWAYS
	color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("margin", glow_margin)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("border", border)
	mat.set_shader_parameter("time_offset", time_offset)
	material = mat
	var parent := frame.get_parent()
	parent.add_child(self)
	parent.move_child(self, frame.get_index() + 1)
	_sync()
	return self

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_sync()

func _sync() -> void:
	if target == null or not is_instance_valid(target):
		return
	var m := Vector2(glow_margin, glow_margin)
	position = target.position - m
	size = target.size + m * 2.0
	pivot_offset = target.pivot_offset + m
	scale = target.scale
	modulate.a = target.modulate.a
	if size != _last_size:
		_last_size = size
		(material as ShaderMaterial).set_shader_parameter("rect_size", size)
