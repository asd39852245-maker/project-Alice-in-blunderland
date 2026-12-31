extends "res://scripts/cutscene_player.gd"
## ฉากจบริมทะเลของ Ep 5: อลิซ วิลต์เชอร์กับดอกไม้สี่ดอก แล้วเลือกว่าจะเก็บโลกในฝันไว้หรือปล่อยไป
## GameState "ep5_sea_at" = "choice" เริ่มที่ตอนเลือกเลย (กดข้ามช่วงแรก หรือย้อนกลับจากการ์ดฉากจบ)

const Still := preload("res://scripts/house_still.gd")
const Endings := preload("res://scripts/endings.gd")
const DREAM := preload("res://shaders/dream_figure.gdshader")
const FLOWERS := preload("res://assets/cutscenes/ep5/flowers.png")
const PX := 4.0
const STAND := Vector2(824, 474)   # จุดที่หยุด ตรงกับทางแสงจันทร์
const TALK := Vector2(752, 368)    # กล้องตอนคุย ยกฉากขึ้นให้พ้นกล่องข้อความ
const WIDE := Vector2(752, 270)
const FRAME := {"stand": 0, "run": 1, "kneel": 5, "hug": 7}
## ชื่อ: [เฟรม, ท่า, ขยาย, ระยะจากกลางภาพถึงเท้า, จุดยืนบนน้ำ, ดอกไม้]
const CAST := {
	"boy": ["res://assets/characters/the_boy/the_boy_frames.tres", "rabbit_pl_stand", 2.0, 39.0, Vector2(622, 372), 0],
	"grace": ["res://assets/characters/house/grace_frames.tres", "stand_down", 4.0, 15.0, Vector2(742, 350), 1],
	"alice": ["", "stand_down", 4.0, 13.5, Vector2(906, 350), 3],
	"cat": ["res://assets/characters/cheshire/cheshire_frames.tres", "idle", 2.0, 27.5, Vector2(1022, 372), 2],
}

var phase := "walk"   # walk = เดินมา / choice = กำลังเลือก / end = หลังเลือกแล้ว
var _text: Dictionary = {}
var _figures: Dictionary = {}
var _run_frame := 0.0
var _sea_time := 0.0
var _clear := RenderingServer.get_default_clear_color()

@onready var girl: Node2D = $World/Girl
@onready var body: AnimatedSprite2D = $World/Girl/Sprite
@onready var bouquet: Sprite2D = $World/Girl/Bouquet
@onready var charles: Node2D = $World/Charles
@onready var doctor: Sprite2D = $World/Charles/Sprite
@onready var poem: CanvasLayer = $PoemLayer

func _load_steps() -> void:
	done_flag = "ep5_sea_seen"
	next_scene = Endings.CARD_SCENE
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/ep5.json"))
	if parsed is Dictionary:
		_text = parsed

func _run() -> void:
	AudioManager.play_music("sea_song", 1.5)
	if str(GameState.get_value("ep5_sea_at", "")) != "choice":
		await _arrive()
		if _gone(): return
	else:
		girl.position = STAND
		body.play("stand_up")
		_hold_flowers(true)
		camera.position = TALK
		for id: String in CAST:
			_dream(id)
		await _fade_to(0.0, 1.2)
		if _gone(): return
	await _choose()

# ---------------------------------------------------------------- เดินมาถึงทะเล

func _arrive() -> void:
	_poem()
	await _wait(0.8)
	if _gone(): return
	_fade_to(0.0, 3.0)
	await _stroll(430.0, 5.6)
	if _gone(): return
	body.play("stand_up")
	_hold_flowers(true)
	await _wait(6.0)
	if _gone(): return
	_glide(WIDE, 1.0, 7.0)
	await _stroll(STAND.x, 6.6)
	if _gone(): return
	body.play("stand_up")
	_hold_flowers(true)
	while _reading:
		await get_tree().process_frame
		if _gone(): return
	await _glide(TALK, 1.0, 1.6)
	if _gone(): return
	await _talk("sea_here")
	if _gone(): return
	for id: String in ["grace", "cat", "boy", "alice"]:
		var figure := _dream(id)
		figure.modulate.a = 0.0
		create_tween().tween_property(figure, "modulate:a", 1.0, 1.6)
		_play_sfx("music_box_chime", -8.0)
		await _wait(0.7)
		if _gone(): return
	await _wait(0.9)
	if _gone(): return
	await _talk("sea_dream")

var _reading := true
func _poem() -> void:
	await _wait(2.2)
	for line: String in _text.get("sea_poem", []):
		if _gone(): return
		await _caption(line, 22.0, 21, Color(0.93, 0.91, 1.0), 2.4)
	_reading = false

