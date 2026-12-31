extends "res://scripts/interactable.gd"
## เด็กนักเรียนในด่านโรงเรียน (กด E ฟังประโยคสั้น ๆ ได้ บทอยู่ใน data/dialogues.json ชื่อ student_...)
## - ยืนหายใจและกะพริบตาเอง ขนาดพิกเซลและสีเท่าอลิซในห้องนั้น
## - ตอนกริ่งดัง ทุกคนหยุดนิ่งพร้อมกัน แล้วคนที่ยืนอยู่หันไปทางอลิซ
## - Look = แผ่นภาพ 3 เฟรม (ยืน, หายใจ, กะพริบตา) ใน assets/characters/students/
## - Seated = นั่งหันหลังบนเก้าอี้ที่วาดอยู่ในภาพพื้นหลัง ตำแหน่งโหนด = มุมซ้ายบนของพนักเก้าอี้ + (0, CHAIR_H)

const FRAME := Vector2(45, 48)
const FEET := 22.0  # จากกลางภาพถึงเท้า (พิกเซลของภาพ)
const SEAT := Vector2(39, -68)
const SEAT_HIPS := 18.0
const CHAIR_H := 124.0
## ส่วนของเก้าอี้ที่ต้องบังคนนั่ง (นับจากมุมซ้ายบนของพนัก)
const CHAIR_FRONT := [
	[Vector2(0, 0), Vector2(8, 0), Vector2(48, 20), Vector2(48, 60), Vector2(40, 64), Vector2(0, 44)],
	[Vector2(0, 40), Vector2(12, 48), Vector2(12, 108), Vector2(0, 104)],
	[Vector2(32, 58), Vector2(48, 58), Vector2(48, 124), Vector2(32, 124)],
	[Vector2(0, 58), Vector2(48, 78), Vector2(48, 88), Vector2(0, 68)],
]

@export var look: Texture2D
@export var seated := false
@export var face_left := false
@export var player_path := NodePath("../Player")
@export var bell_path := NodePath("../../SchoolBell")
@export var background_path := NodePath("../../Background")

@onready var sprite: Sprite2D = $Sprite

var _player: Node2D
var _bell: Node
var _clock := 0.0
var _pace := 1.0
var _blink_in := 2.0
var _still := false

func _ready() -> void:
	_player = get_node_or_null(player_path) as Node2D
	_bell = get_node_or_null(bell_path)
	_clock = randf() * 3.0
	_pace = randf_range(0.85, 1.15)
	_blink_in = randf_range(1.0, 5.0)
	sprite.texture = look
	sprite.flip_h = face_left
	var k := _match_alice()
	if seated:
		sprite.position = Vector2(SEAT.x, SEAT.y - SEAT_HIPS * k)
		$FootShadow.hide()
		($Body/Shape as CollisionPolygon2D).disabled = true  # โต๊ะกันทางอยู่แล้ว
		_draw_chair_front()
	else:
		sprite.position = Vector2(0, -FEET * k)
	set_meta("prompt_at", sprite.position + Vector2(0, -FRAME.y * 0.5 * k + 6.0 * k))

## ขนาดและสีเดียวกับอลิซในห้องนี้
func _match_alice() -> float:
	var alice := _player.get_node_or_null("Sprite") as Node2D if _player else null
	if alice == null:
		return sprite.scale.y
	var k := absf(alice.scale.y) * absf(_player.scale.y)
	sprite.scale = Vector2.ONE * k
	sprite.modulate = alice.modulate
	return k

func _draw_chair_front() -> void:
	var bg := get_node_or_null(background_path) as Sprite2D
	if bg == null:
		return
	for part: Array in CHAIR_FRONT:
		var shape := PackedVector2Array()
		var uv := PackedVector2Array()
		for corner: Vector2 in part:
			var at := corner - Vector2(0, CHAIR_H)
			shape.append(at)
			uv.append(bg.to_local(to_global(at)))
		var cover := Polygon2D.new()
		cover.texture = bg.texture
		cover.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cover.polygon = shape
		cover.uv = uv
		cover.modulate = bg.modulate
		add_child(cover)

func _bell_rings() -> bool:
	return _bell != null and _bell.is_ringing()

func _process(delta: float) -> void:
	var still := _bell_rings()
	if still != _still:
		_still = still
		if not seated:
			sprite.flip_h = _player.global_position.x < global_position.x if still and _player else face_left
	if _still:
		sprite.frame = 0
		return
	_clock += delta * _pace
	_blink_in -= delta
	if _blink_in < -0.14:
		_blink_in = randf_range(2.5, 6.0)
	var out := fmod(_clock, 2.6) > 1.3
	sprite.frame = 2 if _blink_in < 0.0 else (1 if out else 0)
