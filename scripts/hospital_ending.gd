extends "res://scripts/cutscene_player.gd"
## ฉากจบที่โรงพยาบาล (ลืมตา) เล่นได้ 3 แบบ ดูจากความจริงที่เก็บไว้ (endings.gd)
## fine    เก็บไว้ไม่ถึง 3 ข้อ: พูดออกมาได้แค่ "ไม่เป็นไรค่ะ"
## awake   3 ข้อขึ้นไป: ผู้เล่นกดพูดทีละประโยคจนมีคนได้ยิน เตียงข้างๆ ว่าง
## in_time ครบ 4 ข้อและมีนาฬิกาพก: กระต่ายยังอยู่ที่เตียงข้างๆ
## กด Esc ค้างเพื่อข้ามได้เหมือนคัตซีนอื่น

signal spoke

const Endings := preload("res://scripts/endings.gd")
const BED := Vector2(286, 300)
const BED_ZOOM := 1.7
const NEXT_BED := Vector2(696, 330)
const SCREEN := Rect2(328, 219, 84, 62)  # จอวัดหัวใจ พิกัดในภาพห้อง
const PULSE_SECONDS := 2.2
## คำของเกรซ คู่กับความจริงแต่ละข้อ
const WORDS := [
	["south", "hospital_man_1", "มีคนเดินตามหนู", "hospital_after_1"],
	["east", "hospital_man_2", "หนูไม่ได้ทำอะไรผิด", "hospital_after_2"],
	["north", "hospital_man_3", "มันไม่ใช่แค่ผม", "hospital_after_3"],
	["west", "hospital_man_4", "ช่วยหนูด้วย!", ""],
]

var ending := "awake"
var _rate := 0.0  # หัวใจเต้นกี่ครั้งต่อวินาที 0 = เงียบ
var _clock := 0.0
var _next_beat := 0.0
var _beats: Array[float] = []
var _listening := false
var _ticking := false
var _next_tick := 0.0

@onready var world: Node2D = $World
@onready var pulse: Line2D = $World/Pulse
@onready var lid_top: ColorRect = $Lids/Top
@onready var lid_bottom: ColorRect = $Lids/Bottom
@onready var big: Label = $Speak/Big
@onready var hint: Label = $Speak/Hint
@onready var watch: Node2D = $Speak/Watch
@onready var hands: Node2D = $Speak/Watch/Hands

func _load_steps() -> void:
	ending = Endings.waking()
	GameState.set_value(Endings.NOW, ending)
	done_flag = "ending_seen_" + ending
	next_scene = Endings.CARD_SCENE

func _process(delta: float) -> void:
	super._process(delta)
	_clock += delta
	if _rate > 0.0 and _clock >= _next_beat and not _done:
		_next_beat = _clock + 1.0 / _rate
		_beats.append(_clock)
		AudioManager.play_sfx("heart_beep", -15.0)
	while not _beats.is_empty() and _clock - _beats[0] > PULSE_SECONDS + 0.5:
		_beats.pop_front()
	_draw_pulse()
	if _ticking and _clock >= _next_tick and not _done:
		_next_tick = _clock + 1.0
		hands.get_node("Second").rotation += TAU / 60.0
		_play_sfx("watch_tick", -4.0)

func _draw_pulse() -> void:
	var points := PackedVector2Array()
	var middle := SCREEN.position.y + SCREEN.size.y * 0.6
	for i in 43:
		var k := i / 42.0
		var at := _clock - (1.0 - k) * PULSE_SECONDS
		var y := 0.0
		for beat in _beats:
			var d := at - beat
			if d >= 0.0 and d < 0.3:
				y += -30.0 * maxf(0.0, 1.0 - absf(d - 0.08) / 0.055) + 13.0 * maxf(0.0, 1.0 - absf(d - 0.18) / 0.06)
		points.append(Vector2(SCREEN.position.x + SCREEN.size.x * k, middle + y))
	pulse.points = points

func _unhandled_input(event: InputEvent) -> void:
	if _listening and event.is_action_pressed("interact") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_listening = false
		spoke.emit()

# ---------------------------------------------------------------- ลำดับเหตุการณ์

