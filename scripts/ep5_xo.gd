extends CanvasLayer
## มินิเกม XO กับอลิซ วิลต์เชอร์ (ep5 ห้องที่ 3)
## ผู้เล่นเป็น X เริ่มก่อนทุกตา ลูกศรเลือกช่อง E วาง Esc ลุกจากโต๊ะ
## ตาแรกเธอไม่พลาดเลย จากนั้นเผลอบ่อยขึ้นทุกตาที่ผู้เล่นแพ้หรือเสมอ จึงชนะได้จริงเสมอ
## บทพูดอยู่ใน data/ep5.json: xo_lose, xo_draw, xo_win

signal closed(won: bool)

const DATA := "res://data/ep5.json"
const FACE := "res://player/manner/wiltshire_%s.png"
const LINES := [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
const INK := Color(0.1, 0.08, 0.13)
const RED := Color(0.72, 0.1, 0.2)
const BLUE := Color(0.2, 0.32, 0.62)
const CELL := 112.0
const BOARD := Vector2(626, 270)
const SLIP_START := 0.0
const SLIP_STEP := 0.12
const SLIP_MAX := 0.7

var cells: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0]  # 0 ว่าง 1 ผู้เล่น 2 เธอ
var at := 4
var tries := 0
var my_turn := true
var busy := false
var win_line: Array = []
var rng := RandomNumberGenerator.new()

var _age: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _line_age := 0.0
var _clock := 0.0
var _text: Dictionary = {}
var _paper: Control
var _face: TextureRect

func _ready() -> void:
	layer = 60
	rng.randomize()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if parsed is Dictionary:
		_text = parsed
	var white := ColorRect.new()
	white.set_anchors_preset(Control.PRESET_FULL_RECT)
	white.color = Color(0.965, 0.96, 0.975)
	add_child(white)
	_face = TextureRect.new()
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.position = Vector2(10, 110)
	_face.size = Vector2(320, 410)
	add_child(_face)
	_paper = Control.new()
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_paper)
	add_child(_paper)
	_look("blank")

func _process(delta: float) -> void:
	_clock += delta
	for i in 9:
		if cells[i] != 0:
			_age[i] += delta
	if not win_line.is_empty():
		_line_age += delta
	# กล่องข้อความมีรูปของเธอตรงที่เดียวกันอยู่แล้ว
	_face.visible = not DialogueBox.active
	_paper.queue_redraw()

func _look(face: String) -> void:
	_face.texture = load(FACE % face)

# ------------------------------------------------------------------ กติกา

static func winner(b: Array[int]) -> int:
	for l in LINES:
		if b[l[0]] != 0 and b[l[0]] == b[l[1]] and b[l[1]] == b[l[2]]:
			return b[l[0]]
	return 0

