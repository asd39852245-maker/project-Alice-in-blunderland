extends Node2D
## ผู้ชมใส่หน้ากากในโรงละคร วาดรวมในโหนดเดียว อยู่ระหว่างผนังกับราวที่นั่ง
## audience.png: แถว = คน (8 แบบ) ช่อง = หน้ากาก 0 ยิ้ม 1 หัวเราะ 2 เบะปาก

enum Mood { SMILE, LAUGH, FROWN }

const SHEET := preload("res://assets/props/theatre/audience.png")
const HAT_MAN := preload("res://assets/props/theatre/hat_man.png")
const CELL := Vector2(22, 28)
const LOOKS := 8
const PIXEL := 3.5  # ขนาดพิกเซลเดียวกับอลิซ
## ความมืดของแต่ละชั้น ล่างสุดได้แสงจากเวทีมากที่สุด
const TIERS: Array[Color] = [Color(1, 1, 1), Color(0.8, 0.76, 0.88), Color(0.6, 0.55, 0.72)]
const HAT_X := 1110.0
const HAT_DIM := Color(2.3, 2.15, 2.7)  # เห็นเลือน ๆ ตั้งแต่แรก
const HAT_LIT := Color(3.4, 3.2, 3.9)  # ตอนที่คนอื่นลุกไปหมดแล้ว

var mood := Mood.SMILE
var bounce := 2.0  # พิกเซลของตัวละคร 0 = นั่งนิ่ง
var tempo := 1.0

var _seats: Array[Dictionary] = []
var _clock := 0.0
var _shown := -1

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	queue_redraw()

func empty() -> void:
	for seat in _seats:
		seat["gone"] = true
	(get_node("HatMan") as CanvasItem).hide()
	queue_redraw()

## ที่นั่งว่างลงทีละคน คนใส่หมวกลุกทีหลังสุด
func leave(seconds: float) -> void:
	var order := range(_seats.size())
	order.shuffle()
	for i: int in order:
		if _seats[i]["hat"]:
			continue
		_seats[i]["gone"] = true
		queue_redraw()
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
		queue_redraw()

func _draw() -> void:
	for seat in _seats:
		var art := CELL * PIXEL
		var at: Vector2 = seat["at"]
		if seat["hat"]:
			continue  # เป็นโหนดแยก
		if seat["gone"]:
			continue
		var up := roundf(maxf(0.0, sin((_clock * 1.6 + float(seat["beat"])) * TAU)) * bounce) * PIXEL if bounce > 0.0 else 0.0
		var from := Rect2(Vector2(mood * CELL.x, int(seat["look"]) * CELL.y), CELL)
		draw_texture_rect_region(SHEET, Rect2(at - Vector2(art.x / 2.0, art.y + up), art), from, TIERS[seat["tier"]])
