extends Sprite2D
## ของตั้งพื้นชิ้นเดี่ยว (หมากตัวใหญ่ รถเข็น ร่ม โต๊ะ) วางตำแหน่งโหนดที่กลางฐาน (จุดที่แตะพื้น)
## - โหนดแม่เปิด y_sort_enabled อยู่แล้ว = ไม่ต้องตั้งอะไร
## - ห้องที่ไม่ได้เปิด (ห้องครัว) = ใส่ Player Path แล้ววางโหนดนี้ไว้หลังผู้เล่นในฉาก
## - Flag ว่าง = หน้าตาเดียวตลอด, มี Flag = เปลี่ยนเป็น After เมื่อจบบทนั้นแล้ว
## - Base Radius 0 = เดินผ่านได้ ไม่มีเงา

@export var foot := Vector2.ZERO  ## จุดกลางฐานในภาพ (พิกเซล)
@export var base_radius := 0.0
@export var flag := ""
@export var after: Texture2D
@export var player_path: NodePath
@export var only_after := false  ## โผล่มาหลังจบบทเท่านั้น

const SHADOW: Texture2D = preload("res://assets/props/rooms/shadow_l.png")
const GROUND := 0.508  ## พื้นห้องเอียง: ลึกหนึ่งหน่วยเห็นบนจอครึ่งหนึ่ง

var _player: Node2D

func _ready() -> void:
	_player = get_node_or_null(player_path) if not player_path.is_empty() else null
	set_process(_player != null)
	centered = false
	offset = -foot
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var done := flag != "" and GameState.has_flag(flag)
	if only_after and not done:
		queue_free()
		return
	if done and after != null:
		texture = after
	if base_radius > 0.0:
		_add_shadow()
		_add_body(_ellipse(base_radius + 2.0))

func _process(_delta: float) -> void:
	z_index = -1 if _player.position.y >= position.y else 0

func _add_shadow() -> void:
	var shadow := Sprite2D.new()
	shadow.texture = SHADOW
	shadow.scale = Vector2.ONE * base_radius / 29.0
	shadow.position = Vector2(5, 3)
	shadow.z_index = -5
	add_child(shadow)

func _ellipse(r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 12:
		points.append(Vector2(cos(TAU * i / 12.0) * r, sin(TAU * i / 12.0) * r * GROUND))
	return points

func _add_body(points: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	body.add_child(shape)
	add_child(body)

## เชสเชียร์ใช้เลี่ยงไม่โผล่หลังหมาก (cheshire_visits.gd)
func _is_behind(p: Vector2) -> bool:
	return base_radius > 0.0 and p.y < global_position.y
