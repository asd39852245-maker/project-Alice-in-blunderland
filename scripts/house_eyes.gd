extends Node2D
## ดวงตาบนพื้นเขาวงกต ลืมขึ้นมามองคนที่ยืนอยู่ เหลือบไปทางหนึ่งก่อนหลับหายไป
## eyes.png: ช่อง 0-2 กำลังลืม ช่อง 3-11 มองซ้าย กลาง ขวา แถวละแนวสายตา (บน กลาง ล่าง)

const TEX := preload("res://assets/props/house/eyes.png")
const CELL := Vector2(18, 12)
const SCALE := 2.6
const STAY := 3.4

var target := Vector2.ZERO  # มองใคร
var hint := Vector2.ZERO  # ก่อนหลับ เหลือบไปทางนี้
var _eyes: Array = []
var _t := -1.0

func open_eyes(count: int, at: Vector2, way: Vector2) -> void:
	target = at
	hint = way
	_eyes.clear()
	var tries := 0
	while _eyes.size() < count and tries < count * 12:
		tries += 1
		var u := randf_range(34.0, 286.0)
		var v := randf_range(34.0, 286.0)
		var spot := Vector2(702.0 + 2.0 * (u - v), 476.0 + 0.96 * (u + v))
		if spot.distance_to(at) < 46.0:
			continue
		if _eyes.any(func(eye: Dictionary) -> bool: return absf(eye.at.x - spot.x) < 50.0 and absf(eye.at.y - spot.y) < 30.0):
			continue
		_eyes.append({"at": spot, "delay": randf_range(0.0, 0.7), "size": randf_range(0.8, 1.2)})
	_t = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if _t > STAY + 1.0:
		_t = -1.0
	queue_redraw()

func _draw() -> void:
	if _t < 0.0:
		return
	for eye: Dictionary in _eyes:
		var t: float = _t - eye.delay
		var left: float = STAY + eye.delay * 0.4 - _t
		if t < 0.0 or left < 0.0:
			continue
		var cell := 0
		var lid := minf(t, left)
		if lid < 0.24:
			cell = int(lid / 0.08)
		else:
			var look := ((hint if left < 1.3 else target) - Vector2(eye.at)).normalized()
			cell = 3 + (0 if look.x < -0.4 else 2 if look.x > 0.4 else 1) + 3 * (0 if look.y < -0.45 else 2 if look.y > 0.45 else 1)
		var size: Vector2 = CELL * SCALE * float(eye.size)
		draw_texture_rect_region(TEX, Rect2(Vector2(eye.at) - size / 2.0, size), Rect2(Vector2(cell * CELL.x, 0), CELL))
