extends Control
## ฉากเปิดเกม (ประมาณ 37 วินาที) เล่นก่อนเข้าเมนู กดปุ่มใดก็ได้เพื่อข้าม
## คำพูดหกบรรทัดของผู้ใช้ หนึ่งช็อตต่อหนึ่งบรรทัด: นาฬิกา -> กรง -> ตาชั่ง -> สลาย -> ประตูกรงเปิด -> กรงว่าง -> ชื่อเกม
## ภาพใน assets/cutscenes/opening/
## ห้ามเฉลยตอนจบ: ไม่มีตรอก ชายที่หน้าต่าง เตียง เสียงเครื่องวัดหัวใจ หรือคำว่าหลับ ฝัน ตื่น ในฉากนี้

const SONG := "opening"  # แต่งให้ตรงช็อต: กรง 5.6 วิ, ตาชั่ง 12.9, สลาย 16.4, อิสระ 19.8 (นกบิน 23.2), กรงว่าง 26.9, ชื่อเกม 32.3
const NEXT := "res://scenes/ui/main_menu.tscn"
const PICTURES := "res://assets/cutscenes/opening/"
const FAR := "res://assets/maps/far/"
const WATCH := preload("res://assets/cutscenes/hospital/watch_big.png")
const ALICE := preload("res://scenes/player/alice_sprite.tscn")
const SIZE := Vector2(960, 540)
const PALE := Color(0.93, 0.9, 1.0)
const DIM := Color(0.3, 0.27, 0.5, 0.75)
const GOLD := Color(0.93, 0.7, 0.28)
const TEXT_Y := 428.0
const ONE_LINE := 462.0  # ช็อตที่มีคำบรรทัดเดียว
const LINE := 40.0  # ระยะระหว่างบรรทัดแรกกับบรรทัดที่สอง
const DIAL := Vector2(480, 208)
## จุดกลางขอบบนของจานตาชั่งซ้ายและขวา ในภาพ scale_0 ถึง scale_5
const PANS := [[Vector2i(43, 105), Vector2i(197, 63)], [Vector2i(41, 98), Vector2i(199, 70)], [Vector2i(40, 91), Vector2i(200, 77)],
	[Vector2i(40, 84), Vector2i(200, 84)], [Vector2i(40, 77), Vector2i(200, 91)], [Vector2i(41, 70), Vector2i(199, 98)]]
## พิกเซลหลุดหายทีละก้อนจากขวาไปซ้าย ขอบที่กำลังหายเรืองแสง
const MELT := "shader_type canvas_item;
uniform float gone = 0.0;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 g = floor(UV / TEXTURE_PIXEL_SIZE);
	float d = (1.0 - UV.x) * 0.8 + UV.y * 0.2 + rnd(floor(g / 5.0)) * 0.16 + rnd(g) * 0.14;
	if (d < gone * 1.3) COLOR.a = 0.0;
	else if (d < gone * 1.3 + 0.045) COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.86, 0.62), 0.8);
}
"

var shot := ""  # ชื่อช็อตปัจจุบัน (ให้เทสต์อ่าน)
var _leaving := false
var _stage: Control
var _words: Label
var _words2: Label
var _talk: Tween
var _skip_hint: Label
var _black: ColorRect
var _hands: Node2D
var _fade: Tween
var _tries: Array[AnimatedSprite2D] = []
var _birds: SpriteFrames
var _minutes := 0.0
var _spin := 0.0
var _clock := 0.0  # เวลาจริงตั้งแต่เพลงเริ่ม
var _due := 0.0  # เวลาที่ช็อตควรมาถึง ให้ภาพตรงกับเพลงเสมอแม้เครื่องช้า

