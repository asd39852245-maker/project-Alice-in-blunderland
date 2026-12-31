extends "res://scripts/room_base.gd"
## ห้องนอนของเกรซ (ประตูทิศตะวันตก) เล่น 3 คืน
## คืนที่ 1: ดูรอบห้อง 2 อย่าง แล้วมีคนเคาะ ต้องยืนนิ่ง จากนั้นเข้านอน
## คืนที่ 2: โคมติดเอง ปิดโคมและดันกล่องขวางประตู ขยับได้เฉพาะตอนมีเสียงเท้า พลาด 3 ครั้งเริ่มคืนใหม่
## คืนที่ 3: เลือก 3 ทาง ดันประตูข้างเกรซ / บอกว่าไม่มีใคร / เปิดประตู (ฉากจบที่ 2 แล้วกลับมาเลือกใหม่)
## เก็บแค่เลขคืน (bedroom_night) โหลดเซฟหรือออกแล้วเข้าใหม่ = เริ่มคืนนั้นใหม่

const Endings := preload("res://scripts/endings.gd")
const NIGHT := "bedroom_night"
const CHOICE := "choice_bedroom"
const DONE_FLAG := "west_arc_cleared"
const SCENE := "res://scenes/rooms/bedroom.tscn"
const LOOKS_NEEDED := 2
const MISTAKES_MAX := 3
const PUSH_SECONDS := 3.6
const GRACE_DOOR := Vector2(1150, 704)
const GRACE_BOX := Vector2(1068, 740)
const GRACE_DONE := Vector2(840, 734)
const PLAYER_BOX := Vector2(1206, 772)

var night := 1
var _busy := false  # CheshireVisits อ่านค่านี้ ระหว่างเหตุการณ์จะไม่โผล่
var _stage := "look":
	set(value):
		_stage = value
		Hud.refresh_goal.call_deferred()
var _looked: Array[String] = []
var _lamp_on := true
var _box_moved := false
var _box_push := 0.0
var _mistakes := 0
var _shake_left := 0.0

@onready var player := get_node(player_path) as CharacterBody2D
@onready var grace: Node2D = $WorldSort/Grace
@onready var grace_sprite: AnimatedSprite2D = $WorldSort/Grace/Sprite
@onready var ears: CanvasLayer = $Ears
@onready var bar: CanvasLayer = $Bar
@onready var black: ColorRect = $Curtain/Black
@onready var title: Label = $Curtain/Title
@onready var door_leaf: Sprite2D = $Events/DoorLeaf

func _ready() -> void:
	super._ready()
	ears.noise.connect(_on_noise)
	ears.listening_changed.connect(func(on: bool) -> void: $Events/DoorFeet.visible = on)
	bar.shoved.connect(_on_shoved)
	bar.pushed_back.connect(_on_pushed_back)
	night = clampi(int(GameState.get_value(NIGHT, 1)), 1, 3)
	if GameState.has_flag(DONE_FLAG):
		_stage = "done"
		_set_lamp(false)
		_set_box(true)
		_place_grace(GRACE_DONE)
		return
	GameState.set_value(NIGHT, night)
	match night:
		1: _night_one()
		2: _night_two()
		3: _night_three()

func _process(delta: float) -> void:
	if _shake_left > 0.0:
		_shake_left -= delta
		door_leaf.position.x = 1164.0 + (randf_range(-2.0, 2.0) if _shake_left > 0.0 else 0.0)
	door_leaf.visible = _shake_left > 0.0

## ข้อความเป้าหมายบนจอ (hud.gd): บอกว่าขั้นนี้ต้องทำอะไร ว่าง = ใช้เป้าหมายของภารกิจ
func goal_hint() -> String:
	match _stage:
		"look":
			return "เดินไปกด E ดูของในห้อง\n   ให้ครบ %d อย่าง (ดูแล้ว %d)" % [LOOKS_NEEDED, _looked.size()]
		"intro":
			return "ฟังเกรซก่อน"
		"knock":
			return "มีคนมาเคาะ ปล่อยทุกปุ่ม\n   ยืนนิ่งจนเสียงเงียบ"
		"sleep":
			return "เดินไปที่เตียง กด E เพื่อนอน"
		"tasks":
			var jobs: Array[String] = []
			if _lamp_on:
				jobs.append("ปิดโคมกระต่าย")
			if not _box_moved:
				jobs.append("ดันกล่องไปขวางประตู")
			return "%s\n   ขยับได้เฉพาะตอนมีเสียงเท้า" % " และ".join(jobs)
		"voices":
			return "ฟังเสียงหลังประตู"
		"choice":
			return "ช่วยเกรซกันประตูไว้"
	return ""

