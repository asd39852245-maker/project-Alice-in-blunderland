extends Node2D
## ผู้ชมใส่หน้ากากในโรงละคร วาดรวมในโหนดเดียว อยู่ระหว่างผนังกับราวที่นั่ง
## audience.png: แถว = คน (8 แบบ) ช่อง = หน้ากาก 0 ยิ้ม 1 หัวเราะ 2 เบะปาก

enum Mood { SMILE, LAUGH, FROWN }

const SHEET := preload("res://assets/props/theatre/audience.png")
const CLAP := preload("res://assets/props/theatre/audience_clap.png")  # ยืนปรบมือ หน้าละ 2 ช่อง: มือชิด มือแยก
const HAT_MAN := preload("res://assets/props/theatre/hat_man.png")
const CELL := Vector2(22, 28)
const LOOKS := 8
const PIXEL := 3.5  # ขนาดพิกเซลเดียวกับอลิซ
## ความมืดของแต่ละชั้น ล่างสุดได้แสงจากเวทีมากที่สุด
const TIERS: Array[Color] = [Color(1, 1, 1), Color(0.8, 0.76, 0.88), Color(0.6, 0.55, 0.72)]
const REACH := 7.0  # ลุกสูงสุดกี่พิกเซลก่อนเท้าลอยพ้นราว
const RAIL_BOTTOM := 114.0  # ขอบล่างราวของแถวถัดขึ้นไป วัดจากเส้นพื้น
const CURTAIN := Vector2(667, 758)  # ม่านกลางอยู่หน้าสุดเสมอ
const HAT_X := 1110.0
const HAT_DIM := Color(2.3, 2.15, 2.7)  # เห็นเลือน ๆ ตั้งแต่แรก
const HAT_LIT := Color(3.4, 3.2, 3.9)  # ตอนที่คนอื่นลุกไปหมดแล้ว

var mood := Mood.SMILE
var bounce := 2.0  # พิกเซลของตัวละคร 0 = นั่งนิ่ง
var tempo := 1.0
var standing := 0.0  # พิกเซลที่ลุกขึ้นจากที่นั่ง

var _seats: Array[Dictionary] = []
var _clock := 0.0
var _shown := -1
var _over := Node2D.new()  # หัวแถวหน้าต้องบังราวของแถวหลัง ราวเป็นภาพเดียวจึงวาดหัวซ้ำทับ

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.name = "Heads"
	_over.z_index = 2
	_over.draw.connect(_draw_heads)
	add_child(_over)
	# ชั้นบนอยู่ไกลสุด วาดก่อน
	for tier: int in [2, 1, 0]:
		var lift := 22.0 + tier * 102.0 + 10.0
		for i in 6:
			var left := 640.0 - i * 92.0 - (tier % 2) * 30.0
			if left > 150.0:
				_seat(Vector2(left, 736.0 - (left - 112.0) * 0.4416 - lift), tier)
			var right := 788.0 + i * 92.0 + (tier % 2) * 30.0
			if right < (1000.0 if tier == 1 else 1270.0):
				_seat(Vector2(right, 484.0 + (right - 750.0) * 0.418 - lift), tier)
	# ชายใส่หมวกนั่งแถวกลางทางขวา ที่ข้างเขาว่าง กลางเวทีมองเห็นเขาได้ตลอดการแสดง
	_seat(Vector2(HAT_X, 484.0 + (HAT_X - 750.0) * 0.418 - 134.0), 1)
	_seats[-1]["hat"] = true
	_place_hat_man()

func _seat(at: Vector2, tier: int) -> void:
	var n := _seats.size()
	_seats.append({"at": at, "tier": tier, "look": (n * 5 + tier * 3) % LOOKS, "beat": fmod(n * 0.37, 1.0), "gone": false, "hat": false})

func seat_count() -> int:
	return _seats.size()

func hat_seat() -> Vector2:
	for seat in _seats:
		if seat["hat"]:
			return seat["at"]
	return Vector2.ZERO