func _run() -> void:
	AudioManager.stop_music(0.5)
	_look(BED, BED_ZOOM)
	_lids(0.0)
	fade.color.a = 0.0
	await _wait(1.0)
	if _gone(): return
	_rate = 0.8
	await _wait(2.4)
	await _dialogue("hospital_wake")
	if _gone(): return
	await _open_eyes(0.22, 1.2)
	await _open_eyes(0.05, 0.4)
	await _open_eyes(0.5, 1.4)
	if _gone(): return
	_swap("grace_sleep", "grace_awake")
	await _dialogue("hospital_man_wake")
	if _gone(): return
	_open_eyes(1.0, 1.0)
	await _camera_to(Vector2(480, 270), 1.0, 2.2)
	if _gone(): return
	if ending == "fine":
		await _fine()
	else:
		await _tell()
	if not _gone():
		_finish()

## ฉากจบที่ 3: มีคนถาม แต่คำที่ควรพูดหายไปแล้ว
func _fine() -> void:
	await _dialogue("hospital_man_quiet")
	if _gone(): return
	_door(true, "door_nurse")
	await _camera_to(Vector2(537, 270), 1.0, 0.9)
	await _dialogue("hospital_nurse_ask")
	if _gone(): return
	await _camera_to(BED, BED_ZOOM, 1.4)
	for try_word: String in ["มี...", "มีคน...", "หนู..."]:
		await _ask_press("[E] พูดออกมา")
		if _gone(): return
		_say_big(try_word, 30, Color(1, 1, 1, 0.85))
		_rate += 0.25
		await _wait(0.7)
		if _gone(): return
		await _big_out(0.5)
	await _dialogue("hospital_fine_lost")
	if _gone(): return
	await _ask_press("[E] พูดออกมา")
	if _gone(): return
	$World/grace_grin.show()
	_swap("grace_awake", "grace_speak")
	_play_sfx("music_box_chime", -4.0)
	_say_big("ไม่เป็นไรค่ะ", 44, Color(1.0, 0.86, 0.45))
	_rate = 0.8
	await _wait(1.8)
	await _big_out(0.6)
	if _gone(): return
	await _camera_to(Vector2(537, 270), 1.0, 1.4)
	await _dialogue("hospital_nurse_go")
	if _gone(): return
	_door(false, "door_nurse")
	_play_sfx("door_thud", -10.0)
	await _camera_to(Vector2(480, 270), 1.0, 1.0)
	if _gone(): return
	create_tween().tween_property($World/WindowGrin, "modulate:a", 1.0, 1.6)
	await _wait(1.2)
	await _dialogue("hospital_fine_end")
	if _gone(): return
	await _open_eyes(0.0, 1.6)
	_rate = 0.0
	await _wait(1.0)

## ฉากจบที่ 4 และ 5: พูดทีละประโยค จนมีคนเปิดประตู
func _tell() -> void:
	await _camera_to(BED, BED_ZOOM, 1.4)
	for i in WORDS.size():
		var word: Array = WORDS[i]
		await _dialogue(word[1])
		if _gone(): return
		var own: bool = Endings.has_truth(word[0])
		if not own:
			await _dialogue("hospital_together")
			if _gone(): return
		await _speak(word[2], i, own)
		if _gone(): return
		if word[3] != "":
			await _dialogue(word[3])
			if _gone(): return
	await _rescue()
	if _gone(): return
	await _morning()

## กด E สามครั้ง เสียงดังขึ้นทุกครั้ง คำที่เคยถูกบอกให้ลืม อลิซพูดพร้อมกับเธอ (สีม่วง)
func _speak(text: String, step: int, own: bool) -> void:
	_swap("grace_awake", "grace_speak")
	for i in 3:
		await _ask_press("[E] พูดออกมา" if i == 0 else "[E] ดังกว่านี้")
		if _gone(): return
		_say_big(text, 26 + 6 * step + 9 * i, Color.WHITE if own else Color(0.86, 0.68, 1.0))
		big.visible_ratio = [0.35, 0.7, 1.0][i]
		_rate += 0.12
		_play_sfx("illusion_crack" if i == 2 else "ui_move", -8.0)
		await _shake(1.5 + step + 1.5 * i, 0.22)
		if _gone(): return
	await _wait(1.0)
	await _big_out(0.4)
	_swap("grace_speak", "grace_awake")

func _rescue() -> void:
	_play_sfx("door_open", 2.0)
	_door(true, "door_police")
	flash.color = Color(1.0, 0.95, 0.82, 0.85)
	create_tween().tween_property(flash, "color:a", 0.0, 0.9)
	_look(Vector2(537, 270), 1.0)
	await _wait(0.5)
	await _dialogue("hospital_police")
	if _gone(): return
	_play_sfx("door_thud", 2.0)
	_shake(7.0, 0.3)
	$World/man_sit.hide()
	fade.color.a = 1.0
	await _wait(1.4)
	await _dialogue("hospital_safe")
	if _gone(): return
	_rate = 0.0
	await _wait(1.6)

