extends CanvasLayer
## แถบแรงของห้องนอน มี 2 แบบ
## - hold_work(): กด E ค้างเพื่อดันกล่อง ปล่อยเมื่อไรก็ได้ แถบไม่ลด เดินหนี = เลิกดัน
## - hold_door(): กด E รัว ๆ ดันประตูไว้จนครบเวลา แถบหมด = ประตูแง้มแล้วเริ่มดันใหม่ (ไม่มีแพ้)
## หยุดเองตอนเปิดเมนู

signal pushed_back  ## แถบหมด ประตูแง้มเข้ามา
signal shoved       ## คนข้างนอกกระแทกหนึ่งครั้ง

const WIDTH := 320.0
const GOOD := Color(0.93, 0.78, 0.45)
const BAD := Color(0.88, 0.27, 0.3)
const HOLD_SECONDS := 14.0
const SHOVE_EVERY := 2.6
const SHOVE_SECONDS := 0.7

var power := 0.0
var time_left := 0.0
var active := false

var _panel: Control
var _title: Label
var _fill: ColorRect

func _ready() -> void:
	layer = 91
	_panel = Control.new()
	_panel.name = "Panel"
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.offset_left = -WIDTH / 2.0
	_panel.offset_right = WIDTH / 2.0
	_panel.offset_top = -52.0
	_panel.offset_bottom = -36.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	for part: Array in [[Color(0.75, 0.68, 0.9), -3.0], [Color(0.07, 0.05, 0.12), -1.0]]:
		var rect := ColorRect.new()
		rect.color = part[0]
		rect.position = Vector2(part[1], part[1])
		rect.size = Vector2(WIDTH, 16.0) - Vector2(part[1], part[1]) * 2.0
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(rect)
	_fill = ColorRect.new()
	_fill.name = "Fill"
	_fill.size = Vector2(0.0, 16.0)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_fill)
	_title = Label.new()
	_title.name = "Title"
	_title.position = Vector2(-140.0, -34.0)
	_title.size = Vector2(WIDTH + 280.0, 26.0)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 17)
	_title.add_theme_color_override("font_outline_color", Color.BLACK)
	_title.add_theme_constant_override("outline_size", 6)
	_panel.add_child(_title)
	_panel.hide()

func _show_bar(text: String) -> void:
	_title.text = text
	_panel.show()
	_draw_fill()

func _draw_fill() -> void:
	_fill.size.x = WIDTH * clampf(power, 0.0, 1.0)
	_fill.color = BAD.lerp(GOOD, clampf(power * 2.0 - 0.3, 0.0, 1.0))

## คืนค่าความคืบหน้า 0-1 (1 = เสร็จ) เริ่มต่อจาก start ได้
func hold_work(text: String, start: float, seconds: float, player: CharacterBody2D, ears: Node) -> float:
	power = start
	active = true
	_show_bar(text)
	while power < 1.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return power
		if get_tree().paused:
			continue
		if player.velocity.length() > 5.0 or not ears.is_active():
			break
		var pressing := Input.is_action_pressed("interact") and not DialogueBox.active
		ears.working = pressing
		if pressing:
			power += get_process_delta_time() / seconds
			_draw_fill()
	ears.working = false
	active = false
	_panel.hide()
	return minf(power, 1.0)

## drain = แรงที่ลดต่อวินาที, tap = แรงที่ได้ต่อการกดหนึ่งครั้ง
func hold_door(text: String, drain: float, tap: float) -> void:
	power = 0.6
	time_left = HOLD_SECONDS
	active = true
	_show_bar(text)
	var next_shove := 1.4
	var shove_left := 0.0
	while time_left > 0.0:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if get_tree().paused:
			continue
		var delta := get_process_delta_time()
		time_left -= delta
		next_shove -= delta
		if next_shove <= 0.0:
			next_shove = SHOVE_EVERY
			shove_left = SHOVE_SECONDS
			shoved.emit()
		shove_left -= delta
		power -= (drain + (0.35 if shove_left > 0.0 else 0.0)) * delta
		if Input.is_action_just_pressed("interact"):
			power = minf(power + tap, 1.0)
		if power <= 0.0:
			power = 0.45
			time_left = minf(time_left + 2.0, HOLD_SECONDS)
			drain *= 0.8  # พลาดแล้วเบาลงให้เอง
			pushed_back.emit()
		_draw_fill()
	active = false
	_panel.hide()