static func free_cells(b: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for i in 9:
		if b[i] == 0:
			out.append(i)
	return out

static var _seen: Dictionary = {}  # กระดานที่เคยคิดแล้ว ไม่ต้องคิดซ้ำ

## คะแนนในมุมของเธอ: ชนะเร็วดีกว่าชนะช้า
static func score(b: Array[int], her_move: bool, depth: int) -> int:
	var w := winner(b)
	if w == 2: return 10 - depth
	if w == 1: return depth - 10
	var free := free_cells(b)
	if free.is_empty(): return 0
	var key := str(b)
	if _seen.has(key): return _seen[key]
	var best := -99 if her_move else 99
	for i in free:
		b[i] = 2 if her_move else 1
		var s := score(b, not her_move, depth + 1)
		b[i] = 0
		best = maxi(best, s) if her_move else mini(best, s)
	_seen[key] = best
	return best

func slip_chance() -> float:
	return minf(SLIP_START + SLIP_STEP * tries, SLIP_MAX)

func her_choice() -> int:
	var free := free_cells(cells)
	var best: Array[int] = []
	var worse: Array[int] = []
	var top := -99
	var points := {}
	for i in free:
		cells[i] = 2
		points[i] = score(cells, false, 1)
		cells[i] = 0
		top = maxi(top, points[i])
	for i in free:
		if points[i] == top: best.append(i)
		else: worse.append(i)
	if not worse.is_empty() and rng.randf() < slip_chance():
		return worse[rng.randi() % worse.size()]
	return best[rng.randi() % best.size()]

# ------------------------------------------------------------------ การเล่น

func place(i: int) -> void:
	if busy or not my_turn or cells[i] != 0:
		AudioManager.play_sfx("ui_error")
		return
	_put(i, 1)
	my_turn = false
	if _over():
		return
	busy = true
	_look("annoyed" if _threat(1) else "blank")
	await get_tree().create_timer(rng.randf_range(0.55, 0.95)).timeout
	if not is_inside_tree():
		return
	_put(her_choice(), 2)
	busy = false
	if _over():
		return
	_look("smile" if _threat(2) else "blank")
	my_turn = true

func _put(i: int, who: int) -> void:
	cells[i] = who
	_age[i] = 0.0
	AudioManager.play_sfx("ui_confirm" if who == 1 else "ui_move")

## มีสองช่องเรียงแล้วช่องที่สามยังว่าง
func _threat(who: int) -> bool:
	for l in LINES:
		var mine := 0
		var open := 0
		for i in l:
			if cells[i] == who: mine += 1
			elif cells[i] == 0: open += 1
		if mine == 2 and open == 1:
			return true
	return false

func _over() -> bool:
	var w := winner(cells)
	if w == 0 and not free_cells(cells).is_empty():
		return false
	for l in LINES:
		if w != 0 and cells[l[0]] == w and cells[l[1]] == w and cells[l[2]] == w:
			win_line = l
			break
	_end(w)
	return true

func _end(w: int) -> void:
	busy = true
	my_turn = false
	_line_age = 0.0
	_look("shock" if w == 1 else "smile" if w == 2 else "annoyed")
	if w == 1:
		AudioManager.play_sfx("item_get")
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree():
		return
	await DialogueBox.play_blocks(_text.get("xo_win" if w == 1 else "xo_lose" if w == 2 else "xo_draw", []))
	if not is_inside_tree():
		return
	if w == 1:
		closed.emit(true)
		return
	tries += 1
	restart()

func restart() -> void:
	for i in 9:
		cells[i] = 0
		_age[i] = 0.0
	win_line = []
	at = 4
	busy = false
	my_turn = true
	_look("blank")

func _input(event: InputEvent) -> void:
	if DialogueBox.active or not (event is InputEventKey or event is InputEventJoypadButton):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed():
		return
	if (event.is_action_pressed("ui_left") or event.is_action_pressed("move_left")): _move(-1, 0)
	elif (event.is_action_pressed("ui_right") or event.is_action_pressed("move_right")): _move(1, 0)
	elif (event.is_action_pressed("ui_up") or event.is_action_pressed("move_up")): _move(0, -1)
	elif (event.is_action_pressed("ui_down") or event.is_action_pressed("move_down")): _move(0, 1)
	elif event.is_echo() or busy: return
	elif event.is_action_pressed("ui_cancel"):
		busy = true
		AudioManager.play_sfx("ui_back")
		closed.emit(false)
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		place(at)

func _move(x: int, y: int) -> void:
	at = posmod(at % 3 + x, 3) + posmod(at / 3 + y, 3) * 3
	AudioManager.play_sfx("ui_move")

# ------------------------------------------------------------------ วาดด้วยลายเส้นดินสอที่สั่นเบา ๆ

func _mid(i: int) -> Vector2:
	return BOARD + Vector2(i % 3 - 1, i / 3 - 1) * CELL

## เส้นมือ: seed เปลี่ยน 5 ครั้งต่อวินาที เส้นจึงขยับเหมือนการ์ตูนวาดมือ
func _stroke(points: PackedVector2Array, seed_no: int, part: float, color: Color, width: float) -> void:
	var beat := int(_clock * 5.0) % 3
	var out := PackedVector2Array()
	var n := points.size()
	var last := (n - 1) * clampf(part, 0.0, 1.0)
	for k in n:
		if k > last and k > 0:
			var f := last - floorf(last)
			if f > 0.0 and out.size() > 0:
				out.append(points[k - 1].lerp(points[k], f))
			break
		var h := float(hash(Vector3i(seed_no, k, beat)) % 1000) / 1000.0
		var h2 := float(hash(Vector3i(seed_no + 77, k, beat)) % 1000) / 1000.0
		out.append(points[k] + Vector2(h - 0.5, h2 - 0.5) * 2.6)
	if out.size() < 2:
		return
	_paper.draw_polyline(out, color, width, true)
	_paper.draw_circle(out[0], width * 0.5, color)
	_paper.draw_circle(out[out.size() - 1], width * 0.5, color)

func _path(a: Vector2, b: Vector2, bend := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var side := (b - a).orthogonal().normalized() * bend
	for k in 9:
		var t := k / 8.0
		out.append(a.lerp(b, t) + side * sin(t * PI))
	return out

func _draw_paper() -> void:
	var c := _paper
	var view := c.get_viewport_rect().size
	# ขอบดำของห้องสีขาว
	for k in 5:
		c.draw_rect(Rect2(Vector2.ONE * k * 3.0, view - Vector2.ONE * k * 6.0), Color(0, 0, 0, 0.9 - k * 0.2), false, 3.0)
	# โต๊ะ: บังชายกระโปรงให้ดูเหมือนเธอนั่งอยู่หลังโต๊ะ
	c.draw_rect(Rect2(15, 470, view.x - 30, view.y - 485), Color(0.9, 0.89, 0.925))
	_stroke(_path(Vector2(15, 470), Vector2(view.x - 15, 470), 2.0), 5, 1.0, INK, 4.0)
	var half := CELL * 1.5
	for k in 2:
		var o := (k - 0.5) * CELL
		_stroke(_path(BOARD + Vector2(o, -half), BOARD + Vector2(o, half), 4.0 - k * 7.0), 10 + k, 1.0, INK, 5.0)
		_stroke(_path(BOARD + Vector2(-half, o), BOARD + Vector2(half, o), k * 7.0 - 4.0), 20 + k, 1.0, INK, 5.0)
	if my_turn and not busy and not DialogueBox.active:
		var pulse := 0.10 + 0.05 * sin(_clock * 4.0)
		var box := Rect2(_mid(at) - Vector2.ONE * CELL * 0.42, Vector2.ONE * CELL * 0.84)
		c.draw_rect(box, Color(BLUE, pulse))
		c.draw_rect(box, Color(BLUE, 0.75), false, 2.0)
		if cells[at] == 0:
			_mark(at, 1, 9.0, Color(BLUE, 0.22))
	for i in 9:
		if cells[i] != 0:
			_mark(i, cells[i], _age[i], BLUE if cells[i] == 1 else RED)
	if not win_line.is_empty():
		var a := _mid(win_line[0])
		var b := _mid(win_line[2])
		var way := (b - a).normalized() * CELL * 0.36
		_stroke(_path(a - way, b + way, 5.0), 60, _line_age * 2.6, INK, 6.0)
	var font := c.get_theme_default_font()
	if DialogueBox.active:
		return
	var head := "ตาของเธอ (X)" if my_turn else "อลิซ วิลต์เชอร์กำลังคิด..." if busy and win_line.is_empty() and not free_cells(cells).is_empty() else ""
	c.draw_string(font, Vector2(BOARD.x - 200, 72), head, HORIZONTAL_ALIGNMENT_CENTER, 400, 20, INK)
	c.draw_string(font, Vector2(BOARD.x - 200, 504), "ลูกศร เลือกช่อง     E วาง     Esc ลุกจากโต๊ะ", HORIZONTAL_ALIGNMENT_CENTER, 400, 14, Color(INK, 0.6))

func _mark(i: int, who: int, age: float, color: Color) -> void:
	var m := _mid(i)
	var r := CELL * 0.27
	if who == 1:
		_stroke(_path(m + Vector2(-r, -r), m + Vector2(r, r), 3.0), 100 + i, age * 7.0, color, 7.0)
		if age > 0.14:
			_stroke(_path(m + Vector2(r, -r), m + Vector2(-r, r), -3.0), 120 + i, (age - 0.14) * 7.0, color, 7.0)
		return
	var ring := PackedVector2Array()
	for k in 25:
		var t := -PI * 0.6 + TAU * 1.04 * k / 24.0
		ring.append(m + Vector2(cos(t) * r * 1.08, sin(t) * r))
	_stroke(ring, 140 + i, age * 3.6, color, 7.0)