func _morning() -> void:
	var alive := ending == "in_time"
	_door(false, "door_police")
	world.modulate = Color(1.28, 1.2, 1.08)
	_swap("grace_speak", "grace_awake")
	$World/boy_sleep.visible = alive
	$World/boy_hand.visible = alive
	$World/watch.visible = not alive
	_rate = 0.7
	await _fade_to(0.0, 2.2)
	await _dialogue("hospital_morning")
	if _gone(): return
	await _camera_to(NEXT_BED, 1.5, 2.0)
	if _gone(): return
	_play_sfx("box_drag", -10.0)
	var curtain := $World/curtain as Sprite2D
	var tween := create_tween()
	tween.tween_property(curtain, "scale:x", 0.16, 1.4).set_trans(Tween.TRANS_SINE)
	await tween.finished
	if _gone(): return
	await _wait(0.8)
	await _dialogue("hospital_boy_here" if alive else "hospital_boy_gone")
	if _gone(): return
	await _wind_watch()
	if _gone(): return
	if alive:
		watch.hide()
		await _camera_to(Vector2(690, 330), 1.7, 1.0)
		_swap("boy_hand", "boy_hand_move")
		await _wait(0.45)
		_swap("boy_hand_move", "boy_hand")
		await _wait(0.6)
		_swap("boy_hand", "boy_hand_move")
		await _dialogue("hospital_boy_moves")
		if _gone(): return
		_swap("boy_sleep", "boy_awake")
		await _wait(0.9)
		await _dialogue("hospital_boy_wakes")
	else:
		await _dialogue("hospital_watch_runs")
	if _gone(): return
	await _wait(0.6)
	_rate = 0.0
	await _fade_to(1.0, 2.4)
	await _wait(1.0)

## ไขลานนาฬิกาพก 3 ครั้ง แล้วมันก็เดิน
func _wind_watch() -> void:
	watch.modulate.a = 0.0
	watch.show()
	create_tween().tween_property(watch, "modulate:a", 1.0, 0.7)
	await _wait(0.8)
	for i in 3:
		await _ask_press("[E] ไขลาน")
		if _gone(): return
		_play_sfx("watch_tick", 0.0)
		var tween := create_tween()
		tween.tween_property(hands.get_node("Second"), "rotation", hands.get_node("Second").rotation + TAU / 12.0, 0.25)
		await tween.finished
		if _gone(): return
	hint.hide()
	_next_tick = _clock + 0.6
	_ticking = true
	await _wait(2.6)

# ---------------------------------------------------------------- ตัวช่วย

func _gone() -> bool:
	return _skipping or _done or not is_inside_tree()

func _ask_press(text: String) -> void:
	hint.text = text
	hint.show()
	_listening = true
	await spoke
	hint.hide()

func _say_big(text: String, font_size: int, color: Color) -> void:
	big.text = text
	big.visible_ratio = 1.0
	big.modulate = color
	big.add_theme_font_size_override("font_size", font_size)
	big.show()

func _big_out(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(big, "modulate:a", 0.0, seconds)
	await tween.finished
	big.hide()

func _swap(from: String, to: String) -> void:
	world.get_node(from).hide()
	world.get_node(to).show()

func _door(open: bool, who: String) -> void:
	for layer: String in ["door_open", "door_floor", who]:
		world.get_node(layer).visible = open
	if open:
		_play_sfx("door_open", -4.0)

func _look(at: Vector2, zoom: float) -> void:
	camera.position = at
	camera.zoom = Vector2(zoom, zoom)

func _camera_to(at: Vector2, zoom: float, seconds: float) -> void:
	if _gone(): return
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "position", at, seconds)
	tween.tween_property(camera, "zoom", Vector2(zoom, zoom), seconds)
	await tween.finished

## เปลือกตา 0 = หลับ 1 = ลืมเต็มตา
func _lids(open: float) -> void:
	lid_top.size.y = 272.0 * (1.0 - open)
	lid_bottom.size.y = lid_top.size.y
	lid_bottom.position.y = 540.0 - lid_bottom.size.y

func _open_eyes(open: float, seconds: float) -> void:
	if _gone(): return
	var tween := create_tween()
	tween.tween_method(_lids, 1.0 - lid_top.size.y / 272.0, open, seconds).set_trans(Tween.TRANS_SINE)
	await tween.finished