func _stroll(to_x: float, seconds: float) -> void:
	_hold_flowers(false)
	body.flip_h = false
	body.play("walk_side", 0.6)
	var tween := create_tween()
	tween.tween_property(girl, "position:x", to_x, seconds)
	var step := 0.0
	while tween.is_running():
		await get_tree().process_frame
		if _gone(): return
		step += get_process_delta_time()
		if step > 0.62:
			step = 0.0
			_play_sfx("footstep", -14.0)

## ภาพช่อมี 2 เฟรม: ตอนเดินมีแขนยื่นมาถือระดับอก ตอนหันหลังช่อโผล่พ้นผมจากด้านหน้าตัว
func _hold_flowers(back: bool) -> void:
	bouquet.frame = 1 if back else 0
	girl.move_child(bouquet, 1 if back else -1)

# ---------------------------------------------------------------- เลือก

func _choose() -> void:
	phase = "choice"
	GameState.set_value("ep5_sea_at", "choice")
	var pick: int = await DialogueBox.ask("", _text["sea_ask"], [_text["sea_keep"], _text["sea_let"]], -1)
	if _gone(): return
	phase = "end"
	GameState.set_value(Endings.NOW, "wiltshire" if pick == 0 else "liddell")
	if pick == 0:
		await _keep()
	else:
		await _let_go()
	if not _gone():
		_finish()

# ---------------------------------------------------------------- เก็บโลกในฝันไว้

## ไม่แสดงว่าเกิดอะไรขึ้นกับเธอ เห็นแค่โลกสีขาวที่ทุกคนหยุดนิ่ง แล้วคนที่มาไม่ทัน
func _keep() -> void:
	await _white(1.0, 2.6)
	if _gone(): return
	$World/Night.hide()
	bouquet.hide()
	RenderingServer.set_default_clear_color(Color(0.93, 0.92, 0.95))
	var places := {"boy": 532.0, "grace": 642.0, "alice": 862.0, "cat": 980.0}
	for id: String in _figures:
		var figure: Node2D = _figures[id]
		figure.position = Vector2(places[id], 440)
		figure.get_node("Water").hide()
		(figure.get_node("Body").material as ShaderMaterial).set_shader_parameter("still", 1.0)
		figure.get_node("Body").pause()
	girl.position = Vector2(752, 452)
	girl.get_node("Shadow").hide()
	body.play("stand_down")
	camera.position = Vector2(612, 368)  # ทุกคนอยู่ขวาของภาพคนพูด
	await _white(0.0, 2.0)
	if _gone(): return
	await _talk("keep_a")
	if _gone(): return
	AudioManager.stop_music(2.5)
	await _wait(2.8)
	if _gone(): return
	_glide(Vector2(608, 372), 1.14, 9.0)
	await _talk("keep_b")
	if _gone(): return
	await _wait(0.8)
	if _gone(): return
	await _fade_to(1.0, 0.05)
	if _gone(): return
	# เช้าสีเทา ชายหาดว่างเปล่า
	RenderingServer.set_default_clear_color(Color.BLACK)
	AudioManager.play_music("sea", 2.5)
	$World/Grey.show()
	$World/Dream.hide()
	girl.hide()
	for i in 4:
		_flower(i, Vector2(776 + i * 58, 456 + (i % 2) * 12), [1.4, -1.7, 1.2, -1.3][i])
	camera.zoom = Vector2.ONE
	camera.position = WIDE
	await _wait(2.6)
	if _gone(): return
	await _fade_to(0.0, 3.0)
	if _gone(): return
	await _wait(2.2)
	if _gone(): return
	await _run_in(560.0, 2.1)
	if _gone(): return
	_glide(TALK, 1.0, 1.0)
	await _talk("keep_c")
	if _gone(): return
	await _wait(1.6)
	if _gone(): return
	await _run_in(716.0, 1.5)
	if _gone(): return
	await _wait(1.0)
	if _gone(): return
	doctor.frame = FRAME["kneel"]
	await _wait(1.6)
	if _gone(): return
	doctor.frame = FRAME["kneel"] + 1
	await _talk("keep_d")
	if _gone(): return
	_glide(WIDE, 1.0, 5.0)
	await _wait(2.2)
	if _gone(): return
	await _fade_to(1.0, 2.6)
	if _gone(): return
	for line: String in _text["keep_end"]:
		await _caption(line, 236.0, 23, Color(0.9, 0.88, 0.94), 2.6)
		if _gone(): return
	await _note()

func _note() -> void:
	_caption(_text["note"], 218.0, 20, Color(0.92, 0.89, 0.96), 5.6)
	await _caption(_text["note_small"], 262.0, 18, Color(1.0, 0.86, 0.45), 5.6)

