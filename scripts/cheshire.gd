extends Node2D
## เชสเชียร์ (Cheshire) ตัวละครแมวที่ไม่เดิน ใช้วิธีหายตัวและโผล่แทน
## ท่าใน cheshire_frames.tres: idle (ยืน), taunt (ยิ้มเยาะแล้วหัวเราะ), vanish (หายตัว เหลือรอยยิ้มเป็นอย่างสุดท้าย), appear (โผล่)
## ภาพ 128x128 พิกเซลละเอียดกว่าอลิซครึ่งหนึ่ง จึงใช้ scale 1.111 (ครึ่งหนึ่งของอลิซ 2.222) ให้สูงเท่ากันบนจอ
## เท้าอยู่ที่จุด origin ของโหนดนี้ เหมือนผู้เล่น
## โหนดลูกที่ต้องมี: Sprite (AnimatedSprite2D)
## ตัวอย่างในฉาก/บทพูด:
##   await cheshire.appear()
##   await cheshire.taunt(2.0)
##   await cheshire.vanish()

const ALICE_BASE_SCALE := 2.2222222
const GRIN_FRAME := 9  # เฟรมในท่า vanish ที่เหลือแค่ตากับปาก
const GRIN_ZOOM := 1.8

@export var start_hidden := false
@export var player_path := NodePath("../Player")
## แต่ละห้องขยายอลิซไม่เท่ากัน (2.222, 2.5, ...) เปิดไว้เพื่อให้เชสเชียร์สูงเท่าอลิซในห้องนั้นเสมอ
@export var match_player_size := true
## บางห้องย้อมสีอลิซให้เข้ากับแสงห้อง (เช่นห้องรับแขก) เปิดไว้เพื่อย้อมเชสเชียร์สีเดียวกัน
@export var match_player_tint := true

@onready var sprite: AnimatedSprite2D = $Sprite

var _player: Node2D
var _grinning := false
var _action := 0 # raised by every new call, so an older one stops touching her

func _ready() -> void:
	_player = get_node_or_null(player_path) as Node2D
	var alice: Node2D = _player.get_node_or_null("Sprite") as Node2D if _player else null
	if alice and match_player_size:
		scale = Vector2.ONE * (absf(alice.scale.y) * absf(_player.scale.y) / ALICE_BASE_SCALE)
	if alice and match_player_tint:
		sprite.modulate = alice.modulate
	if start_hidden:
		hide()
	else:
		sprite.play("idle")

func _process(_delta: float) -> void:
	# ห้องที่เรียงตามแกน y เอง (y_sort) ไม่ต้องสลับชั้น
	var parent := get_parent() as CanvasItem
	if _player and not (parent and parent.y_sort_enabled):
		# วาดทับอลิซเมื่ออลิซอยู่ข้างหลัง (เท้าอลิซสูงกว่าเท้าเชสเชียร์)
		sprite.z_index = 1 if _player.global_position.y < global_position.y else -1

## โผล่ออกมา: รอยยิ้มมาก่อน แล้วตัวค่อย ๆ ปรากฏ จบที่ท่ายืน
func appear() -> void:
	show()
	if await _play_to_end(&"appear"):
		sprite.play("idle")

## เห็นแค่ตากับรอยยิ้มลอยอยู่ (ช่วงหนักของเรื่อง) ขยายเพิ่มให้อ่านออก จบด้วย vanish() เหมือนเดิม
func grin_appear() -> void:
	_action += 1
	_grinning = true
	sprite.animation = &"vanish"
	sprite.frame = GRIN_FRAME
	sprite.pause()
	sprite.scale *= GRIN_ZOOM
	var glow := CanvasItemMaterial.new()  # รอยยิ้มไม่หม่นตามความมืดของห้อง
	glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	sprite.material = glow
	modulate.a = 0.0
	show()
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.9)
	await tween.finished

## หายตัว: ยิ้มกว้างขึ้น ตัวจางจากเท้าขึ้นไป เหลือรอยยิ้มลอยแล้วหายไป
func vanish() -> void:
	if not visible:
		return
	if _grinning:
		_action += 1
		sprite.frame = GRIN_FRAME + 2  # ตาหายก่อน เหลือปาก
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.9).set_delay(0.5)
		await tween.finished
		hide()
		modulate.a = 1.0
		sprite.scale /= GRIN_ZOOM
		sprite.material = null
		_grinning = false
		return
	if await _play_to_end(&"vanish"):
		hide()

## false = มีคำสั่งใหม่มาแทนระหว่างเล่น
func _play_to_end(anim: StringName) -> bool:
	_action += 1
	var mine := _action
	sprite.play(anim)
	while mine == _action and sprite.is_playing():
		await get_tree().process_frame
		if not is_inside_tree():
			return false
	return mine == _action

## ยิ้มเยาะ/หัวเราะ ตามเวลาที่กำหนด (วินาที) แล้วกลับไปท่ายืน ถ้า seconds <= 0 จะเล่นค้างไว้
func taunt(seconds := 2.0) -> void:
	_action += 1
	var mine := _action
	sprite.play("taunt")
	if seconds <= 0.0:
		return
	await get_tree().create_timer(seconds).timeout
	if mine == _action:
		sprite.play("idle")

func idle() -> void:
	_action += 1
	show()
	sprite.play("idle")

## ย้ายไปที่ใหม่แบบแมวเชสเชียร์: หายตรงนี้แล้วโผล่ที่จุดใหม่ (ไม่เดิน)
func teleport_to(target: Vector2) -> void:
	await vanish()
	global_position = target
	await appear()
