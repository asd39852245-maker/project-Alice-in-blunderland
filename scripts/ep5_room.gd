extends "res://scripts/house_room.gd"
## โครงกลางของห้องในโลกสีขาว (Ep 5 "ปลายทาง") ต่อยอดจาก house_room.gd
## บทพูดกับหนังสืออยู่ใน data/ep5.json   ผู้เล่นเป็นอลิซเสมอ
## GameState: ep5_books วางบนชั้นแล้วกี่เล่ม / ep5_held เล่มที่ถืออยู่ (0 = ไม่มี)

const DATA := "res://data/ep5.json"
const BOOKS := "ep5_books"
const HELD := "ep5_held"
const TALKED := "ep5_talk3"  ## คุยกับอลิซ วิลต์เชอร์หลังวางเล่มที่ 3 แล้ว
const Book := preload("res://scripts/ep5_book.gd")
const ALICE := "อลิซ"

@export var origin := Vector2.ZERO  ## มุมไกลสุดของพื้นห้อง (0, 0) ในภาพแมพ
@export var tilt := 1.0  ## แมพบ้านกับโรงพยาบาลเอียง 0.96 ห้องสีขาวเอียง 1.0

var _text: Dictionary = {}
var _alice_frames: SpriteFrames
var _alice_material: Material

func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if parsed is Dictionary:
		_text = parsed
	_alice_frames = hero.sprite_frames
	_alice_material = hero.material
	super._ready()

func _start() -> void:
	# house_room เปลี่ยนตัวผู้เล่นเป็นเกรซตามตอนของ The House ที่นี่เป็นอลิซ
	hero.sprite_frames = _alice_frames
	hero.material = _alice_material
	hero.play("stand_down")
	_open()

## แต่ละห้องเขียนทับ: จัดฉากแล้วเปิดม่าน
func _open() -> void:
	_fade(0.0, 0.8)

func iso(x: float, y: float) -> Vector2:
	return origin + Vector2(2.0 * (x - y), tilt * (x + y))

## พิกัดในภาพแมพกลับเป็นพิกัดห้อง
func room_at(at: Vector2) -> Vector2:
	var d := (at - origin) / Vector2(1.0, tilt)
	return Vector2((d.y + d.x / 2.0) / 2.0, (d.y - d.x / 2.0) / 2.0)

func placed() -> int:
	return int(GameState.get_value(BOOKS, 0))

func held() -> int:
	return int(GameState.get_value(HELD, 0))

## ได้หนังสือเล่ม n แล้วหรือยัง (ถืออยู่หรือวางบนชั้นแล้ว)
func has_book(n: int) -> bool:
	return placed() >= n or held() == n

func _move_to(room: String, spawn := "Spawn_Default", sound := "door_open", seconds := 0.5) -> void:
	_busy = true
	_freeze(true)
	if sound != "":
		AudioManager.play_sfx(sound)
	await _fade(1.0, seconds)
	if not is_inside_tree():
		return
	GameState.set_value("spawn", spawn)
	get_tree().change_scene_to_file(ROOMS + room + ".tscn")

func _say(id: String) -> void:
	while DialogueBox.active or DialogueBox.playing_blocks:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await DialogueBox.play_blocks(_text.get(id, []), _effect)

## พูดระหว่างเหตุการณ์: ห้ามเดินจนกว่าจะพูดจบ
func _talk(id: String) -> void:
	_busy = true
	_freeze(true)
	await _say(id)
	if not is_inside_tree():
		return
	_freeze(false)
	_busy = false

func _ask(question: String, options: Array, first := 0) -> int:
	_busy = true
	_freeze(true)
	var pick: int = await DialogueBox.ask("", question, options, first)
	if is_inside_tree():
		_freeze(false)
		_busy = false
	return pick

## เปิดอ่านหนังสือเล่ม n จนปิด
func _read(n: int) -> void:
	_busy = true
	_freeze(true)
	AudioManager.play_sfx("note_read")
	var reader := Book.new()
	add_child(reader)
	reader.open(_text.get("books", {}).get(str(n), {}))
	await reader.closed
	reader.queue_free()

## หยิบหนังสือเล่ม n จากที่ซ่อน อ่านจบแล้วถือไว้
func _take_book(n: int, shown: Node2D) -> void:
	AudioManager.play_sfx("item_get")
	shown.hide()
	await _read(n)
	if not is_inside_tree():
		return
	GameState.set_value(HELD, n)
	Hud.refresh_goal()

func _goal() -> String:
	if held() > 0:
		return "นำหนังสือกลับไปวางบนชั้นในห้องพัก"
	if placed() >= 3:
		return "ออกไปจากห้องพัก" if GameState.has_flag(TALKED) else "คุยกับอลิซ วิลต์เชอร์"
	return "ตามหาหนังสือเล่มที่ %d" % (placed() + 1)

func goal_hint() -> String:
	return _goal()