# ---------------------------------------------------------------- จุดกด E

func spot_prompt(spot: String) -> String:
	match spot:
		"Bed_Look":
			return "นอน" if _stage == "sleep" else ""
		"Rabbit_Look":
			return "ปิดโคม" if _stage == "tasks" and _lamp_on else ""
		"Gift_Look":
			return "ดันกล่อง (กดค้าง)" if _stage == "tasks" and not _box_moved else ""
		"Grace_Talk":
			return "คุยกับเกรซ"
	return ""

func spot_dialogue(spot: String) -> String:
	match spot:
		"Window_Look":
			return "bedroom_window_%s" % ("done" if _stage == "done" else str(night))
		"Grace_Talk":
			if _stage == "sleep":
				return "bedroom_grace_sleep_%d" % night
			if _stage == "done" and str(GameState.get_value(CHOICE, "")) == "alone":
				return "bedroom_grace_done_alone"
			return "bedroom_grace_%s" % ("1" if _stage in ["look", "intro"] else _stage)
		"Bed_Look":
			return "bedroom_bed_done" if _stage == "done" else "bedroom_bed"
	return {"Rabbit_Look": "bedroom_rabbit", "Gift_Look": "bedroom_gift", "Mirror_Look": "bedroom_mirror",
		"Wardrobe_Look": "bedroom_wardrobe"}.get(spot, "")

## true = จัดการเองแล้ว ไม่ต้องเล่นบทปกติ
func use_spot(spot: String) -> bool:
	if spot == "Bed_Look" and _stage == "sleep":
		await _sleep()
		return true
	if _stage != "tasks":
		return false
	if spot == "Rabbit_Look" and _lamp_on:
		_set_lamp(false)
		AudioManager.play_sfx("door_locked", -8.0)
		if ears.is_listening():
			_on_noise()
		_check_tasks()
		return true
	if spot == "Gift_Look" and not _box_moved:
		if bar.active:
			return true
		_box_push = await bar.hold_work("กด E ค้าง ดันกล่อง   ปล่อยเมื่อเสียงเท้าหยุด", _box_push, PUSH_SECONDS, player, ears)
		if is_inside_tree() and _box_push >= 1.0 and _stage == "tasks":
			await _move_box()
		return true
	return false

func spot_looked(spot: String) -> void:
	if _stage != "look" or spot in ["Grace_Talk", "Bed_Look"] or spot in _looked:
		return
	_looked.append(spot)
	Hud.refresh_goal()
	if _looked.size() == LOOKS_NEEDED:
		_knock_event()

# ---------------------------------------------------------------- คืนที่ 1

func _night_one() -> void:
	$Events/WindowFar.show()
	_place_grace(GRACE_DOOR)
	if GameState.has_flag("bedroom_entered"):
		return
	_busy = true
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	await _say("bedroom_enter")
	if not is_inside_tree():
		return
	GameState.set_flag("bedroom_entered")
	_busy = false

func _knock_event() -> void:
	_stage = "knock"
	await _wait(1.4)
	while is_inside_tree() and (CheshireVisits.busy or DialogueBox.active or DialogueBox.playing_blocks):
		await get_tree().process_frame
	if not is_inside_tree():
		return
	_lock_room(true)
	while true:
		AudioManager.play_sfx("door_knock")
		_shake(0.9)
		var calls := ["เสียงหลังประตู: ลูกหลับอยู่ใช่ไหม", "เสียงหลังประตู: แม่มาแล้วนะ"]
		_speak_later(calls)
		var still: bool = await ears.listen_once(7.0)
		if not is_inside_tree():
			return
		if still:
			break
		AudioManager.play_sfx("door_handle")
		_shake(1.0)
		ears.caption("เกรซ: ชู่ว! อย่าขยับ", 2.0)
		await _wait(2.4)
		if not is_inside_tree():
			return
	await _say("bedroom_after_1")
	if not is_inside_tree():
		return
	_stage = "sleep"