## คนใส่หมวกไม่ขยับ ไม่รับแสงห้อง (ห้องมืดจนเสื้อดำหายไปทั้งตัว)
func _place_hat_man() -> void:
	var pale := CanvasItemMaterial.new()
	pale.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var man := Sprite2D.new()
	man.name = "HatMan"
	man.texture = HAT_MAN
	man.material = pale
	man.scale = Vector2.ONE * PIXEL
	man.centered = false
	man.position = hat_seat() - Vector2(CELL.x / 2.0, CELL.y) * PIXEL
	man.modulate = HAT_DIM
	man.show_behind_parent = true  # คนแถวหน้าที่เด้งขึ้นมาต้องบังเขา
	add_child(man)

## แสงซีด ๆ ให้เห็นเขาชัดตอนที่คนอื่นลุกไปหมดแล้ว
func reveal_hat() -> void:
	create_tween().tween_property(get_node("HatMan"), "modulate", HAT_LIT, 1.4)

func set_mood(to: Mood, jump := 2.0, speed := 1.0) -> void:
	mood = to
	bounce = jump
	tempo = speed
	_redraw()

## ทั้งโรงลุกขึ้นยืนปรบมือ
func stand_up() -> void:
	create_tween().tween_property(self, "standing", 5.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func empty() -> void:
	for seat in _seats:
		seat["gone"] = true
	(get_node("HatMan") as CanvasItem).hide()
	_redraw()

## ที่นั่งว่างลงทีละคน คนใส่หมวกลุกทีหลังสุด
func leave(seconds: float) -> void:
	var order := range(_seats.size())
	order.shuffle()
	for i: int in order:
		if _seats[i]["hat"]:
			continue
		_seats[i]["gone"] = true
		_redraw()
		await get_tree().create_timer(seconds / _seats.size()).timeout
		if not is_inside_tree():
			return

func _process(delta: float) -> void:
	if bounce <= 0.0:
		return
	_clock += delta * tempo
	var step := int(_clock * 10.0)
	if step != _shown:
		_shown = step
		_redraw()

func _redraw() -> void:
	queue_redraw()
	_over.queue_redraw()

func _lift(seat: Dictionary) -> float:
	var up := roundf(maxf(0.0, sin((_clock * 1.6 + float(seat["beat"])) * TAU)) * minf(bounce, REACH - standing)) * PIXEL if bounce > 0.0 else 0.0
	return up + roundf(standing) * PIXEL

## เส้นพื้นของผนังที่ตำแหน่ง x
func _floor_line(x: float) -> float:
	return 736.0 - (x - 112.0) * 0.4416 if x < 712.0 else 484.0 + (x - 750.0) * 0.418

func _draw_heads() -> void:
	for seat in _seats:
		if seat["hat"] or seat["gone"]:
			continue
		var tier := int(seat["tier"])
		var corner: Vector2 = seat["at"] - Vector2(CELL.x / 2.0 * PIXEL, CELL.y * PIXEL + _lift(seat))
		for i in int(CELL.x):
			var x := corner.x + i * PIXEL
			if x + PIXEL > CURTAIN.x and x < CURTAIN.y:
				continue
			var rows := ceilf((_floor_line(x) - RAIL_BOTTOM - tier * 102.0 - corner.y) / PIXEL)
			if rows <= 0.0:
				continue
			rows = minf(rows, CELL.y)
			_over.draw_texture_rect_region(_sheet(), Rect2(x, corner.y, PIXEL, rows * PIXEL), Rect2(_cell(seat) + Vector2(i, 0), Vector2(1, rows)), TIERS[tier])

func _draw() -> void:
	for seat in _seats:
		var art := CELL * PIXEL
		var at: Vector2 = seat["at"]
		if seat["hat"]:
			continue  # เป็นโหนดแยก
		if seat["gone"]:
			continue
		var up := _lift(seat)
		draw_texture_rect_region(_sheet(), Rect2(at - Vector2(art.x / 2.0, art.y + up), art), Rect2(_cell(seat), CELL), TIERS[seat["tier"]])

func _sheet() -> Texture2D:
	return CLAP if standing > 0.0 else SHEET

## ช่องภาพของคนนี้ตอนนี้ ตอนยืนมือชิดแล้วแยกตามจังหวะของแต่ละคน
func _cell(seat: Dictionary) -> Vector2:
	var column := int(mood)
	if standing > 0.0:
		column = column * 2 + (0 if fmod(_clock * 2.6 + float(seat["beat"]), 1.0) < 0.45 else 1)
	return Vector2(column * CELL.x, int(seat["look"]) * CELL.y)
