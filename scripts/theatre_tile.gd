extends Node2D
## พื้นที่เรืองแสงบนเวที (ข้าวหลามตัดแนวเฉียงเดียวกับพื้นห้อง)

const HALF := Vector2(56, 28)
const GLOW := Color(1.0, 0.86, 0.45)
const GOOD := Color(0.98, 0.98, 0.9)

var _life := 1.0  # เวลาที่เหลือ 1 -> 0
var _clock := 0.0
var _hit := false

func _ready() -> void:
	var paint := CanvasItemMaterial.new()
	paint.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	paint.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = paint
	hide()

func light(at: Vector2) -> void:
	position = at
	modulate = Color.WHITE
	_life = 1.0
	_hit = false
	show()
	queue_redraw()

func covers(point: Vector2) -> bool:
	var d := (point - position).abs() / HALF
	return d.x + d.y < 1.1

func set_life(left: float) -> void:
	_life = clampf(left, 0.0, 1.0)

func finish(good: bool) -> void:
	_hit = good
	queue_redraw()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.35 if good else 0.6)
	tween.tween_callback(hide)

func _process(delta: float) -> void:
	if visible:
		_clock += delta
		queue_redraw()

func _diamond(k: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0, -HALF.y) * k, Vector2(HALF.x, 0) * k, Vector2(0, HALF.y) * k, Vector2(-HALF.x, 0) * k])

func _draw() -> void:
	var color := GOOD if _hit else GLOW
	var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
	draw_colored_polygon(_diamond(1.35), Color(color, 0.1 + 0.05 * pulse))
	draw_colored_polygon(_diamond(1.0), Color(color, 0.62 if _hit else 0.28 + 0.12 * pulse))
	if not _hit and _life > 0.0:  # ข้างในหดลงตามเวลาที่เหลือ
		draw_colored_polygon(_diamond(_life), Color(color, 0.24))
	var rim := _diamond(1.0)
	rim.append(rim[0])
	draw_polyline(rim, Color(color, 0.9), 3.5)