func _ready() -> void:
	add_to_group("no_hud")
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := _rect(Color(0.012, 0.006, 0.024))
	add_child(back)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_black = _rect(Color(0.012, 0.006, 0.024))
	add_child(_black)
	_words = _label(27, PALE)
	_words2 = _label(27, PALE)
	for w: Label in [_words, _words2]:
		w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(w)
	_place_words(TEXT_Y)
	_skip_hint = _label(13, PALE)
	_skip_hint.modulate.a = 0.0
	_skip_hint.text = "กดปุ่มใดก็ได้เพื่อข้าม"
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.offset_left = -190
	_skip_hint.offset_top = -34
	_skip_hint.offset_right = -14
	add_child(_skip_hint)
	var hint := create_tween()
	hint.tween_property(_skip_hint, "modulate:a", 0.55, 1.0).set_delay(1.2)
	hint.tween_property(_skip_hint, "modulate:a", 0.0, 1.5).set_delay(5.0)
	_play.call_deferred()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		_leave()

func _process(delta: float) -> void:
	_clock += delta
	if _hands and is_instance_valid(_hands):
		var before := floori(_minutes / 5.0)
		_minutes += delta * _spin
		if _spin != 0.0 and floori(_minutes / 5.0) != before: _light_try(before)
		_hands.queue_redraw()

# ---------------------------------------------------------------- ลำดับช็อต

func _play() -> void:
	for step: Callable in [_again, _cage, _price, _lose, _free, _stay, _title]:
		await step.call()
		if _leaving: return
	_leave(1.2)

