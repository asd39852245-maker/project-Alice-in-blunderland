extends "res://scripts/ep5_room.gd"
## ห้องที่ 4 ก่อนเริ่ม: ห้องเปล่ากับโทรทัศน์เครื่องเดียว เข้าไปดูแล้วถูกดึงเข้าไปในภาพ

@onready var fuzz: Sprite2D = $WorldSort/Static

func _open() -> void:
	if GameState.has_flag("ep5_tv_seen"):
		await _fade(0.0, 0.8)
		return
	_busy = true
	_freeze(true)
	await _fade(0.0, 0.8)
	if not is_inside_tree():
		return
	GameState.set_flag("ep5_tv_seen")
	await _talk("tv_see")

func _process(_delta: float) -> void:
	fuzz.flip_h = Engine.get_process_frames() % 10 < 5
	fuzz.modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.021)

func spot_prompt(spot: String) -> String:
	if _busy:
		return ""
	return "ดูโทรทัศน์" if spot == "Tv" else "กลับห้องพัก"

func use_spot(spot: String) -> void:
	if spot == "Way_Out":
		_move_to("ep5_hub", "Spawn_Door")
		return
	_busy = true
	_freeze(true)
	hero.play("stand_up")
	AudioManager.stop_music(1.4)
	AudioManager.play_sfx("vanish")
	_zoom(3.4, 1.9, fuzz.global_position + Vector2(-6, -60) - camera.global_position)
	await _wait(1.0)
	flash.color = Color(1, 1, 1, 0)
	await create_tween().tween_property(flash, "color:a", 1.0, 0.8).finished
	await _wait(0.3)
	if not is_inside_tree():
		return
	GameState.set_value("spawn", "Spawn_Default")
	get_tree().change_scene_to_file(ROOMS + "ep5_dawn.tscn")

func goal_hint() -> String:
	return "เข้าไปดูโทรทัศน์"
