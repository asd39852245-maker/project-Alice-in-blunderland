extends "res://scripts/house_room.gd"
## หน้าบ้าน ใช้ทั้งฉากแสงจันทร์และฉากแสงแดง
## "front" พบเกรซ / "front2" เกรซเดินมาส่งเด็ก ให้รอที่ม้านั่ง / "end" ออกมาแล้วพบตัวเอง

const Endings := preload("res://scripts/endings.gd")
const FOLLOW := 74.0
const WAKE_SCENE := "res://scenes/cutscenes/hospital_ending.tscn"
const SLEEP_SCENE := "res://scenes/cutscenes/sleep_ending.tscn"

var _following := false
var _trail: Array[Vector2] = []
var _sat := false
var _step_left := 0.0

@onready var grace: Node2D = $WorldSort/Grace
@onready var child: Node2D = $WorldSort/Child
@onready var self_grown: Node2D = $WorldSort/Self

func _start() -> void:
	for who: Node2D in [grace, child, self_grown]:
		_show(who, false)
	match stage:
		"front2": _start_walk_home()
		"end": _start_end()
		_: _start_meet()

func _start_meet() -> void:
	_show(grace, true)
	_only(["Grace"])
	await _fade(0.0, 1.2)

func _start_walk_home() -> void:
	child.show()
	if _seen("child_sat"):
		_seat_child()
		_sat = true
		_only(["Door"])
		_zoom(0.8, 0.05)
		await _fade(0.0, 1.4)
		return
	child.global_position = player.global_position + Vector2(-64, 34)
	_following = true
	_only(["Bench", "Door"])
	await _fade(0.0, 1.4)

func _start_end() -> void:
	_show(self_grown, true)
	_only(["Self"])
	hero.play("stand_down")
	AudioManager.stop_music(0.4)
	await _fade(0.0, 2.0)

func _only(on: Array) -> void:
	for spot: Node in $Interactables.get_children():
		_can_use(spot, str(spot.name) in on)

func _process(delta: float) -> void:
	if not _following:
		return
	var at := player.global_position
	if _trail.is_empty() or _trail[-1].distance_to(at) > 7.0:
		_trail.append(at)
	var sprite: AnimatedSprite2D = child.get_node("Sprite")
	var moved := false
	if child.global_position.distance_to(at) > FOLLOW and not _trail.is_empty():
		var to: Vector2 = _trail[0]
		child.global_position = child.global_position.move_toward(to, 172.0 * delta)
		if absf(to.x - child.global_position.x) > 1.0:
			sprite.flip_h = to.x < child.global_position.x
		if child.global_position.distance_to(to) < 3.0:
			_trail.pop_front()
		moved = true
		_step_left -= delta
		if _step_left <= 0.0:
			_step_left = 0.34
			AudioManager.play_sfx("footstep", -9.0)
	var anim := "walk" if moved else "stand"
	if str(sprite.animation) != anim:
		sprite.play(anim)

func spot_prompt(spot: String) -> String:
	match spot:
		"Grace": return "คุยกับเกรซ"
		"Bench": return "" if _sat else "ให้เด็กนั่งรอตรงนี้"
		"Door": return "เข้าไปในบ้าน"
		"Self": return "มองหน้าเธอ"
	return ""

func use_spot(spot: String) -> void:
	if _busy:
		return
	match spot:
		"Grace": _meet()
		"Bench": _sit_child()
		"Door":
			if not _sat:
				await _say("house_front_not_yet")
				return
			AudioManager.play_sfx("door_open")
			_goto("mother", "house_living")
		"Self": _face_self()

func _meet() -> void:
	_busy = true
	_freeze(true)
	_face(player, grace.global_position)
	_face(grace, player.global_position)
	await _say("house_meet")
	if not is_inside_tree(): return
	_solid(grace, false)
	_walk(grace, [iso(72, 171), iso(50, 171)], 150.0, "stand_up")
	await _walk(player, [iso(98, 178), iso(72, 171)], 150.0, "stand_up")
	if not is_inside_tree(): return
	AudioManager.play_sfx("door_open")
	_goto("living", "house_living")