## เสียงแม่ดังทีละประโยคระหว่างยืนนิ่ง (เงียบไปถ้าขยับ)
func _speak_later(calls: Array) -> void:
	await _wait(2.2)
	for text: String in calls:
		if not is_inside_tree() or not ears.is_active():
			return
		ears.caption(text, 2.4)
		await _wait(2.8)

# ---------------------------------------------------------------- คืนที่ 2

func _night_two() -> void:
	_place_grace(GRACE_DOOR)
	_set_lamp(false)
	$Events/WindowFar.show()
	_stage = "intro"  # ยังไม่ใช่ขั้นดูของในห้อง ป้ายเป้าหมายจะได้ไม่ขึ้นของคืนแรก
	_lock_room(true)
	await _open_night("คืนที่สอง")
	if not is_inside_tree():
		return
	await _say("bedroom_start_2")
	if not is_inside_tree():
		return
	_stage = "tasks"
	ears.start_loop()

func _check_tasks() -> void:
	if _stage != "tasks" or _lamp_on or not _box_moved:
		return
	_stage = "voices"
	ears.stop()
	await _wait(0.8)
	for text: String in ["เสียงผู้หญิง: เชิญค่ะ", "เสียงผู้หญิง: คุณคือคนที่ช่วยน้องไว้ใช่ไหมคะ"]:
		if not is_inside_tree():
			return
		$Events/DoorFeet.show()
		ears.caption(text, 2.8)
		await _wait(3.2)
	if not is_inside_tree():
		return
	$Events/DoorFeet.hide()
	await _say("bedroom_after_2")
	if not is_inside_tree():
		return
	_stage = "sleep"

func _on_noise() -> void:
	if _stage != "tasks":
		return
	_mistakes += 1
	AudioManager.play_sfx("door_handle")
	_shake(1.0)
	if _mistakes < MISTAKES_MAX:
		ears.caption("เกรซ: เขาได้ยิน! อย่าขยับ" if _mistakes == 1 else "เกรซ: อีกครั้งเดียว เขาจะเข้ามาแล้ว", 2.4)
		return
	_stage = "caught"
	ears.stop()
	_freeze(true)
	AudioManager.play_sfx("door_thud")
	AudioManager.play_sfx("horror_reveal", -8.0)
	await _fade(1.0, 0.25)
	if not is_inside_tree():
		return
	await _say("bedroom_caught")
	if is_inside_tree():
		_restart("Spawn_Bed")

func _move_box() -> void:
	_freeze(true)
	AudioManager.play_sfx("box_drag")
	await _fade(1.0, 0.3)
	if not is_inside_tree():
		return
	_set_box(true)
	_place_grace(GRACE_BOX)
	player.global_position = PLAYER_BOX
	await _wait(0.9)
	AudioManager.play_sfx("door_thud", -6.0)
	await _fade(0.0, 0.4)
	if not is_inside_tree():
		return
	_freeze(false)
	_check_tasks()

# ---------------------------------------------------------------- คืนที่ 3

func _night_three() -> void:
	_set_lamp(false)
	_set_box(true)
	_place_grace(GRACE_BOX)
	$Events/WindowEmpty.show()
	_stage = "choice"
	_lock_room(true)
	await _open_night("คืนที่สาม")
	if not is_inside_tree():
		return
	# เห็นบทเปิดแล้ว (กลับมาจากฉากจบ) ข้ามไปที่ตัวเลือก
	await _say("bedroom_again_3" if GameState.has_flag("bedroom_n3_seen") else "bedroom_start_3")
	if not is_inside_tree():
		return
	GameState.set_flag("bedroom_n3_seen")
	var ask := DialogueBox.get_entry("bedroom_ask_3")
	var pick := -1
	while pick < 0:  # -1 = ถูกยกเลิก ถามใหม่
		pick = await DialogueBox.ask(str(ask.get("speaker", "")), str(ask.get("question", "")), ask.get("options", []))
		if not is_inside_tree():
			return
	if pick == 2:
		await _ending_open_door()
		return
	await _hold_the_door(pick == 0)

