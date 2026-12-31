extends "res://scripts/ep5_room.gd"
## หน้าบ้านในแสงแดงอมชมพู เด็กสาวชุดขาวเท้าเปล่านั่งรอที่ม้านั่ง
## ครั้งแรก: แนะนำตัว แล้วตัดไปโรงพยาบาล (ep5_ward)   ครั้งที่สอง (ep5_doctor_seen): วิ่งตาม แล้วตกหลุม

const HOLE := Vector2(212, 196)

@onready var girl: Node2D = $WorldSort/Seated
@onready var seat: AnimatedSprite2D = $WorldSort/Seated/Sprite
@onready var runner: Node2D = $WorldSort/Runner

func _open() -> void:
	# เลื่อนจุดเรียงลำดับมาหน้าม้านั่ง ตัวยังอยู่บนที่นั่ง
	girl.global_position = iso(52, 82) + Vector2(0, 45)
	seat.position.y -= 85.0
	girl.get_node("FootShadow").hide()
	if GameState.has_flag("ep5_doctor_seen"):
		_chase()
		return
	hero.play("stand_up")
	_busy = true
	_freeze(true)
	_fade(0.0, 1.6)
	await _walk(player, [iso(222, 246)], 150.0, "stand_up")
	if not is_inside_tree(): return
	_freeze(false)
	_busy = false

func spot_prompt(_spot: String) -> String:
	return "" if _busy else "คุย"

func use_spot(_spot: String) -> void:
	if _busy:
		return
	_busy = true
	_freeze(true)
	await _walk(player, [iso(118, 84)], 150.0)
	if not is_inside_tree(): return
	_face(player, girl.global_position)
	_zoom(1.2, 1.6, Vector2(-50, -30))
	await _say("front_meet")
	if not is_inside_tree(): return
	# ใบหน้าที่ค้างอยู่ ค่อยๆ ขยายจนเต็มจอ
	AudioManager.stop_music(0.4)
	var still := await _picture("still_frozen.jpg", Vector3(0.5, 0.46, 1.0), Vector3(0.504, 0.36, 3.4), 6.5)
	if not is_inside_tree(): return
	await _wait(6.4)
	if not is_inside_tree(): return
	black.color.a = 1.0
	flash.color = Color(1, 1, 1, 1)
	still.close(0.25)
	await _wait(0.3)
	if is_inside_tree():
		_move_to("ep5_ward", "Spawn_Default", "", 0.05)

func _effect(effect_name: String, _block: Dictionary) -> void:
	match effect_name:
		"point":
			seat.play("point")
			await _wait(1.0)
		"laugh":
			seat.play("laugh")
		"calm":
			seat.play("bench")

func _chase() -> void:
	_busy = true
	_freeze(true)
	girl.hide()
	runner.show()
	runner.global_position = iso(168, 160)
	player.global_position = iso(112, 86)
	camera.reset_smoothing()
	_face(player, runner.global_position)
	await _fade(0.0, 0.9)
	if not is_inside_tree(): return
	_run(runner, [iso(222, 204), iso(290, 222)], 210.0)
	await _wait(0.7)
	if not is_inside_tree(): return
	await _say("front_wait")
	if not is_inside_tree(): return
	await _walk(player, [iso(140, 122), iso(168, 156)], 230.0)
	if not is_inside_tree(): return
	_face(runner, player.global_position)
	await _wait(0.9)
	if not is_inside_tree(): return
	await _fall()

func _run(actor: Node2D, path: Array, pace: float) -> void:
	await _walk(actor, path, pace, "stand_down")

## พื้นตรงหน้าเด็กสาวเปิดออกเป็นหลุม
func _fall() -> void:
	var hole := Node2D.new()
	hole.z_index = -8
	hole.position = iso(HOLE.x, HOLE.y)
	hole.scale = Vector2(0.05, 0.05)
	add_child(hole)
	for ring: Array in [[104.0, Color(0.32, 0.12, 0.24)], [94.0, Color(0.12, 0.03, 0.12)], [80.0, Color(0.0, 0.0, 0.0)]]:
		var disc := Polygon2D.new()
		var points := PackedVector2Array()
		for i in 22:
			var edge := Vector2.from_angle(TAU * i / 22.0) * float(ring[0]) * (1.0 if i % 2 == 0 else 0.93)
			points.append(Vector2(edge.x, edge.y * 0.48))
		disc.polygon = points
		disc.color = ring[1]
		hole.add_child(disc)
	AudioManager.play_sfx("illusion_crack")
	_shake(5.0, 0.6)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(hole, "scale", Vector2.ONE, 0.55)
	await _walk(player, [hole.position], 260.0, "stand_down")
	if not is_inside_tree(): return
	player.get_node("FootShadow").hide()
	AudioManager.play_sfx("vanish", -4.0)
	var fall := create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(hero, "scale", hero.scale * 0.12, 0.9)
	fall.tween_property(hero, "position", Vector2(0, 6), 0.9)
	fall.tween_property(hero, "rotation", 1.4, 0.9)
	fall.tween_property(hero, "modulate", Color(0, 0, 0, 0.0), 0.9)
	await fall.finished
	if not is_inside_tree(): return
	await _wait(0.6)
	if is_inside_tree():
		_move_to("ep5_hub", "Spawn_Default", "", 1.6)

func goal_hint() -> String:
	return "ตามเธอไป" if GameState.has_flag("ep5_doctor_seen") else "มีใครบางคนนั่งอยู่ที่ม้านั่ง"