func _sit_child() -> void:
	_busy = true
	_freeze(true)
	_following = false
	await _walk(child, [iso(74, 82)], 130.0, "stand")
	if not is_inside_tree(): return
	_seat_child()
	await _walk(player, [iso(112, 84)], 150.0)
	if not is_inside_tree(): return
	_face(player, child.global_position)
	await _say("house_bench")
	if not is_inside_tree(): return
	_zoom(0.8, 0.8)
	_sat = true
	_mark("child_sat")
	_only(["Door"])
	Hud.refresh_goal()
	_busy = false
	_freeze(false)

func _seat_child() -> void:
	child.global_position = iso(52, 82) + Vector2(0, 45)  # เลื่อนจุดเรียงลำดับมาหน้าม้านั่ง ตัวยังอยู่บนที่นั่ง
	var sprite: AnimatedSprite2D = child.get_node("Sprite")
	sprite.flip_h = false
	sprite.position.y -= 85.0
	child.get_node("FootShadow").hide()
	sprite.play("bench")

func _effect(effect_name: String, _block: Dictionary) -> void:
	if effect_name == "pat":
		# เกรซลูบหัวเด็ก กล้องเข้าไปใกล้ เด็กก้มหน้าลงนิดหนึ่ง
		await _zoom(1.5, 1.2, Vector2(-50, -20))
		var sprite: AnimatedSprite2D = child.get_node("Sprite")
		var home := sprite.position
		await _walk(player, [iso(100, 84)], 90.0)
		var tween := create_tween()
		for i in 3:
			tween.tween_property(sprite, "position:y", home.y + 5.0, 0.22)
			tween.parallel().tween_property(hero, "position:x", hero.position.x - 5.0, 0.22)
			tween.tween_property(sprite, "position:y", home.y, 0.26)
			tween.parallel().tween_property(hero, "position:x", hero.position.x, 0.26)
		await tween.finished
		if not is_inside_tree(): return
		var still := await _picture("still_bench.jpg", Vector3(0.4, 0.62, 1.25), Vector3(0.5, 0.36, 1.0), 6.0)
		if not is_inside_tree(): return
		await _wait(5.4)
		if not is_inside_tree(): return
		await still.close()

func _face_self() -> void:
	_busy = true
	_freeze(true)
	await _walk(player, [iso(138, 196)], 90.0)
	if not is_inside_tree(): return
	_face(player, self_grown.global_position)
	_zoom(1.25, 2.4, Vector2(40, 0))
	await _wait(1.6)
	if not is_inside_tree(): return
	await _say("house_self")
	if not is_inside_tree(): return
	await _fade(1.0, 1.6)
	if not is_inside_tree(): return
	await _title("The House", "จบบทที่ 4", 2.0)
	if not is_inside_tree(): return
	GameState.set_flag("house_done")
	await _give_words()
	if not is_inside_tree(): return
	var pick: int = await DialogueBox.ask("", "เธอจะทำอะไรต่อ", ["ลืมตา", "อยู่ที่นี่ต่อ"], 0)
	if not is_inside_tree(): return
	if pick == 1:
		GameState.set_value(Endings.NOW, "sleep")
	get_tree().change_scene_to_file(SLEEP_SCENE if pick == 1 else WAKE_SCENE)

## เคยเห็นฉากจบแล้วและยังมีคำที่หายไป = รับคำนั้นคืนจากตัวเองได้ จะได้ไม่ต้องเล่นใหม่ทั้งเกม
func _give_words() -> void:
	if Endings.missing().is_empty() or Endings.seen().is_empty():
		return
	await _say("house_words_give")
	if not is_inside_tree() or await DialogueBox.ask("", "จะรับคำที่หายไปกลับมาไหม", ["รับคืน", "ไว้ก่อน"]) != 0:
		return
	for side: String in Endings.missing():
		GameState.set_flag("truth_" + side)
		GameState.set_flag("truth_%s_lost" % side, false)
	await _say("house_words_given")

func goal_hint() -> String:
	match stage:
		"front2": return "เข้าไปในบ้าน" if _sat else "พาเด็กไปนั่งรอ\n   ที่ม้านั่งหน้าบ้าน"
		"end": return "มีใครบางคนยืนรออยู่"
	return "มีใครบางคนรออยู่หน้าบ้าน"
