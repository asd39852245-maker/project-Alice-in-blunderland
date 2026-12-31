extends "res://scripts/ep5_room.gd"
## โถงโรงพยาบาลสีขาว ผู้เล่นเป็นหมอชาร์ล เดินไปห้องของคนไข้ แล้วผู้ช่วยวิ่งออกมาบอกข่าว

const DOCTOR := preload("res://assets/characters/house/doctor_frames.tres")
const ROOM_X := 420.0  ## เดินเลยตรงนี้ผู้ช่วยจะออกมา

@onready var aide: Node2D = $WorldSort/Aide

func _open() -> void:
	hero.sprite_frames = DOCTOR
	hero.material = null
	hero.flip_h = false
	hero.play("stand_side")
	# เปิดฉากจากสีขาวจ้า
	flash.color = Color(1, 1, 1, 1)
	black.color.a = 0.0
	_busy = true
	_freeze(true)
	var tween := create_tween()
	tween.tween_property(flash, "color:a", 0.0, 2.0)
	await tween.finished
	if not is_inside_tree(): return
	_freeze(false)
	_busy = false

func _physics_process(_delta: float) -> void:
	if not _busy and room_at(player.global_position).x > ROOM_X:
		_news()

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	match spot:
		"Nurse", "Mate": return "คุย"
		"Board": return "อ่านกระดานข่าว"
		"Room": return "เข้าไปในห้อง"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	match spot:
		"Board": await _talk("ward_board")
		"Room": _news()
		"Nurse", "Mate":
			var who: Node2D = get_node("WorldSort/" + spot)
			_face(player, who.global_position, "stand_up" if spot == "Nurse" else "stand_side")
			var key := "ep5_talk_" + spot.to_lower()
			await _talk("ward_%s%s" % [spot.to_lower(), "_again" if GameState.has_flag(key) else ""])
			if is_inside_tree():
				GameState.set_flag(key)
				Hud.refresh_goal()

func _news() -> void:
	_busy = true
	_freeze(true)
	AudioManager.play_sfx("door_open")
	$OpenDoor.show()
	aide.show()
	_walk(player, [iso(440, 96)], 150.0)
	await _walk(aide, [iso(500, 60), iso(500, 88)], 260.0, "stand")
	if not is_inside_tree(): return
	_face(player, aide.global_position)
	(aide.get_node("Sprite") as AnimatedSprite2D).play("talk")
	await _wait(0.5)
	if not is_inside_tree(): return
	await _say("ward_news")
	if not is_inside_tree(): return
	AudioManager.stop_music(0.3)
	AudioManager.play_sfx("heart_beep", -4.0)
	var still := await _picture("still_charles.jpg", Vector3(0.5, 0.42, 1.25), Vector3(0.505, 0.34, 2.3), 4.5)
	if not is_inside_tree(): return
	await _wait(4.4)
	if not is_inside_tree(): return
	GameState.set_flag("ep5_doctor_seen")
	black.color.a = 1.0
	await still.close(0.7)
	if is_inside_tree():
		_move_to("ep5_front", "Spawn_Default", "", 0.05)

func goal_hint() -> String:
	return "ไปเยี่ยมคนไข้ที่ห้องสุดทาง"
