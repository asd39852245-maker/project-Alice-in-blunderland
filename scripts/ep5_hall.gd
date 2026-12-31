extends "res://scripts/ep5_room.gd"
## ทางเดินสีขาวกับประตูสี่บานสลับฟันปลา บานถัดไปเปิดเมื่อวางหนังสือของบานก่อนบนชั้นแล้ว

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	return "กลับห้องพัก" if spot == "Way_Out" else "เปิดประตู"

func use_spot(spot: String) -> void:
	if spot == "Way_Out":
		_move_to("ep5_hub", "Spawn_Door")
		return
	var n := int(spot.trim_prefix("Door"))
	if n == 4 and placed() >= 3:
		await _talk("hall_no_knob")
	elif placed() < n - 1:
		AudioManager.play_sfx("door_locked")
		await _talk("hall_carry" if held() > 0 else "hall_locked")
	elif n < 4:
		_move_to("ep5_room%d" % n)
