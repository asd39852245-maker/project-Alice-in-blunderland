extends "res://scripts/cutscene_player.gd"
## ห้องสีขาว หมอคุยกับเด็กสาวผ่านกระจกและลูกกรง มี 3 ตอน (GameState "house_white")
## a "ตอนนี้เธอคืออลิซหรือเกรซ" / b ชื่อของเธอ / c เลือดบนมือ (มีตำรวจ)

const Still := preload("res://scripts/house_still.gd")
const PATIENT_AT := Vector2(560, 650)
const DOCTOR_AT := Vector2(850, 800)
const BOTH := Vector2(702, 720)

var part := "a"

@onready var patient: AnimatedSprite2D = $WorldSort/Patient/Sprite
@onready var doctor: AnimatedSprite2D = $WorldSort/Doctor/Sprite

func _load_steps() -> void:
	part = str(GameState.get_value("house_white", "a"))
	done_flag = "house_white_seen_" + part
	next_scene = str(GameState.get_value("house_white_next", "res://scenes/rooms/house_front_moon.tscn"))

func _run() -> void:
	AudioManager.stop_music(0.8)
	$WorldSort/Police.visible = part == "c"
	camera.position = BOTH
	camera.zoom = Vector2(1.05, 1.05)
	await _wait(0.5)
	if _gone(): return
	await _fade_to(0.0, 1.6)
	if _gone(): return
	_camera_to(BOTH + Vector2(0, -12), 1.2, 9.0)
	match part:
		"a":
			await _dialogue("house_white_a1")
			if _gone(): return
			await _camera_to(PATIENT_AT, 1.75, 1.6)
			await _wait(1.4)
			if _gone(): return
			patient.play("patient_nod")
			await _wait(1.2)
			if _gone(): return
			patient.play("patient")
			_camera_to(BOTH, 1.15, 1.8)
			await _dialogue("house_white_a2")
		"b":
			await _dialogue("house_white_b")
		"c":
			await _dialogue("house_white_c1")
			if _gone(): return
			patient.play("patient_hands")
			await _camera_to(PATIENT_AT, 2.2, 1.6)
			if _gone(): return
			var still := Still.new()
			add_child(still)
			await still.open("still_hands.jpg", Vector3(0.5, 0.54, 1.14), Vector3(0.5, 0.42, 1.0), 9.0)
			if _gone(): return
			await _dialogue("house_white_c2")
			if _gone(): return
			await still.close()
			if _gone(): return
			patient.play("patient")
			_camera_to(DOCTOR_AT, 1.6, 1.8)
			await _dialogue("house_white_c3")
			if _gone(): return
			await _camera_to(BOTH, 1.1, 1.6)
			await _dialogue("house_white_c4")
	if _gone(): return
	await _wait(0.6)
	if _gone(): return
	await _fade_to(1.0, 1.2)
	if not _gone():
		_finish()

func _process(delta: float) -> void:
	super._process(delta)
	var talking := DialogueBox.active and DialogueBox.name_label.text == "หมอ"
	var anim := "doctor_talk" if talking else "doctor"
	if str(doctor.animation) != anim:
		doctor.play(anim)

func _gone() -> bool:
	return _skipping or _done or not is_inside_tree()

func _camera_to(at: Vector2, zoom: float, seconds: float) -> void:
	if _gone():
		return
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "position", at, seconds)
	tween.tween_property(camera, "zoom", Vector2(zoom, zoom), seconds)
	await tween.finished
