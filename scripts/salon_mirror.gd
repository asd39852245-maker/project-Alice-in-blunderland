extends Node2D
## กระจกในร้านตัดผม: อลิซเดินผ่าน แต่เงาในกระจกคือเกรซ
## - คำนวณตำแหน่งสะท้อนจริงจากแนวกำแพงซ้าย (เส้น Wall A ถึง Wall B บนพื้น)
## - เงาตามช้ากว่าตัวจริงเล็กน้อย (Lag Frames) และหันมามองอลิซเมื่อยืนนิ่ง
## - โหนดลูก Grace ใช้ shaders/mirror_reflection.gdshader เงาจึงโผล่เฉพาะในเนื้อกระจก
## - โหนดลูก Comb คือหวีที่มีเฉพาะในกระจก หายไปเมื่อมี flag comb_flag

@export var player_path := NodePath("../WorldSort/Player")
@export var wall_a := Vector2(117, 680)
@export var wall_b := Vector2(715, 399)
@export var lag_frames := 7
## เลื่อนเงาจากจุดสะท้อนจริงเล็กน้อย ให้เห็นตัวเกรซเต็มบาน (กระจกแขวนสูงกว่าพื้น)
@export var lift := Vector2.ZERO
@export var comb_flag := "salon_clue_comb"

const FOOT_OFFSET := Vector2(-1.54, -50.12)  # เท้าของภาพ 64x64 ที่ scale 3.5 (เท่ากับตัวอลิซ)
const TURN_DELAY := 0.9

@onready var grace: AnimatedSprite2D = $Grace
@onready var comb := get_node_or_null("Comb") as Sprite2D  # มีเฉพาะหน้าร้าน

var _player: Node2D
var _trail: Array[Vector2] = []
var _still := 0.0

func _ready() -> void:
	_player = get_node_or_null(player_path) as Node2D
	GameState.flag_changed.connect(_on_flag_changed)
	_refresh_comb()

func _on_flag_changed(flag: String, _value: bool) -> void:
	if flag == comb_flag:
		_refresh_comb()

func _refresh_comb() -> void:
	if comb:
		comb.visible = not GameState.has_flag(comb_flag)

## จุดบนพื้น -> จุดสะท้อนหลังกำแพง (ห้องเฉียง: แกนออกจากกำแพงเอียงกลับข้างกับแนวกำแพง)
func reflect_point(p: Vector2) -> Vector2:
	var k := (wall_a.y - wall_b.y) / (wall_b.x - wall_a.x)
	var away := (p.y - wall_a.y + k * (p.x - wall_a.x)) / (2.0 * k)
	return p - Vector2(1.0, k) * away * 2.0

func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var now := reflect_point(_player.global_position) + lift
	# เพิ่งเข้าห้องหรือถูกย้ายจุด: เริ่มรอยเดินใหม่ ไม่ให้เงาลากข้ามกระจก
	if _trail.is_empty() or _trail[-1].distance_to(now) > 60.0:
		_trail.clear()
	_trail.append(now)
	while _trail.size() > lag_frames + 1:
		_trail.pop_front()
	var at := _trail[0]
	var step := at - (grace.global_position - FOOT_OFFSET)
	grace.global_position = at + FOOT_OFFSET
	var moving := step.length() > 0.3 and step.length() < 60.0
	_still = 0.0 if moving else _still + delta
	if moving and absf(step.x) > 0.2:
		grace.flip_h = step.x < 0.0
	elif _still > TURN_DELAY:
		grace.flip_h = false  # อลิซอยู่ทางขวาของกระจกเสมอ
	var anim := &"walk_side" if moving else &"stand_side"
	if grace.animation != anim or not grace.is_playing():
		grace.play(anim)
