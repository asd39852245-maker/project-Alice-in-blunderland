extends CanvasLayer
## แป้นรหัสประตูห้องนอน: ลูกศรซ้ายขวาเลือกหลัก ขึ้นลงเปลี่ยนเลข หรือพิมพ์เลขได้เลย E ยืนยัน Esc ปิด

signal closed(opened: bool)

const CODE := [3, 9, 2, 7]
const GOLD := Color(0.86, 0.69, 0.42)
const SIZE := Vector2(400, 236)

var digits := [0, 0, 0, 0]
var at := 0
var _shake_left := 0.0
var _good := false
var _done := false
var _board: Control

func _ready() -> void:
	layer = 60
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.0, 0.05, 0.6)
	add_child(dim)
	_board = Control.new()
	_board.set_anchors_preset(Control.PRESET_CENTER)
	_board.draw.connect(_draw_board)
	add_child(_board)

func _process(delta: float) -> void:
	_shake_left = maxf(0.0, _shake_left - delta)
	_board.queue_redraw()

func _draw_board() -> void:
	var c := _board
	var push := sin(_shake_left * 60.0) * _shake_left * 24.0
	var box := Rect2(-SIZE / 2.0 + Vector2(push, 0), SIZE)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.09, 0.06, 0.14, 0.98)
	plate.border_color = GOLD.darkened(0.25)
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(14)
	plate.shadow_color = Color(0, 0, 0, 0.55)
	plate.shadow_size = 16
	c.draw_style_box(plate, box)
	var inner := StyleBoxFlat.new()
	inner.draw_center = false
	inner.border_color = Color(GOLD, 0.22)
	inner.set_border_width_all(1)
	inner.set_corner_radius_all(10)
	c.draw_style_box(inner, box.grow(-7))
	var font := c.get_theme_default_font()
	_text(font, "รหัสประตู", box.position + Vector2(0, 38), 18, Color(0.95, 0.89, 0.86))
	for i in 4:
		var cell := Rect2(box.position + Vector2(50 + i * 78, 68), Vector2(66, 84))
		var slot := StyleBoxFlat.new()
		slot.bg_color = Color(0.03, 0.02, 0.06)
		slot.border_color = Color(0.45, 0.9, 0.6) if _good else Color(0.85, 0.25, 0.3) if _shake_left > 0.0 else GOLD if i == at else Color(0.34, 0.27, 0.42)
		slot.set_border_width_all(3 if i == at and not _good else 2)
		slot.set_corner_radius_all(9)
		c.draw_style_box(slot, cell)
		var big := str(digits[i])
		var w := font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		c.draw_string(font, cell.position + Vector2((66 - w) / 2.0, 60), big, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.72, 0.78) if i == at else Color(0.86, 0.8, 0.88))
		if i == at and not _good:
			var mid := cell.position.x + 33.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(mid - 7, cell.position.y - 5), Vector2(mid + 7, cell.position.y - 5), Vector2(mid, cell.position.y - 13)]), GOLD)
			c.draw_colored_polygon(PackedVector2Array([Vector2(mid - 7, cell.end.y + 5), Vector2(mid + 7, cell.end.y + 5), Vector2(mid, cell.end.y + 13)]), GOLD)
	_text(font, "ลูกศร เลือกและเปลี่ยนเลข     E ยืนยัน     Esc ปิด", box.position + Vector2(0, 204), 13, Color(0.68, 0.6, 0.72))

func _text(font: Font, text: String, at_pos: Vector2, size: int, color: Color) -> void:
	_board.draw_string(font, at_pos, text, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, size, color)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	if _done or not event.is_pressed():
		return
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if key >= KEY_KP_0 and key <= KEY_KP_9:
			key = KEY_0 + key - KEY_KP_0
		if key >= KEY_0 and key <= KEY_9 and not event.is_echo():
			digits[at] = key - KEY_0
			at = mini(at + 1, 3)
			AudioManager.play_sfx("ui_move")
			return
	if event.is_action_pressed("ui_left"): _move(-1)
	elif event.is_action_pressed("ui_right"): _move(1)
	elif event.is_action_pressed("ui_up"): _turn(1)
	elif event.is_action_pressed("ui_down"): _turn(-1)
	elif event.is_echo(): return
	elif event.is_action_pressed("ui_cancel"):
		_done = true
		AudioManager.play_sfx("ui_back")
		closed.emit(false)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_check()

func _move(way: int) -> void:
	at = posmod(at + way, 4)
	AudioManager.play_sfx("ui_move")

func _turn(way: int) -> void:
	digits[at] = posmod(digits[at] + way, 10)
	AudioManager.play_sfx("ui_move")

func _check() -> void:
	if digits != CODE:
		_shake_left = 0.4
		AudioManager.play_sfx("ui_error")
		return
	_done = true
	_good = true
	AudioManager.play_sfx("item_get")
	await get_tree().create_timer(0.6).timeout
	if is_inside_tree():
		closed.emit(true)
