extends Control
## วงจังหวะในฉากต่อสู้: วงใหญ่หดเข้าหาวงเป้า กด E ตอนสองวงทับกันพอดี
## ใช้งาน: add_child(ring) ตั้ง global_position ที่จุดกลาง แล้ว ring.begin(วินาที)
## กดได้ครั้งเดียว ไม่กดก็ไม่เสียอะไร  hit = true เมื่อกดทันจังหวะ

## กดก่อนวงทับกันได้กี่วินาที และช้าได้กี่วินาที
const EARLY := 0.2
const LATE := 0.07
const START_RADIUS := 84.0
const GOLD := Color(1.0, 0.82, 0.38)
const WHITE := Color(1, 1, 1)
const MISS := Color(0.5, 0.48, 0.58)

var hit := false
var pressed := false
var target_radius := 27.0

var _length := 0.7
var _time := 0.0
var _fade := 0.0

func begin(length: float) -> void:
	_length = maxf(0.1, length)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if pressed or _time > _length + LATE:
		_fade += delta
		if _fade > 0.3:
			queue_free()
	queue_redraw()

## กด 1 ครั้ง คืนค่า true ถ้าตรงจังหวะ
func press() -> bool:
	if pressed:
		return hit
	pressed = true
	hit = _time >= _length - EARLY and _time <= _length + LATE
	queue_redraw()
	return hit

func _draw() -> void:
	var a := clampf(1.0 - _fade / 0.3, 0.0, 1.0)
	var k := clampf(_time / _length, 0.0, 1.0)
	var in_window := _time >= _length - EARLY and _time <= _length + LATE
	var target_col := GOLD if in_window or hit else WHITE
	if pressed and not hit:
		target_col = MISS
	draw_circle(Vector2.ZERO, target_radius, Color(0.05, 0.03, 0.1, 0.55 * a))
	draw_arc(Vector2.ZERO, target_radius, 0.0, TAU, 40, Color(0, 0, 0, 0.8 * a), 7.0)
	draw_arc(Vector2.ZERO, target_radius, 0.0, TAU, 40, Color(target_col, a), 3.5)
	if hit:
		draw_arc(Vector2.ZERO, target_radius + _fade * 110.0, 0.0, TAU, 40, Color(GOLD, a), 5.0)
	elif not pressed:
		var r := lerpf(START_RADIUS, target_radius, k)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(0, 0, 0, 0.6 * a), 6.0)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(target_col, a), 3.0)
	var font := get_theme_default_font()
	draw_string(font, Vector2(-20, 8), "E", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color(target_col, a))
