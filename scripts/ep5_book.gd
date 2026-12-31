extends CanvasLayer
## หน้าอ่านหนังสือ: กางสองหน้า ลูกศรซ้ายขวาหรือ E พลิกหน้า Esc ปิด
## data = {"title", "ink" (สีปก), "pages": [[ย่อหน้า, ...], ...]} แต่ละก้อนใน pages เริ่มหน้าใหม่เสมอ
## ย่อหน้าเป็นข้อความ หรือ {"date": "20/10"} = หัววันที่   ย่อหน้าที่ล้นขึ้นหน้าใหม่เอง

signal closed

const PAGE := Vector2(372, 420)
const SPREAD := Rect2(108, 48, 744, 420)
const PAD := Vector2(34, 30)
const SIZE := 15
const GAP := 11.0
const INK := Color(0.16, 0.13, 0.19)
const PAPER := Color(0.955, 0.945, 0.93)
const BREAKS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND

var spread := 0
var pages: Array = []  # แต่ละหน้า = [{"text", "date", "h"}]

var _title := ""
var _cover := Color(0.5, 0.1, 0.16)
var _paper: Control
var _age := 0.0
var _turn := 1.0

func _ready() -> void:
	layer = 97
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.04, 0.8)
	add_child(dim)
	_paper = Control.new()
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_book)
	add_child(_paper)

func open(data: Dictionary) -> void:
	_title = str(data.get("title", ""))
	_cover = Color(str(data.get("ink", "7a1c2a")))
	pages = [[{"title": _title, "h": 0.0}]]
	var font := _paper.get_theme_default_font()
	var width := PAGE.x - PAD.x * 2.0
	var room := PAGE.y - PAD.y * 2.0 - 18.0
	for chunk: Array in data.get("pages", []):
		var page: Array = []
		var used := 0.0
		for i in chunk.size():
			# ตัวตัดคำแบ่ง "อย่างงี้" ผิดที่ จึงกันไว้ด้วยตัวเชื่อมที่มองไม่เห็น
			var part: Dictionary = {"text": str(chunk[i]).replace("อย่างงี้", "อย่า\u2060งงี้"), "date": false}
			if chunk[i] is Dictionary:
				part = {"text": str(chunk[i].get("date", "")), "date": true}
			part["h"] = font.get_multiline_string_size(part["text"], HORIZONTAL_ALIGNMENT_LEFT, width, SIZE, -1, BREAKS).y
			# หัววันที่ต้องอยู่หน้าเดียวกับข้อความของวันนั้น
			var need: float = part["h"]
			if part["date"] and i + 1 < chunk.size():
				need += 4.0 + font.get_multiline_string_size(str(chunk[i + 1]), HORIZONTAL_ALIGNMENT_LEFT, width, SIZE, -1, BREAKS).y
			if not page.is_empty() and used + need > room:
				pages.append(page)
				page = []
				used = 0.0
			page.append(part)
			used += float(part["h"]) + (4.0 if part["date"] else GAP)
		if not page.is_empty():
			pages.append(page)

func last_spread() -> int:
	return (pages.size() - 1) / 2

func flip(step: int) -> void:
	var to := clampi(spread + step, 0, last_spread())
	if to == spread:
		return
	spread = to
	_turn = 0.0
	AudioManager.play_sfx("note_read")

func _process(delta: float) -> void:
	_age += delta
	_turn = minf(1.0, _turn + delta * 5.0)
	_paper.queue_redraw()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	get_viewport().set_input_as_handled()
	if _age < 0.3 or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_cancel"):
		_close()
	elif event.is_action("ui_left") or event.is_action("move_left"):
		flip(-1)
	elif event.is_action("ui_right") or event.is_action("move_right"):
		flip(1)
	elif event.is_action("interact") or event.is_action("ui_accept"):
		if spread == last_spread():
			_close()
		else:
			flip(1)

func _close() -> void:
	set_process_input(false)
	AudioManager.play_sfx("ui_back")
	closed.emit()

func _box(color: Color, radius: int, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.border_color = border
	box.set_border_width_all(width)
	return box

func _draw_book() -> void:
	var c := _paper
	var font := c.get_theme_default_font()
	c.draw_style_box(_box(_cover.darkened(0.35), 8, _cover.darkened(0.6), 2), SPREAD.grow(11))
	for i in 3:  # ขอบกระดาษซ้อนกัน
		c.draw_style_box(_box(PAPER.darkened(0.2 - i * 0.05), 3), SPREAD.grow_individual(6 - i * 2, 0, 6 - i * 2, 4 - i))
	c.draw_style_box(_box(PAPER, 3), SPREAD)
	var mid := SPREAD.get_center().x
	for i in 22:  # เงาตรงสันหนังสือ
		var a := 0.17 * pow(1.0 - i / 22.0, 2.0)
		c.draw_rect(Rect2(mid - i - 1, SPREAD.position.y, 1, SPREAD.size.y), Color(INK, a))
		c.draw_rect(Rect2(mid + i, SPREAD.position.y, 1, SPREAD.size.y), Color(INK, a))
	for side in 2:
		var n := spread * 2 + side
		if n < pages.size():
			_draw_page(font, pages[n], n, SPREAD.position + Vector2(PAGE.x * side, 0))
	var tip := "Esc ปิด" if last_spread() == 0 else "ลูกศร พลิกหน้า     E %s     Esc ปิด" % ("ปิด" if spread == last_spread() else "หน้าถัดไป")
	c.draw_string(font, Vector2(0, 508), tip, HORIZONTAL_ALIGNMENT_CENTER, 960, 14, Color(0.82, 0.77, 0.86))

func _draw_page(font: Font, page: Array, n: int, at: Vector2) -> void:
	var c := _paper
	var ink := Color(INK, _turn)
	var width := PAGE.x - PAD.x * 2.0
	if page[0].has("title"):
		var h := font.get_multiline_string_size(_title, HORIZONTAL_ALIGNMENT_CENTER, width, 24, -1, BREAKS).y
		var y := at.y + (PAGE.y - h) / 2.0
		c.draw_multiline_string(font, Vector2(at.x + PAD.x, y + font.get_ascent(24)), _title, HORIZONTAL_ALIGNMENT_CENTER, width, 24, -1, Color(_cover, _turn), BREAKS)
		for s in 2:
			var ly: float = [y - 22.0, y + h + 22.0][s]
			c.draw_line(Vector2(at.x + 110, ly), Vector2(at.x + PAGE.x - 110, ly), Color(_cover, _turn * 0.6), 1.5)
		return
	var y := at.y + PAD.y
	for part: Dictionary in page:
		var color := Color(_cover, _turn) if part["date"] else ink
		c.draw_multiline_string(font, Vector2(at.x + PAD.x, y + font.get_ascent(SIZE)), part["text"], HORIZONTAL_ALIGNMENT_LEFT, width, SIZE, -1, color, BREAKS)
		y += float(part["h"]) + (4.0 if part["date"] else GAP)
	c.draw_string(font, Vector2(at.x, at.y + PAGE.y - 14), str(n), HORIZONTAL_ALIGNMENT_CENTER, PAGE.x, 12, Color(INK, 0.5 * _turn))
