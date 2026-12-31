extends "res://scripts/ep5_room.gd"
## ห้องหลังประตู: สมุดเล่มที่ 3 บนชั้น อ่านจบแล้วน้ำตาไหลเอง

const CRIED := "ep5_cried"

func _open() -> void:
	$WorldSort/Book.visible = not has_book(3)
	# บันทึกไว้ก่อนฉากแม่น้ำจะเริ่ม: เล่นช่วงที่ค้างต่อ
	if held() == 3 and not GameState.has_flag("ep5_river_seen"):
		_busy = true
		_freeze(true)
		await _fade(0.0, 0.8)
		await _cry()
		return
	await _fade(0.0, 0.8)

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	if spot == "Shelf":
		return "" if has_book(3) else "หยิบสมุด"
	return "ออกไป"

func use_spot(spot: String) -> void:
	if spot == "Way_Out":
		if has_book(3):
			_move_to("ep5_hall", "Spawn_3")
		else:
			_move_to("ep5_room3b", "Spawn_Door")
		return
	await _take_book(3, $WorldSort/Book)
	if is_inside_tree():
		await _cry()

func _cry() -> void:
	hero.play("stand_down")
	AudioManager.stop_music(1.5)
	await _zoom(1.7, 2.4, Vector2(0, -60))
	await _wait(0.6)
	await _say("cry")
	await _fade(1.0, 3.0)
	GameState.set_flag(CRIED)
	await _wait(1.0)
	if not is_inside_tree():
		return
	# จอดำแล้วไปโผล่ริมแม่น้ำ จบตรงนั้นค่อยกลับมาที่ชั้นหนังสือ
	GameState.set_value("spawn", "Spawn_Shelf")
	get_tree().change_scene_to_file("res://scenes/cutscenes/ep5_river.tscn")
