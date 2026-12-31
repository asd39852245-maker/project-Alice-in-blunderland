extends "res://scripts/ep5_room.gd"
## ห้องที่ 1 นิทานของเด็กสาว: แมวโกหก ชั้นหนังสือก็โกหก
## ทางเดียวที่รอด: ดื่มชาถ้วยขวา แล้วค่อยเข้าปล่องไฟซ้าย   พลาด = เริ่มห้องใหม่ ไม่เสียอย่างอื่น

const TEA := "ep5_tea"

func _open() -> void:
	await _fade(0.0, 0.7)

func _done() -> bool:
	return has_book(1)

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	match spot:
		"ShelfL", "ShelfR": return "ดูชั้นหนังสือ"
		"Note": return "อ่านโน้ต"
		"CatBlack": return "คุยกับแมวดำ"
		"CatWhite": return "คุยกับแมวขาว"
		"Way_Out": return "ออกไป"
		"CupL": return "" if _done() else "ดื่มชา"
		"CupR": return "" if _done() or GameState.has_flag(TEA) else "ดื่มชา"
		"FireL", "FireR": return "มองเข้าไปในปล่องไฟ"
	return ""

func use_spot(spot: String) -> void:
	match spot:
		"ShelfL", "ShelfR", "CatBlack", "CatWhite": await _talk("r1_" + spot.to_lower())
		"Note":
			AudioManager.play_sfx("note_read")
			await _talk("r1_note")
		"CupL": await _drink(false)
		"CupR": await _drink(true)
		"FireL": await _enter_fire(true)
		"FireR": await _enter_fire(false)
		"Way_Out": _move_to("ep5_hall", "Spawn_1")

func _drink(right: bool) -> void:
	if await _ask("จะดื่มชาถ้วยนี้ไหม", ["ดื่ม", "ไม่ดื่ม"], 1) != 0:
		return
	if not right:
		await _die("r1_poison", Color(0.35, 0.6, 0.3))
		return
	GameState.set_flag(TEA)
	AudioManager.play_sfx("music_box_chime")
	_blink(Color(1, 1, 1), 0.6, 0.8)
	await _talk("r1_tea")

func _enter_fire(left: bool) -> void:
	if left and _done():
		_move_to("ep5_secret", "Spawn_Default", "hall_steps")
		return
	if await _ask("จะเข้าไปในปล่องไฟนี้ไหม", ["เข้าไป", "ไม่เข้า"], 1) != 0:
		return
	if left and GameState.has_flag(TEA):
		_move_to("ep5_secret", "Spawn_Default", "hall_steps", 0.9)
	else:
		await _die("r1_burn", Color(1.0, 0.4, 0.1))

func _die(id: String, color: Color) -> void:
	_busy = true
	_freeze(true)
	AudioManager.play_sfx("jumpscare", -8.0)
	_blink(color, 0.9, 1.1)
	_shake(9.0, 0.5)
	await _fade(1.0, 0.8)
	await _say(id)
	if not is_inside_tree():
		return
	GameState.set_flag(TEA, false)
	player.global_position = $Spawns/Spawn_Default.global_position
	hero.play("stand_down")
	camera.reset_smoothing()
	await _wait(0.4)
	await _fade(0.0, 0.9)
	_freeze(false)
	_busy = false
