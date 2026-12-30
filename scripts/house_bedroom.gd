extends "res://scripts/house_room.gd"
## ห้องนอนที่ล็อกจากข้างนอก หาเลข 4 ตัวจากของในห้อง (มีเลขลำดับกำกับ) แล้วกดรหัสที่ประตู

const KEYPAD := preload("res://scripts/house_keypad.gd")
const CLUES := ["Rabbit", "Clock", "Painting", "Note"]

func _start() -> void:
	player.global_position = iso(150, 212)
	hero.flip_h = true
	hero.play("stand_side")
	if GameState.has_flag("house_bed_seen"):
		await _fade(0.0, 0.8)
		return
	_busy = true
	_freeze(true)
	camera.zoom = Vector2(1.15, 1.15)
	camera.reset_smoothing()
	await _wait(0.6)
	if not is_inside_tree(): return
	await _fade(0.0, 2.2)
	if not is_inside_tree(): return
	await _say("house_bed_in")
	if not is_inside_tree(): return
	GameState.set_flag("house_bed_seen")
	await _zoom(0.8, 1.2)
	if not is_inside_tree(): return
	_busy = false
	_freeze(false)

func spot_prompt(spot: String) -> String:
	match spot:
		"Rabbit": return "ดูตุ๊กตากระต่าย"
		"Clock": return "ดูนาฬิกา"
		"Painting": return "ดูภาพวาด"
		"Note": return "อ่านโน้ต"
		"Bed": return "มองอลิซ"
		"Window": return "มองออกไปข้างนอก"
		"Door": return "กดรหัสประตู"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	if spot == "Door":
		_try_door()
		return
	if spot == "Note":
		AudioManager.play_sfx("note_read")
	await _say("house_" + spot.to_lower())
	if spot in CLUES and is_inside_tree():
		GameState.set_flag("house_clue_" + spot.to_lower())
		Hud.refresh_goal()

func _try_door() -> void:
	_busy = true
	if not GameState.has_flag("house_door_tried"):
		GameState.set_flag("house_door_tried")
		AudioManager.play_sfx("door_locked")
		await _say("house_door")
		if not is_inside_tree(): return
	_freeze(true)
	var pad := KEYPAD.new()
	add_child(pad)
	var opened: bool = await pad.closed
	if not is_inside_tree(): return
	pad.queue_free()
	if not opened:
		_busy = false
		_freeze(false)
		return
	AudioManager.play_sfx("door_unlock")
	await _wait(0.7)
	if not is_inside_tree(): return
	await _say("house_door_open")
	if not is_inside_tree(): return
	AudioManager.play_sfx("door_open")
	flash.color = Color(1.0, 0.86, 0.88, 0.0)
	create_tween().tween_property(flash, "color:a", 1.0, 0.8)
	_goto("day", "house_play_day", "Spawn_Default", 1.2)

func goal_hint() -> String:
	var found := CLUES.filter(func(id: String) -> bool: return GameState.has_flag("house_clue_" + id.to_lower())).size()
	return "หารหัส 4 ตัวจากของในห้อง (%d/4)\n   แล้วกดที่ประตู" % found
