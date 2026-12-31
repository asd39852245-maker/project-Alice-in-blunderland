extends "res://scripts/ep5_room.gd"
## ห้องพักสีขาว: ชั้นหนังสือว่าง ทีวี ฟูก โน้ต กุญแจกับไฟแช็ก
## วางหนังสือที่หามาได้บนชั้น แล้วประตูห้องถัดไปในทางเดินจะเปิด

const CROWN := preload("res://assets/characters/ep5/wiltshire_crown_frames.tres")

@onready var wiltshire: Node2D = $WorldSort/Wiltshire
@onready var fuzz: Sprite2D = $WorldSort/Static

func _open() -> void:
	_refresh()
	if not GameState.has_flag("ep5_woke"):
		_busy = true
		_freeze(true)
		player.global_position = $Spawns/Spawn_Bed.global_position
		await _wait(0.8)
		await _say("wake")
		await _fade(0.0, 2.2)
		GameState.set_flag("ep5_woke")
		_freeze(false)
		_busy = false
		return
	await _fade(0.0, 0.7)

func _process(_delta: float) -> void:
	# จอทีวีซ่า
	fuzz.flip_h = Engine.get_process_frames() % 10 < 5
	fuzz.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.021)

func _refresh() -> void:
	for i in 4:
		get_node("WorldSort/Book%d" % (i + 1)).visible = i < placed()
	$WorldSort/Key.visible = not GameState.has_flag("ep5_key")
	$WorldSort/Lighter.visible = not GameState.has_flag("ep5_lighter")
	# เธออยู่ตรงนี้ตั้งแต่วางเล่มแรก จนไปรอที่โต๊ะในห้องที่ 3 แล้วกลับมาพร้อมมงกุฎดอกไม้เมื่อครบสามเล่ม
	var back := placed() >= 3
	if back:
		_wear_crown()
	_show(wiltshire, back or (placed() in [1, 2] and not GameState.has_flag("ep5_boss_won")))
	_can_use($Interactables/Key, $WorldSort/Key.visible)
	_can_use($Interactables/Lighter, $WorldSort/Lighter.visible)
	_can_use($Interactables/Wiltshire, wiltshire.visible and (placed() == 1 or (back and not GameState.has_flag(TALKED))))
	_can_use($Interactables/Shelf, true)
	Hud.refresh_goal()

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	match spot:
		"Shelf": return "วางหนังสือ" if held() > 0 else "ดูชั้นหนังสือ"
		"Bed": return "นอนพัก"
		"Tv": return "ดูทีวี"
		"Note": return "อ่านโน้ต"
		"Key": return "หยิบกุญแจ"
		"Lighter": return "หยิบไฟแช็ก"
		"Door": return "ออกไปข้างนอก"
		"Wiltshire": return "เรียก" if placed() < 3 else "คุยกับเธอ"
	return ""

func use_spot(spot: String) -> void:
	match spot:
		"Shelf": await _use_shelf()
		"Bed": await _rest()
		"Tv": await _talk("hub_tv")
		"Note":
			AudioManager.play_sfx("note_read")
			await _talk("hub_note")
		"Key", "Lighter":
			var id := "ep5_" + spot.to_lower()
			GameState.set_flag(id)
			GameState.add_item(id)
			_refresh()
			await _talk("hub_" + spot.to_lower())
		"Door": await _leave()
		"Wiltshire":
			_face(wiltshire, player.global_position, "stand_down")
			if placed() < 3:
				await _talk("hub_call")
				return
			await _talk("hub_stop")
			GameState.set_flag(TALKED)
			_refresh()

func _leave() -> void:
	if not GameState.has_flag("ep5_key"):
		AudioManager.play_sfx("door_locked")
		await _talk("hub_locked")
		return
	if not GameState.has_flag("ep5_unlocked"):
		GameState.set_flag("ep5_unlocked")
		AudioManager.play_sfx("door_unlock")
		_busy = true
		_freeze(true)
		await _wait(0.5)
	if placed() < 3:
		_move_to("ep5_hall")
	elif GameState.has_flag(TALKED):
		_move_to("ep5_r4tv")
	else:
		await _talk("hub_wait")

func _rest() -> void:
	if await _ask("นอนพักสักหน่อยไหม", ["นอนพัก", "ยังไม่นอน"]) != 0:
		return
	_busy = true
	_freeze(true)
	await _fade(1.0, 0.9)
	GameState.set_value("hp", 80)
	GameState.set_value("mp", 12)
	await _wait(0.7)
	await _fade(0.0, 0.9)
	await _talk("hub_rest")

func _use_shelf() -> void:
	if held() == 0:
		await _reread()
		return
	var n := held()
	_busy = true
	_freeze(true)
	player.global_position = $Spawns/Spawn_Shelf.global_position
	hero.play("stand_up")
	AudioManager.play_sfx("box_stop")
	var book: Sprite2D = get_node("WorldSort/Book%d" % n)
	book.modulate.a = 0.0
	book.show()
	await create_tween().tween_property(book, "modulate:a", 1.0, 0.5).finished
	await _wait(0.4)
	if n == 1:
		await _say("hub_placed_1")
		await _appear()
	elif n == 2:
		wiltshire.get_node("Sprite").play("stand_down")
		await _say("hub_placed_2")
	else:
		await _say("hub_placed_%d" % n)
		_wear_crown()
		await _appear()
	if not is_inside_tree():
		return
	# นับว่าวางแล้วเมื่อเหตุการณ์จบ ถ้าบันทึกระหว่างนั้นจะได้วางใหม่ ไม่ข้ามบทพูด
	GameState.set_value(HELD, 0)
	GameState.set_value(BOOKS, n)
	_refresh()
	_freeze(false)
	_busy = false

func _wear_crown() -> void:
	var shape: AnimatedSprite2D = wiltshire.get_node("Sprite")
	if shape.sprite_frames != CROWN:
		shape.sprite_frames = CROWN
		shape.play("stand_down")

## จอกะพริบทีเดียว แล้วเธอก็ยืนอยู่ข้างฟูก
func _appear() -> void:
	black.color.a = 1.0
	AudioManager.play_sfx("vanish")
	await _wait(0.25)
	_show(wiltshire, true)
	black.color.a = 0.0
	hero.flip_h = true
	hero.play("stand_side")
	await _zoom(1.15, 0.9, (wiltshire.global_position - player.global_position) * 0.6)
	await _wait(1.0)
	await _zoom(0.8, 0.8)

func _reread() -> void:
	if placed() == 0:
		await _talk("hub_shelf_empty")
		return
	var names: Array = []
	for i in placed():
		names.append(str(_text["books"][str(i + 1)]["short"]))
	names.append("ไม่อ่าน")
	var pick := await _ask("จะหยิบเล่มไหนมาอ่าน", names)
	if pick < placed():
		await _read(pick + 1)
		_freeze(false)
		_busy = false

func goal_hint() -> String:
	if held() == 0 and not GameState.has_flag("ep5_key"):
		return "สำรวจห้อง"
	return _goal()
