extends "res://scripts/ep5_room.gd"
## ห้องลับใต้ปล่องไฟ: ชั้นที่มีสมุดสีแดงเล่มเดียว

func _open() -> void:
	$WorldSort/Book.visible = not has_book(1)
	await _fade(0.0, 1.0)

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	if spot == "Shelf":
		return "" if has_book(1) else "หยิบสมุดสีแดง"
	return "ปีนกลับขึ้นไป"

func use_spot(spot: String) -> void:
	if spot == "Way_Out":
		_move_to("ep5_room1", "Spawn_Fire", "hall_steps")
		return
	await _take_book(1, $WorldSort/Book)
	await _talk("took_1")