# ---------------------------------------------------------------- ปล่อยไป

func _let_go() -> void:
	await _talk("let_a")
	if _gone(): return
	bouquet.hide()
	var held := {}
	for id: String in CAST:
		held[id] = _flower(CAST[id][5], STAND + Vector2(38 + CAST[id][5] * 7, -44 - (CAST[id][5] % 2) * 8), 0.0)
	for id: String in ["grace", "cat", "boy"]:
		await _talk("let_" + id)
		if _gone(): return
		_release(held[id], _figures[id])
		await _wait(1.0)
		if _gone(): return
		await _dissolve(_figures[id])
		if _gone(): return
		await _wait(0.4)
		if _gone(): return
	await _talk("let_alice")
	if _gone(): return
	# คนสุดท้ายไม่หายไปไหน เดินกลับเข้ามาเป็นคนเดียวกัน
	var last: Node2D = _figures["alice"]
	_release(held["alice"], last)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(last, "position", STAND + Vector2(0, -22), 2.6)
	tween.parallel().tween_property(last.get_node("Water"), "modulate:a", 0.0, 1.2)
	await _wait(1.7)
	if _gone(): return
	await _dissolve(last)
	if _gone(): return
	await _wait(0.6)
	if _gone(): return
	await _talk("let_b")
	if _gone(): return
	await _fade_to(1.0, 2.2)
	if _gone(): return
	var still := Still.new()
	add_child(still)
	await still.open("still_float.jpg", Vector3(0.5, 0.42, 1.12), Vector3(0.5, 0.52, 1.0), 16.0, 2.6)
	if _gone(): return
	await _wait(1.6)
	if _gone(): return
	await _talk("float_a")
	if _gone(): return
	await _wait(1.0)
	if _gone(): return
	await _talk("float_b")
	if _gone(): return
	# รุ่งเช้า
	$World/Night.hide()
	$World/Rise.show()
	$World/Dream.hide()
	girl.hide()
	charles.show()
	charles.position = Vector2(792, 482)
	camera.position = Vector2(780, 300)
	fade.color.a = 0.0
	flash.color = Color(1, 0.96, 0.9, 1.0)
	await still.close(1.2)
	if _gone(): return
	_breathe()
	await _white(0.0, 2.4)
	if _gone(): return
	await _wait(1.4)
	if _gone(): return
	await _glide(Vector2(740, 372), 1.0, 2.0)
	if _gone(): return
	await _talk("hug")
	if _gone(): return
	_glide(Vector2(780, 270), 1.0, 5.0)
	await _wait(1.4)
	for line: String in _text["let_end"]:
		if _gone(): return
		await _caption(line, 26.0, 22, Color(1.0, 0.97, 0.9), 2.4)
	if _gone(): return
	await _fade_to(1.0, 2.6)

# ---------------------------------------------------------------- คนในฝัน

func _dream(id: String) -> Node2D:
	var info: Array = CAST[id]
	var figure := Node2D.new()
	figure.name = id
	figure.position = info[4]
	$World/Dream.add_child(figure)
	for part in ["Water", "Body"]:
		var sprite := AnimatedSprite2D.new()
		if id == "alice":
			var model := (load("res://scenes/player/alice_sprite.tscn") as PackedScene).instantiate() as AnimatedSprite2D
			sprite.sprite_frames = model.sprite_frames
			model.free()
		else:
			sprite.sprite_frames = load(info[0])
		sprite.name = part
		sprite.scale = Vector2(info[2], info[2])
		sprite.position.y = -info[3] * info[2]
		var paint := ShaderMaterial.new()
		paint.shader = DREAM
		paint.set_shader_parameter("phase", info[4].x * 0.013)
		if part == "Water":
			sprite.flip_v = true
			sprite.scale.y *= 0.6
			sprite.position.y = info[3] * info[2] * 0.6 - 2.0
			paint.set_shader_parameter("water", 1.0)
		sprite.material = paint
		figure.add_child(sprite)
		sprite.play(info[1])
	_figures[id] = figure
	return figure

func _dissolve(figure: Node2D) -> void:
	_play_sfx("music_box_chime", -5.0)
	_sparks(figure.position + Vector2(0, -60))
	var tween := create_tween()
	tween.tween_method(func(gone: float) -> void:
		for part in ["Body", "Water"]:
			(figure.get_node(part).material as ShaderMaterial).set_shader_parameter("gone", gone), 0.0, 1.0, 2.2)
	await tween.finished
	figure.hide()