func _hold_the_door(together: bool) -> void:
	GameState.set_value(CHOICE, "together" if together else "alone")
	await _say("bedroom_push_together" if together else "bedroom_push_alone")
	if not is_inside_tree():
		return
	await _walk_player(PLAYER_BOX if together else Vector2(1170, 756))
	if not is_inside_tree():
		return
	$Events/DoorFeet.show()
	await bar.hold_door("กด E รัวๆ ดันประตูไว้", 0.16 if together else 0.19, 0.065 if together else 0.055)
	if not is_inside_tree():
		return
	$Events/DoorFeet.hide()
	AudioManager.play_sfx("hall_steps", -8.0)
	await _wait(1.6)
	if not is_inside_tree():
		return
	await _say("bedroom_end_together" if together else "bedroom_end_alone")
	if not is_inside_tree():
		return
	if together:
		GameState.set_flag("truth_west")
	complete_west_arc()
	_stage = "done"
	_freeze(false)
	_lock_room(false)

func _on_shoved() -> void:
	AudioManager.play_sfx("door_thud", -3.0)
	_shake(0.7)

func _on_pushed_back() -> void:
	AudioManager.play_sfx("door_handle")
	ears.caption("ประตูแง้มเข้ามา... ดันกลับไป!", 1.8)
	_shake(1.2)

## ฉากจบที่ 2: เปิดประตู การ์ดฉากจบพากลับมาก่อนเลือกได้
func _ending_open_door() -> void:
	_freeze(true)
	await _say("bedroom_open")
	if not is_inside_tree():
		return
	AudioManager.play_sfx("door_open")
	AudioManager.stop_music(0.6)
	await _fade(1.0, 0.5)
	if not is_inside_tree():
		return
	await _wait(0.8)
	await _say("bedroom_ending_open")
	if not is_inside_tree():
		return
	AudioManager.play_sfx("hall_steps", 2.0)
	await _wait(4.9)
	if not is_inside_tree():
		return
	GameState.set_flag("ending_seen_open_door")
	GameState.set_value(Endings.NOW, "open_door")
	get_tree().change_scene_to_file(Endings.CARD_SCENE)

## กติกาเดียวกับประตูอื่น: จำว่าเปิดประตูนี้แล้ว คืนช่องกุญแจ และให้กุญแจใหม่ครั้งเดียว
static func complete_west_arc() -> void:
	var saved: Variant = GameState.get_value("opened_doors", [])
	var opened: Array = saved.duplicate() if saved is Array else []
	var chosen := str(GameState.get_value("chosen_door", ""))
	if chosen != "" and chosen not in opened:
		opened.append(chosen)
	if "west" not in opened:
		opened.append("west")
	GameState.set_value("opened_doors", opened)
	GameState.set_value("chosen_door", "")
	GameState.set_flag(DONE_FLAG)
	if not GameState.has_flag("west_reward_granted"):
		GameState.add_item("key")
		GameState.set_flag("west_reward_granted")

# ---------------------------------------------------------------- ตัวช่วย

func _sleep() -> void:
	_freeze(true)
	_stage = "asleep"
	await _fade(1.0, 1.0)
	if not is_inside_tree():
		return
	GameState.set_flag("bedroom_night_%d_done" % night)
	GameState.set_value(NIGHT, night + 1)
	await _wait(0.6)
	if is_inside_tree():
		_restart("Spawn_Bed")

func _restart(spawn: String) -> void:
	GameState.set_value("spawn", spawn)
	get_tree().change_scene_to_file(SCENE)

func _open_night(text: String) -> void:
	_freeze(true)
	black.color.a = 1.0
	await _show_title(text, 1.8)
	if not is_inside_tree():
		return
	await _fade(0.0, 1.0)
	if is_inside_tree():
		_freeze(false)

func _show_title(text: String, seconds: float) -> void:
	title.text = text
	title.modulate.a = 0.0
	title.show()
	var tween := create_tween()
	tween.tween_property(title, "modulate:a", 1.0, 0.5)
	tween.tween_interval(seconds - 1.0)
	tween.tween_property(title, "modulate:a", 0.0, 0.5)
	await tween.finished
	title.hide()

