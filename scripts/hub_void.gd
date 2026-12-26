extends Node2D
## โพรงกระต่ายรอบห้องหมากรุก: หมอกม่วงไหลช้าๆ
## อยู่ใต้ภาพห้อง (checker_hall.png ตัดส่วนมืดนอกกำแพงเป็นโปร่งใสแล้ว)

const AREA := Rect2(-360, -70, 2122, 1262)
## สีหมอกคูณชดเชยความมืดของห้อง (CanvasModulate)
const MIST := """
shader_type canvas_item;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = (floor(UV * vec2(707.0, 420.0)) / 420.0 - vec2(0.842, 0.5)) * vec2(1.0, 1.55);
	float r = length(p);
	float a = atan(p.y, p.x) + TIME * 0.03 + r * 2.2;
	vec2 q = vec2(cos(a), sin(a)) * r * 5.0;
	float n = noise(q + vec2(0.0, -TIME * 0.05)) * 0.62 + noise(q * 2.3 + vec2(TIME * 0.07, 0.0)) * 0.38;
	float mist = floor(smoothstep(0.34, 0.86, n) * 7.0) / 7.0;
	COLOR = vec4(mix(vec3(0.035, 0.02, 0.07), vec3(0.34, 0.19, 0.52), mist), 1.0);
}
"""

func _ready() -> void:
	var mist := ColorRect.new()
	mist.position = AREA.position
	mist.size = AREA.size
	mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material_ := ShaderMaterial.new()
	material_.shader = Shader.new()
	material_.shader.code = MIST
	mist.material = material_
	add_child(mist)