func _sparks(at: Vector2) -> void:
	var dust := CPUParticles2D.new()
	dust.position = at
	dust.amount = 26
	dust.lifetime = 2.6
	dust.one_shot = true
	dust.explosiveness = 0.35
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(44, 64)
	dust.direction = Vector2.UP
	dust.spread = 24.0
	dust.gravity = Vector2(6, -14)
	dust.initial_velocity_min = 14.0
	dust.initial_velocity_max = 46.0
	dust.scale_amount_min = PX
	dust.scale_amount_max = PX
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.98, 0.9, 1))
	ramp.set_color(1, Color(0.72, 0.74, 1.0, 0))
	dust.color_ramp = ramp
	$World/Shore.add_child(dust)
	dust.finished.connect(dust.queue_free)

func _flower(i: int, at: Vector2, turn: float) -> Sprite2D:
	var flower := Sprite2D.new()
	flower.texture = FLOWERS
	flower.hframes = 4
	flower.frame = i
	flower.scale = Vector2(PX, PX)
	flower.position = at
	flower.rotation = snappedf(turn, PI / 2.0)
	$World.add_child(flower)
	return flower

## ดอกไม้ลอยจากมือไปหาเจ้าของ แล้วจางเป็นแสง
func _release(flower: Sprite2D, to: Node2D) -> void:
	var goal := to.position + Vector2(0, -70)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(flower, "position", (flower.position + goal) / 2.0 + Vector2(0, -56), 1.0)
	tween.tween_property(flower, "position", goal, 1.0)
	tween.tween_property(flower, "modulate:a", 0.0, 0.7)
	tween.tween_callback(flower.queue_free)

# ---------------------------------------------------------------- ชาร์ล

func _run_in(to_x: float, seconds: float) -> void:
	charles.show()
	if charles.position.x < 310.0:
		charles.position.x = 230.0
	var tween := create_tween()
	tween.tween_property(charles, "position:x", to_x, seconds)
	var last := -1
	while tween.is_running():
		await get_tree().process_frame
		if _gone(): return
		_run_frame += get_process_delta_time() * 9.0
		doctor.frame = FRAME["run"] + int(_run_frame) % 4
		if int(_run_frame) % 2 == 0 and int(_run_frame) != last:
			last = int(_run_frame)
			_play_sfx("footstep", -8.0)
	doctor.frame = FRAME["stand"]

func _breathe() -> void:
	while not _gone():
		doctor.frame = FRAME["hug"]
		await _wait(1.1)
		if _gone(): return
		doctor.frame = FRAME["hug"] + 1
		await _wait(0.9)

# ---------------------------------------------------------------- เครื่องมือ

func _process(delta: float) -> void:
	if phase != "choice":
		super._process(delta)
	_sea_time += delta
	for time_of_day in $World.get_children():
		if time_of_day.has_node("Sea"):
			(time_of_day.get_node("Sea") as Sprite2D).frame = int(_sea_time * 4.5) % 8

## กดข้ามช่วงแรก = ไปที่ตอนเลือก กดข้ามหลังเลือก = ไปการ์ดฉากจบ ไม่ข้ามการเลือกให้เอง
func _finish(path: String = "") -> void:
	if phase == "walk" and not _done:
		_done = true
		_stop_cutscene_sfx(0.0)
		GameState.set_value("ep5_sea_at", "choice")
		get_tree().change_scene_to_file(scene_file_path)
		return
	super._finish(path)

func _exit_tree() -> void:
	RenderingServer.set_default_clear_color(_clear)
	super._exit_tree()

func _gone() -> bool:
	return _skipping or _done or not is_inside_tree()

func _talk(id: String) -> void:
	for block: Variant in _text.get(id, []):
		if _gone(): return
		await DialogueBox.play_blocks([block])

func _white(alpha: float, seconds: float) -> void:
	flash.color = Color(0.93, 0.92, 0.95, flash.color.a)
	var tween := create_tween()
	tween.tween_property(flash, "color:a", alpha, seconds)
	await tween.finished

func _glide(at: Vector2, zoom: float, seconds: float) -> void:
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tween.tween_property(camera, "position", at, seconds)
	tween.tween_property(camera, "zoom", Vector2(zoom, zoom), seconds)
	await tween.finished

## ข้อความลอยบนจอ ค่อยๆ ขึ้น ค้างไว้ แล้วจาง
func _caption(text: String, top: float, font_size: int, color: Color, hold: float) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.12, 0.75))
	label.add_theme_constant_override("outline_size", 5)
	label.modulate.a = 0.0
	poem.add_child(label)
	create_tween().tween_property(label, "modulate:a", 1.0, 1.0)
	await _wait(1.0 + hold)
	if _gone(): return
	create_tween().tween_property(label, "modulate:a", 0.0, 0.7)
	await _wait(0.8)
	if is_instance_valid(label): label.queue_free()