func _fade(alpha: float, seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(black, "color:a", alpha, seconds)
	await tween.finished

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout

## ระหว่างเหตุการณ์ออกจากห้องไม่ได้ และเชสเชียร์ไม่โผล่
func _lock_room(on: bool) -> void:
	_busy = on
	if on:  # ใช้กลุ่ม ไม่ใช้ monitorable: อลิซอาจยืนอยู่ตรงนั้นพอดีตอนเปิด
		$Interactables/Exit_ToChecker.remove_from_group("interactable")
	else:
		$Interactables/Exit_ToChecker.add_to_group("interactable")

## หยุดผู้เล่นทั้งการเดินและการกด E
func _freeze(on: bool) -> void:
	player.velocity = Vector2.ZERO
	player.set_physics_process(not on)
	player.set_process_unhandled_input(not on)
	if on:
		player.prompt_label.hide()

func _shake(seconds: float) -> void:
	_shake_left = maxf(_shake_left, seconds)

func _set_lamp(on: bool) -> void:
	_lamp_on = on
	Hud.refresh_goal.call_deferred()
	$Events/WallDark.visible = not on
	$WorldSort/LampOff.visible = not on
	var gloom := $Gloom
	if not gloom._base_energy.is_empty():
		gloom._base_energy[0] = gloom.light_energy if on else 0.0

func _set_box(at_door: bool) -> void:
	_box_moved = at_door
	Hud.refresh_goal.call_deferred()
	$WorldSort/Gift.visible = not at_door
	$WorldSort/GiftDoor.visible = at_door
	$Events/GiftFloor.visible = at_door
	$PropBlockers/Gift_Footprint.set_deferred("disabled", at_door)
	$PropBlockers/GiftDoor_Footprint.set_deferred("disabled", not at_door)
	var look: Node2D = $Interactables/Gift_Look
	look.position = Vector2(1128, 780) if at_door else Vector2(780, 901)
	look.set_meta("prompt_at", (Vector2(1182, 653) if at_door else Vector2(740, 828)) - look.position)

func _place_grace(at: Vector2) -> void:
	grace.position = at
	$Interactables/Grace_Talk.position = at + Vector2(-24, 14)

func _walk_grace(to: Vector2) -> void:
	grace_sprite.flip_h = to.x < grace.position.x
	grace_sprite.play("walk_side")
	var tween := create_tween()
	tween.tween_property(grace, "position", to, 1.0)
	await tween.finished
	grace_sprite.play("stand_side")
	$Interactables/Grace_Talk.position = to + Vector2(-24, 14)

func _walk_player(to: Vector2) -> void:
	_freeze(true)
	var sprite: AnimatedSprite2D = player.get_node("Sprite")
	sprite.flip_h = to.x < player.global_position.x
	sprite.play("walk_side")
	var tween := create_tween()
	tween.tween_property(player, "global_position", to, clampf(player.global_position.distance_to(to) / 180.0, 0.3, 2.6))
	await tween.finished
	sprite.flip_h = false
	sprite.play("stand_side")

func _say(id: String) -> void:
	while DialogueBox.active or DialogueBox.playing_blocks:  # รอให้อ่านของที่เปิดค้างไว้จบก่อน
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var entry := DialogueBox.get_entry(id)
	if entry.has("blocks"):
		await DialogueBox.play_blocks(entry["blocks"], _effect)
	elif not (entry.get("lines", []) as Array).is_empty():
		DialogueBox.start(str(entry.get("speaker", "")), entry.get("lines", []), str(entry.get("portrait", "")))
		await DialogueBox.finished

func _effect(effect: String, _block: Dictionary) -> void:
	match effect:
		"knock":
			AudioManager.play_sfx("door_knock")
			$Events/DoorFeet.show()
			_shake(0.9)
			await _wait(1.5)
		"handle":
			AudioManager.play_sfx("door_handle")
			_shake(1.1)
			await _wait(1.2)
		"lamp_on":
			AudioManager.play_sfx("music_box_chime", -4.0)
			_set_lamp(true)
			await _wait(0.6)
		"window_near":
			AudioManager.play_sfx("horror_reveal", -10.0)
			$Events/WindowFar.hide()
			$Events/WindowNear.show()
			await _wait(0.7)
		"grace_let_go":
			await _walk_grace(Vector2(1010, 768))