## 1. "ไม่ว่าจะอีกกี่ครั้ง" อลิซสิบสองคนบนหน้าปัด เข็มผ่านใครคนนั้นสว่าง แล้วทุกอย่างหมุนย้อนกลับไปเริ่มใหม่
func _again() -> void:
	_begin("again")
	AudioManager.play_music(SONG, 0.0)
	_clock = 0.0
	_glow(DIAL, Vector2(3.6, 2.0), Color(0.42, 0.28, 0.78, 0.38))
	var ring := Node2D.new()
	ring.y_sort_enabled = true
	_stage.add_child(ring)
	var holder := Node2D.new()
	holder.position = DIAL
	ring.add_child(holder)
	var dial := Sprite2D.new()
	dial.texture = WATCH
	dial.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dial.modulate = Color(0.78, 0.74, 0.94)
	holder.add_child(dial)
	_hands = Node2D.new()
	_hands.position = Vector2(0, 16)
	_hands.draw.connect(_draw_hands)
	holder.add_child(_hands)
	_tries.clear()
	for k in 12:
		var way := Vector2.UP.rotated(TAU * k / 12.0)
		var near := 0.5 + way.y * 0.5
		var alice := _alice("stand_down", DIAL + Vector2(0, -8) + way * Vector2(350, 148), lerpf(1.9, 2.7, near))
		alice.modulate = DIM
		ring.add_child(alice)
		_tries.append(alice)
	_minutes = -5.0
	_spin = 0.0
	_lift(1.0)
	for k in 4:
		if k == 1: _say("ไม่ว่าจะอีกกี่ครั้ง...\nฉันก็จะช่วยเธอ", 1.3)
		AudioManager.play_sfx("watch_tick", -7.0)
		_minutes += 5.0
		_light_try(k)
		await _wait(0.85)
		if _leaving: return
	create_tween().tween_property(self, "_spin", -170.0, 1.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	for gap: float in [0.36, 0.3, 0.24, 0.2, 0.16, 0.13, 0.1, 0.1, 0.1, 0.1, 0.1]:
		AudioManager.play_sfx("watch_tick", -9.0)
		await _wait(gap)
		if _leaving: return
	await _drop(0.35)

func _light_try(k: int) -> void:
	var alice := _tries[posmod(k, 12)]
	if not is_instance_valid(alice): return
	alice.modulate = Color(1.15, 1.08, 1.2)
	create_tween().tween_property(alice, "modulate", DIM, 0.8 if absf(_spin) < 20.0 else 0.35)

func _draw_hands() -> void:
	var dark := Color(0.16, 0.1, 0.18)
	for hand: Array in [[_minutes / 60.0, 58.0, 5.0], [(_minutes / 60.0) / 12.0, 36.0, 7.0]]:
		_hands.draw_line(Vector2.ZERO, Vector2.UP.rotated(TAU * float(hand[0])) * float(hand[1]), dark, hand[2])
	_hands.draw_circle(Vector2.ZERO, 6.0, dark)

## 2. "สถานที่แบบนี้" อลิซในกรงกลางห้องที่ลอยไม่รู้จบ แล้วมีแสงดวงเล็กลอยตามเส้นด้ายสีทองมาหา
func _cage() -> void:
	_begin("cage")
	var world := Node2D.new()
	world.position = Vector2(480, 214)
	world.scale = Vector2.ONE * 1.02
	_stage.add_child(world)
	var islands := [["school_courtyard", -560, -400, 0.42], ["bedroom", 0, -520, 0.34], ["vacant_room", 560, -380, 0.42], ["school_classroom", -820, -40, 0.55], ["school_auditorium", 830, -30, 0.55],
		["kitchen_room", -500, 330, 0.62], ["theatre", 560, 350, 0.62], ["memory_parlor", 20, 500, 0.5]]
	for e: Array in islands:
		var room := Sprite2D.new()
		room.texture = load(FAR + str(e[0]) + ".png")
		room.position = Vector2(e[1], e[2])
		room.scale = Vector2.ONE * float(e[3])
		room.modulate = Color(0.62, 0.58, 0.86) if float(e[3]) < 0.6 else Color(0.8, 0.76, 1.0)
		world.add_child(room)
		var float_ := room.create_tween().set_loops()
		float_.tween_property(room, "position:y", float(e[2]) - 12.0, 1.9 + float(e[3])).set_trans(Tween.TRANS_SINE)
		float_.tween_property(room, "position:y", float(e[2]) + 12.0, 1.9 + float(e[3])).set_trans(Tween.TRANS_SINE)
	var thread := Curve2D.new()
	for p: Array in [[Vector2(-1100, 330), Vector2(180, 60)], [Vector2(-640, 250), Vector2(150, -120)], [Vector2(-330, 90), Vector2(110, 90)], [Vector2(-60, 96), Vector2(60, 0)]]:
		thread.add_point(p[0], -(p[1] as Vector2), p[1])
	var glow := Line2D.new()
	var line := Line2D.new()
	for l: Line2D in [glow, line]: world.add_child(l)
	glow.width = 20.0
	glow.default_color = Color(GOLD, 0.16)
	line.width = 4.0
	line.default_color = Color(1.0, 0.84, 0.46)
	var halo := Sprite2D.new()
	halo.texture = _radial(PackedColorArray([Color(0.6, 0.46, 1.0, 0.5), Color(0.6, 0.46, 1.0, 0.0)]), PackedFloat32Array([0.0, 1.0]))
	halo.scale = Vector2(2.4, 2.4)
	world.add_child(halo)
	var cage := _caged(world, 3.0)
	var sway := cage.create_tween().set_loops()
	sway.tween_property(cage, "rotation", 0.022, 1.7).set_trans(Tween.TRANS_SINE)
	sway.tween_property(cage, "rotation", -0.022, 1.7).set_trans(Tween.TRANS_SINE)
	var wisp := _wisp(world, 3.2)
	wisp.visible = false
	_dust(Vector2(0, -26))
	_shade()
	_lift(0.9)
	await _wait(0.5)
	if _leaving: return
	_say("ไม่ว่าจะต้องติดอยู่ในสถานที่แบบนี้อีกนานแค่ไหน\nฉันก็จะหาทางพาเธอออกไป", 2.5)
	await _wait(1.0)
	if _leaving: return
	create_tween().tween_property(world, "scale", Vector2.ONE * 0.62, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(1.0)
	if _leaving: return
	wisp.visible = true
	var run := func(t: float) -> void:
		var here := t * thread.get_baked_length()
		var points := PackedVector2Array()
		for k in 61: points.append(thread.sample_baked(minf(here + 26.0, thread.get_baked_length()) * k / 60.0))
		line.points = points
		glow.points = points
		wisp.position = thread.sample_baked(here) + Vector2(0, -10)
	run.call(0.0)
	var go := create_tween()
	go.tween_method(run, 0.0, 1.0, 3.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	create_tween().tween_property(halo, "modulate", Color(1.9, 1.5, 0.8), 1.4).set_delay(2.6)
	await _wait(4.2)
	if _leaving: return
	await _drop(0.6)

## กรงนก มีอลิซอยู่ข้างในเมื่อ held จุด (0, 0) คือกลางกรง
func _caged(where: Node, zoom: float, held := true) -> Node2D:
	var cage := Node2D.new()
	cage.scale = Vector2.ONE * zoom
	where.add_child(cage)
	cage.add_child(_art("cage_back", 1.0))
	if held: cage.add_child(_alice("stand_down", Vector2(0, 32), 1.0))
	cage.add_child(_art("cage_front", 1.0))
	return cage

## 3. "แลกด้วยอะไรก็ตาม" ตาชั่ง ข้างหนึ่งคืออลิซ อีกข้างคือทุกอย่างที่คนพูดมี นาฬิกาเป็นชิ้นสุดท้าย
func _price() -> void:
	_begin("price")
	_stage.add_child(_art("clock_wall", 3.0, SIZE * 0.5))
	var table := Node2D.new()
	table.position = Vector2(120, 6)
	table.scale = Vector2(3, 3)
	_stage.add_child(table)
	var alice := _alice("stand_down", Vector2.ZERO, 1.0)
	var things := [[_art("rose", 1.0), Vector2(-17, -11)], [_art("key", 1.0), Vector2(20, -13)], [_art("watch_drop", 1.0), Vector2(1, -18)]]
	table.add_child(alice)
	for t: Array in things: table.add_child(t[0])
	var beam := _art("scale_0", 1.0, Vector2(120, 70))
	table.add_child(beam)
	var wisp := _wisp(table, 1.0)
	var tilt := func(k: int) -> void:
		beam.texture = load(PICTURES + "scale_%d.png" % k)
		alice.position = Vector2(PANS[k][0]) + Vector2(0, -13)
		for t: Array in things:
			if t[0] != things[2][0] or k > 0: (t[0] as Node2D).position = Vector2(PANS[k][1]) + (t[1] as Vector2)
	var watch := things[2][0] as Sprite2D
	var lower := func(y: float) -> void:
		wisp.position = Vector2(PANS[0][1]) + Vector2(1, y - 25)
		if watch.has_meta("free"): return
		watch.position = Vector2(PANS[0][1]) + Vector2(1, y)
	tilt.call(0)
	lower.call(-70.0)
	var warm := Sprite2D.new()
	warm.texture = _radial(PackedColorArray([Color(1.0, 0.86, 0.6, 0.55), Color(1.0, 0.86, 0.6, 0.0)]), PackedFloat32Array([0.0, 1.0]))
	warm.scale = Vector2(1.7, 1.9)
	warm.position = Vector2(240, 170)
	warm.modulate.a = 0.0
	_stage.add_child(warm)
	_dust(Vector2(0, -14))
	_shade()
	_lift(0.35)
	_place_words(ONE_LINE)
	var down := create_tween()
	down.tween_method(lower, -70.0, -18.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _wait(0.4)
	if _leaving: return
	_say("ต่อให้ต้องแลกด้วยอะไรก็ตาม")
	await _wait(0.85)
	if _leaving: return
	watch.set_meta("free", true)
	AudioManager.play_sfx("watch_tick", 0.0)
	create_tween().tween_property(wisp, "position", Vector2(120, 34), 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	create_tween().tween_property(warm, "modulate:a", 1.0, 1.2)
	for k: int in [1, 2, 3, 4, 5, 4]:
		tilt.call(k)
		await _wait(0.13)
		if _leaving: return
	await _wait(1.1)
	if _leaving: return
	await _drop(0.3)

## 4. "สูญเสียทุกสิ่ง" กุหลาบ กุญแจ และนาฬิกาจากตาชั่ง สลายเป็นละอองทีละชิ้น ปลิวไปหากรงที่อยู่ไกล ๆ
func _lose() -> void:
	_begin("lose")
	var back := _art("clock_wall", 3.0, SIZE * 0.5)
	back.modulate = Color(0.55, 0.6, 0.9)
	_stage.add_child(back)
	_glow(Vector2(715, 190), Vector2(1.7, 1.7), Color(1.0, 0.8, 0.5, 0.5))
	var far := _caged(_stage, 2.0)
	far.position = Vector2(715, 185)
	var lost: Array[ShaderMaterial] = []
	_spin = 0.0
	_minutes = 250.0
	for e: Array in [["rose", 5.0, Vector2(150, 300)], ["key", 5.0, Vector2(455, 290)], ["", 1.0, Vector2(300, 205)]]:
		var thing := _art(str(e[0]), e[1], e[2]) if e[0] != "" else Sprite2D.new()
		if e[0] == "":
			thing.texture = WATCH
			thing.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			thing.position = e[2]
			_hands = Node2D.new()
			_hands.position = Vector2(0, 16)
			_hands.draw.connect(_draw_hands)
			thing.add_child(_hands)
		thing.modulate = Color(0.9, 0.86, 1.0)
		var melt := ShaderMaterial.new()
		melt.shader = Shader.new()
		melt.shader.code = MELT
		thing.material = melt
		lost.append(melt)
		_stage.add_child(thing)
		var bob := thing.create_tween().set_loops()
		bob.tween_property(thing, "position:y", thing.position.y - 7.0, 1.1).set_trans(Tween.TRANS_SINE)
		bob.tween_property(thing, "position:y", thing.position.y, 1.1).set_trans(Tween.TRANS_SINE)
	var ash := CPUParticles2D.new()
	ash.position = Vector2(340, 250)
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ash.emission_rect_extents = Vector2(170, 110)
	ash.amount = 150
	ash.lifetime = 2.2
	ash.direction = Vector2(1, -0.55)
	ash.spread = 22.0
	ash.gravity = Vector2(40, -40)
	ash.initial_velocity_min = 70.0
	ash.initial_velocity_max = 210.0
	ash.scale_amount_min = 3.0
	ash.scale_amount_max = 6.0
	ash.color_initial_ramp = Gradient.new()
	ash.color_initial_ramp.colors = PackedColorArray([Color(0.95, 0.94, 1.0), Color(0.78, 0.2, 0.34)])
	ash.color_ramp = Gradient.new()
	ash.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	ash.emitting = false
	_stage.add_child(ash)
	_shade()
	_place_words(ONE_LINE)
	_lift(0.35)
	await _wait(0.35)
	if _leaving: return
	_say("ต่อให้ฉันต้องสูญเสียทุกสิ่ง...")
	ash.emitting = true
	AudioManager.play_sfx("vanish", -10.0)
	for k in 3:
		create_tween().tween_method(func(v: float) -> void: lost[k].set_shader_parameter("gone", v), 0.0, 1.05, 1.5).set_delay(0.1 + 0.55 * k)
	create_tween().tween_property(self, "_minutes", 190.0, 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	create_tween().tween_property(_hands, "modulate:a", 0.0, 0.5).set_delay(1.75)
	await _wait(2.73)
	if _leaving: return
	await _drop(0.35)

## 5. "เป็นอิสระ" ประตูกรงเปิด อลิซเดินออกไปหาแสง นกบินตาม
func _free() -> void:
	_begin("free")
	var scene := Node2D.new()
	scene.scale = Vector2(3.15, 3.15)
	scene.position = Vector2(480, 262)
	_stage.add_child(scene)
	var sky := _art("sky", 1.0)
	sky.modulate = Color(0.5, 0.44, 0.66)
	scene.add_child(sky)
	var birds := Node2D.new()
	scene.add_child(birds)
	var door := _art("door_0", 1.0)
	scene.add_child(door)
	var wall := _art("cage_wall", 1.0)
	wall.modulate = Color(0.75, 0.68, 0.9)
	scene.add_child(wall)
	var alice := _alice("stand_up", Vector2(0, 40), 1.0)
	alice.modulate = Color(0.62, 0.55, 0.8)
	scene.add_child(alice)
	_shade()
	_place_words(ONE_LINE)
	_lift(0.4)
	await _wait(0.5)
	if _leaving: return
	_say("ถ้าหากมันทำให้เธอเป็นอิสระได้")
	AudioManager.play_sfx("door_unlock", -6.0)
	await _wait(0.45)
	if _leaving: return
	AudioManager.play_sfx("door_open", -6.0)
	var light := create_tween().set_parallel()
	light.tween_property(sky, "modulate", Color(1.12, 1.06, 1.05), 1.6)
	light.tween_property(wall, "modulate", Color(1.1, 1.0, 1.0), 1.6)
	light.tween_property(alice, "modulate", Color(1.0, 0.88, 0.92), 1.6)
	for k in 4:
		door.texture = load(PICTURES + "door_%d.png" % (k + 1))
		await _wait(0.13)
		if _leaving: return
	await _wait(0.4)
	if _leaving: return
	alice.play("walk_up")
	var walk := create_tween()
	walk.tween_property(alice, "position", Vector2(0, 30), 0.9)
	walk.tween_callback(func() -> void: scene.move_child(alice, birds.get_index() + 1))
	walk.tween_property(alice, "position", Vector2(0, 15), 3.0)
	walk.parallel().tween_property(alice, "scale", Vector2(0.55, 0.55), 3.0)
	walk.parallel().tween_property(alice, "modulate", Color(1.25, 1.12, 1.05, 0.9), 3.0)
	create_tween().tween_property(scene, "scale", Vector2(3.5, 3.5), 4.8).set_trans(Tween.TRANS_SINE)
	await _wait(1.56)
	if _leaving: return
	for k in 16:
		var bird := AnimatedSprite2D.new()
		bird.sprite_frames = _bird_frames()
		bird.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var side := -1.0 if k % 2 else 1.0
		bird.position = Vector2(side * (14.0 + 5.0 * (k % 5)), 34.0 + (k % 3) * 5.0)
		bird.scale = Vector2.ONE * (1.0 if k % 3 else 1.4)
		birds.add_child(bird)
		bird.play("fly", 0.8 + 0.09 * (k % 5))
		var up := create_tween().set_parallel()
		var late := 0.05 * k
		up.tween_property(bird, "position:x", side * (22.0 + 9.0 * k) * (0.35 if k % 4 == 0 else 1.0), 3.6).set_delay(late)
		up.tween_property(bird, "position:y", -96.0 - 4.0 * (k % 6), 3.6).set_delay(late).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _wait(3.2)
	if _leaving: return
	await _drop(0.5)

func _bird_frames() -> SpriteFrames:
	if _birds: return _birds
	_birds = SpriteFrames.new()
	_birds.add_animation("fly")
	_birds.set_animation_speed("fly", 9.0)
	for k: int in [0, 1, 2, 1]: _birds.add_frame("fly", load(PICTURES + "bird_%d.png" % k))
	return _birds

## 6. "ฉันก็ยินดี" กรงว่างแล้ว เหลือแสงดวงเล็กอยู่ข้างในแทนอลิซ แล้วค่อย ๆ ดับไปพร้อมฟ้า
func _stay() -> void:
	_begin("stay")
	var room := Node2D.new()
	room.position = SIZE * 0.5
	_stage.add_child(room)
	var sky := _art("sky", 3.3, Vector2(0, -34))
	sky.modulate = Color(0.6, 0.5, 0.78)
	room.add_child(sky)
	for k in 5:
		var bird := AnimatedSprite2D.new()
		bird.sprite_frames = _bird_frames()
		bird.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bird.scale = Vector2.ONE * 2.2
		bird.position = Vector2(215 + 38 * k, -120 - 22 * (k % 3))
		room.add_child(bird)
		bird.play("fly", 0.8 + 0.08 * k)
		bird.create_tween().tween_property(bird, "position", bird.position + Vector2(150, -105), 5.0)
	var cage := _caged(room, 3.0, false)
	cage.position = Vector2(0, -85)
	var wisp := _wisp(cage, 1.8)
	wisp.position = Vector2(0, 27)
	cage.move_child(wisp, 1)
	var sway := cage.create_tween().set_loops()
	sway.tween_property(cage, "rotation", 0.02, 1.6).set_trans(Tween.TRANS_SINE)
	sway.tween_property(cage, "rotation", -0.02, 1.6).set_trans(Tween.TRANS_SINE)
	_dust(Vector2(0, -14))
	_shade()
	_place_words(ONE_LINE)
	_lift(0.8)
	create_tween().tween_property(room, "scale", Vector2(1.07, 1.07), 5.4).set_trans(Tween.TRANS_SINE)
	await _wait(0.9)
	if _leaving: return
	_say("ฉันก็ยินดี...")
	await _wait(1.9)
	if _leaving: return
	AudioManager.play_sfx("door_thud", -8.0)
	var dark := create_tween().set_parallel()
	dark.tween_property(sky, "modulate", Color(0.2, 0.16, 0.36), 1.5)
	dark.tween_property(cage.get_child(0), "modulate", Color(0.4, 0.36, 0.6), 1.5)
	dark.tween_property(cage.get_child(2), "modulate", Color(0.4, 0.36, 0.6), 1.5)
	dark.tween_property(wisp, "modulate:a", 0.0, 1.0).set_delay(1.3)
	await _wait(1.6)
	if _leaving: return
	await _drop(1.0)

## แสงดวงเล็กแทนคนพูด ไม่บอกว่าเป็นใคร
func _wisp(where: Node, zoom: float) -> Node2D:
	var wisp := Node2D.new()
	wisp.scale = Vector2.ONE * zoom
	where.add_child(wisp)
	var halo := Sprite2D.new()
	halo.texture = _radial(PackedColorArray([Color(1.0, 0.86, 0.55, 0.7), Color(1.0, 0.7, 0.4, 0.2), Color(1.0, 0.6, 0.4, 0.0)]), PackedFloat32Array([0.0, 0.4, 1.0]))
	halo.scale = Vector2.ONE * 0.19
	wisp.add_child(halo)
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 3.0)
	for k in 2: frames.add_frame("default", load(PICTURES + "wisp_%d.png" % k))
	var star := AnimatedSprite2D.new()
	star.sprite_frames = frames
	star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wisp.add_child(star)
	star.play()
	var pulse := halo.create_tween().set_loops()
	pulse.tween_property(halo, "scale", Vector2.ONE * 0.23, 0.7).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(halo, "scale", Vector2.ONE * 0.19, 0.7).set_trans(Tween.TRANS_SINE)
	return wisp

## 7. ชื่อเกม
func _title() -> void:
	_begin("title")
	_glow(SIZE * 0.5, Vector2(4.6, 2.3), Color(0.42, 0.24, 0.7, 0.34))
	_dust(Vector2(0, -14))
	var name_ := _label(64, Color(1, 0.97, 0.88))
	name_.text = "Alice in Blunderland"
	name_.add_theme_color_override("font_shadow_color", Color(GOLD, 0.75))
	name_.add_theme_constant_override("shadow_offset_x", 4)
	name_.add_theme_constant_override("shadow_offset_y", 3)
	name_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	name_.offset_bottom = -30
	name_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_.visible_ratio = 0.0
	_stage.add_child(name_)
	var line := ColorRect.new()
	line.color = GOLD
	line.position = Vector2(480, 304)
	line.size = Vector2(0, 2)
	_stage.add_child(line)
	_lift(0.3)
	var show_ := create_tween().set_parallel()
	show_.tween_property(name_, "visible_ratio", 1.0, 1.3)
	show_.tween_property(line, "size:x", 520.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	show_.tween_property(line, "position:x", 220.0, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _wait(4.6)

# ---------------------------------------------------------------- ตัวช่วย

func _leave(fade := 0.3) -> void:
	if _leaving:
		return
	_leaving = true
	AudioManager.stop_music(fade)
	if _fade: _fade.kill()
	var out := create_tween()
	out.tween_property(_black, "color:a", 1.0, 0.35)
	out.parallel().tween_property(_words, "modulate:a", 0.0, 0.2)
	out.parallel().tween_property(_words2, "modulate:a", 0.0, 0.2)
	await out.finished
	get_tree().change_scene_to_file(NEXT)

func _begin(id: String) -> void:
	shot = id
	_hands = null
	_hush()
	_place_words(TEXT_Y)
	if _fade: _fade.kill()
	_black.color.a = 1.0
	for c: Node in _stage.get_children():
		c.queue_free()

func _wait(seconds: float) -> void:
	_due += seconds
	await get_tree().create_timer(maxf(0.01, _due - _clock)).timeout

## ม่านดำมี tween เดียว ตัวเก่าต้องหยุดก่อน ไม่งั้นม่านปิดของช็อตก่อนมาทับช็อตใหม่
func _fade_to(alpha: float, seconds: float) -> void:
	if _fade: _fade.kill()
	_fade = create_tween()
	_fade.tween_property(_black, "color:a", alpha, seconds)

func _lift(seconds: float) -> void:
	_fade_to(0.0, seconds)

func _drop(seconds: float) -> void:
	_fade_to(1.0, seconds)
	await _wait(seconds)
	_hush()

## คำบนจอ ขึ้นทีละบรรทัด (คั่นด้วย \n) บรรทัดที่สองตามมาทีหลัง
func _say(text: String, gap := 0.35) -> void:
	_hush()
	var lines := text.split("\n")
	var labels: Array[Label] = [_words, _words2]
	_talk = create_tween()
	for k in lines.size():
		labels[k].text = lines[k]
		if k > 0: _talk.tween_interval(gap)
		_talk.tween_property(labels[k], "modulate:a", 1.0, 0.5)

func _hush() -> void:
	if _talk: _talk.kill()
	for w: Label in [_words, _words2]:
		w.text = ""
		w.modulate.a = 0.0

func _place_words(top: float) -> void:
	_words.offset_top = top
	_words2.offset_top = top + LINE

func _art(id: String, zoom: float, at := Vector2.ZERO) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = load(PICTURES + id + ".png")
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.scale = Vector2.ONE * zoom
	art.position = at
	return art

func _alice(pose: String, at: Vector2, zoom: float) -> AnimatedSprite2D:
	var alice := ALICE.instantiate() as AnimatedSprite2D
	alice.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alice.position = at
	alice.scale = Vector2.ONE * zoom
	alice.play(pose)
	return alice

func _glow(at: Vector2, size_: Vector2, color: Color) -> void:
	var glow := Sprite2D.new()
	glow.texture = _radial(PackedColorArray([color, Color(color, 0.0)]), PackedFloat32Array([0.0, 1.0]))
	glow.position = at
	glow.scale = size_
	_stage.add_child(glow)

## เงามืดใต้จอ ให้คำบนจออ่านง่าย
func _shade() -> void:
	var shade := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(0.02, 0.01, 0.05, 0.0), Color(0.02, 0.01, 0.05, 0.9)])
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.62])
	fade.fill_to = Vector2(0, 1)
	fade.width = 8
	fade.height = 128
	shade.texture = fade
	shade.position = Vector2(0, 372)
	shade.size = Vector2(960, 168)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(shade)

func _radial(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.offsets = offsets
	texture.gradient.colors = colors
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 256
	texture.height = 256
	return texture

func _dust(speed: Vector2) -> void:
	var dust := CPUParticles2D.new()
	dust.amount = 46
	dust.lifetime = 4.0 if absf(speed.y) < 100.0 else 1.5
	dust.preprocess = dust.lifetime
	dust.position = SIZE * 0.5
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(500, 330)
	dust.direction = speed.normalized()
	dust.spread = 8.0
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = speed.length() * 0.6
	dust.initial_velocity_max = speed.length()
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.5
	dust.color = Color(0.8, 0.76, 1.0, 0.4)
	_stage.add_child(dust)

func _rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _label(size_: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size_)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.08, 0.95))
	label.add_theme_constant_override("outline_size", 7)
	return label
