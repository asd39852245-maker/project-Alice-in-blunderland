extends Node2D
## เอฟเฟกต์บรรยากาศครึ้ม ๆ ของห้อง (ใส่เป็นโหนดลูกของห้อง)
## - หรี่ทั้งห้องด้วย CanvasModulate (สี Darkness)
## - ขอบจอมืด (vignette) อยู่บน CanvasLayer ใต้ HUD/กล่องข้อความ
## - แสงเทียน/โคมไฟกะพริบตามจุด Light Positions (พิกัดในภาพห้อง) สีตาม Light Colors
## - ฝุ่นลอยช้า ๆ ทั่วพื้นที่ Dust Area
## ปรับค่าในหน้า Inspector ได้ทั้งหมด

@export var darkness := Color(0.56, 0.52, 0.68)
@export var vignette_strength := 0.6
@export var light_positions := PackedVector2Array()
@export var light_colors := PackedColorArray()  ## เว้นว่าง = สีเทียนส้ม
@export var light_energy := 0.9
@export var light_radius := 260.0
@export var dust_area := Rect2(80, 300, 1100, 750)
@export var dust_amount := 60

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.6;
uniform vec4 tint : source_color = vec4(0.02, 0.0, 0.05, 1.0);
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 0.8)) * 1.55;
	COLOR = vec4(tint.rgb, smoothstep(0.3, 1.0, d) * strength);
}
"""

var _lights: Array[PointLight2D] = []
var _base_energy: Array[float] = []
var _t := 0.0

func _ready() -> void:
	var cm := CanvasModulate.new()
	cm.color = darkness
	add_child(cm)
	_make_vignette()
	_make_lights()
	_make_dust()

func _make_vignette() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	mat.shader = sh
	mat.set_shader_parameter("strength", vignette_strength)
	rect.material = mat
	layer.add_child(rect)

func _light_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	return tex

func _make_lights() -> void:
	var tex := _light_texture()
	for i in light_positions.size():
		var l := PointLight2D.new()
		l.texture = tex
		l.texture_scale = light_radius * 2.0 / 256.0
		l.position = light_positions[i]
		l.color = light_colors[i] if i < light_colors.size() else Color(1.0, 0.68, 0.38)
		l.energy = light_energy
		add_child(l)
		_lights.append(l)
		_base_energy.append(light_energy)

func _make_dust() -> void:
	var p := CPUParticles2D.new()
	p.position = dust_area.get_center()
	p.amount = dust_amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = dust_area.size / 2.0
	p.direction = Vector2(0.3, -1)
	p.spread = 60.0
	p.gravity = Vector2(0, -3)
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 10.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.92, 0.8, 0))
	ramp.set_color(1, Color(1, 0.92, 0.8, 0))
	ramp.add_point(0.5, Color(1, 0.92, 0.8, 0.45))
	p.color_ramp = ramp
	p.z_index = 2
	add_child(p)

func _process(delta: float) -> void:
	_t += delta
	for i in _lights.size():
		var k := float(i) * 1.7
		var flick := sin(_t * 7.0 + k) * 0.06 + sin(_t * 13.0 + k * 2.3) * 0.04 + randf_range(-0.03, 0.03)
		_lights[i].energy = _base_energy[i] * (1.0 + flick)
