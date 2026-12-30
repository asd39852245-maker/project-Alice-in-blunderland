extends "res://scripts/house_room.gd"
## ห้องที่ 1: วงกต ทุกทางหน้าตาเหมือนกัน เลือกผิดก็กลับมาที่เดิม
## ไม่มีตัวช่วยบอกตรงๆ มีแค่ดวงตาบนพื้นที่เหลือบไปทางที่ถูกก่อนหลับ
## ทางที่ถูกแต่ละครั้ง คฤหาสน์หลังพุ่มไม้จะใกล้ขึ้น

const WAY := ["NW", "NE", "SE", "NE"]
const MANSION := [0.2, 0.26, 0.31, 0.36, 0.8]
## ไกลแล้วจมในความมืด ใกล้แล้วชัดขึ้น
const MIST := [0.45, 0.58, 0.7, 0.82, 1.0]
const OPPOSITE := {"NW": "SE", "SE": "NW", "NE": "SW", "SW": "NE"}
const ENTER := {"NW": [36.0, 157.0], "NE": [157.0, 36.0], "SE": [272.0, 157.0], "SW": [157.0, 272.0]}
const OUT := {"NW": [-150.0, 157.0], "NE": [157.0, -150.0], "SE": [460.0, 157.0], "SW": [157.0, 460.0]}
const PATIENCE := 7  # หลงกี่ครั้งแล้วทางไหนก็พาไปต่อ

var step := 0
var wrong := 0
var _moving := true

@onready var mansion: Sprite2D = $Mansion
@onready var eyes: Node2D = $Eyes

func _start() -> void:
	var kept: Array = GameState.get_value(PROGRESS, [0, 0])
	step = clampi(int(kept[0]), 0, WAY.size())
	wrong = int(kept[1])
	camera.limit_left = -500
	camera.limit_right = 1902
	camera.limit_top = -1100
	camera.limit_bottom = 1300
	camera.zoom = Vector2(0.64, 0.64)
	camera.reset_smoothing()
	_place_mansion()
	camera.reset_smoothing()
	player.global_position = iso(157, 200)
	_busy = true
	_freeze(true)
	await _wait(0.4)
	if not is_inside_tree(): return
	if not GameState.has_flag("house_title_seen"):
		GameState.set_flag("house_title_seen")
		await _title("The House", "บทที่ 4")
		if not is_inside_tree(): return
	await _fade(0.0, 1.4)
	if not is_inside_tree(): return
	if not _seen("maze_in"):
		await _say("house_maze_in")
		if not is_inside_tree(): return
		_mark("maze_in")
	if step >= WAY.size():  # เซฟไว้ตอนเพิ่งหาบ้านเจอ
		await _found()
		return
	_open()

func _place_mansion() -> void:
	mansion.scale = Vector2.ONE * float(MANSION[step])
	mansion.modulate = Color(0.12, 0.09, 0.2).lerp(Color.WHITE, float(MIST[step]))
	mansion.modulate.a = 0.0 if step >= WAY.size() else 1.0  # ก้าวสุดท้ายค่อยเผยตัวตอนกล้องเงยขึ้น
	camera.offset = Vector2(0, -110 - mini(step, 3) * 32)

func _open() -> void:
	_busy = false
	_moving = false
	_freeze(false)
	await _wait(1.1)
	if is_inside_tree() and not _moving:
		_look()

func _look() -> void:
	var way: Array = OUT[WAY[step]]
	eyes.open_eyes(26 + step * 12 + mini(wrong, 5) * 5, player.global_position + Vector2(0, -40), iso(way[0], way[1]))
	AudioManager.play_sfx("vanish", -14.0)

func _process(_delta: float) -> void:
	if _moving:
		return
	var at := player.global_position
	var u := (at.x - 702.0) / 2.0
	var v := (at.y - 476.0) / 0.96
	var x := (u + v) / 2.0
	var y := (v - u) / 2.0
	var side := "NW" if x < -8.0 else "NE" if y < -8.0 else "SE" if x > 322.0 else "SW" if y > 324.0 else ""
	if side != "":
		_leave(side)

func _leave(side: String) -> void:
	_moving = true
	_busy = true
	_freeze(true)
	var right: bool = side == WAY[step] or wrong >= PATIENCE
	await _fade(1.0, 0.28)
	if not is_inside_tree(): return
	if right:
		step += 1
	else:
		step = 0
		wrong += 1
	GameState.set_value(PROGRESS, [step, wrong])
	var from: Array = ENTER[OPPOSITE[side]]
	player.global_position = iso(from[0], from[1])
	_place_mansion()
	camera.reset_smoothing()
	await _wait(0.16)
	if not is_inside_tree(): return
	await _fade(0.0, 0.35)
	if not is_inside_tree(): return
	if step >= WAY.size():
		await _found()
		return
	if not right and wrong in [1, 3, 5]:
		await _say("house_maze_loop_%d" % wrong)
		if not is_inside_tree(): return
	elif right and step == 2 and not GameState.has_flag("house_maze_seen_roof"):
		GameState.set_flag("house_maze_seen_roof")
		await _say("house_maze_roof")
		if not is_inside_tree(): return
	_open()

func _found() -> void:
	hero.play("stand_up")
	eyes.open_eyes(70, player.global_position + Vector2(0, -40), iso(157, -300))
	create_tween().tween_property(mansion, "modulate:a", 1.0, 2.2)
	await _zoom(0.58, 3.4, Vector2(0, -640))
	if not is_inside_tree(): return
	await _wait(0.8)
	if not is_inside_tree(): return
	await _say("house_maze_found")
	if not is_inside_tree(): return
	_goto_white("a", "front", "house_front_moon")

func goal_hint() -> String:
	return "หาทางออกจากเขาวงกต"
