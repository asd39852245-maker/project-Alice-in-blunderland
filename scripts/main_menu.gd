extends Control

const ENDINGS := preload("res://scripts/endings.gd")
const ContentNote := preload("res://scripts/content_note.gd")
## เมนูเริ่มเกม
## ปุ่ม: เริ่มเกม / เล่นต่อ (เลือกโหลดจาก 4 ช่อง) / ตั้งค่าเสียง / ออกเกม
## ควบคุม: W/S หรือลูกศร เลือก  E หรือ Enter ยืนยัน  คลิกเมาส์ได้  Esc ปิดหน้าต่าง
## หน้าตา: ปุ่มเป็นตัวหนังสือขาว มีแถบสีเหลืองทองเลื่อนตามปุ่มที่เลือก
##         ฟิลเตอร์จอ CRT (เส้นสแกน ขอบมืดโค้ง เม็ดฟิล์ม) จาก shaders/menu_crt.gdshader
## ฉากหลัง: ทะเลคืนพระจันทร์ (ภาพชุดเดียวกับฉาก ep5_sea กลับซ้ายขวา) คลื่นขยับ 8 เฟรม
##           ประกายแสงบนน้ำจาก shaders/sea_glitter.gdshader แสงจันทร์นวล ละอองลอย
## เอฟเฟกต์: พื้นหลังกับอลิซขยับช้า ๆ ตามเมาส์ อลิซหายใจ แสงจันทร์สว่างหรี่ช้า ๆ
##           กระต่ายขาววิ่งผ่านจอเป็นระยะ จอกระตุก (glitch) นาน ๆ ครั้ง
##           ภาพอลิซกระตุกเป็นหน้า jumpscare แว้บ ๆ (แบบ FNAF)
##           ยิ่งปล่อยเมนูทิ้งไว้นาน จอยิ่งมืด แดง และกระตุกถี่ขึ้น
##           กดเริ่มเกมแล้วจอดับแบบทีวีเก่า
## เปลี่ยนฉากเริ่มเกมได้ที่ช่อง Start Scene ใน Inspector

@export_file("*.tscn") var start_scene := "res://scenes/cutscenes/prologue_walk_home.tscn"
@export var rabbit_min_wait := 6.0
@export var rabbit_max_wait := 12.0
@export var rabbit_walk_time := 8.0  ## วินาทีที่กระต่ายใช้เดินผ่านจอ
@export_file("*.png") var scare_image := "res://player/manner/alice_jumpscare.png"
@export var scare_min_wait := 10.0  ## วินาทีน้อยสุดก่อนกระตุกครั้งถัดไป
@export var scare_max_wait := 20.0
@export var glitch_min_wait := 9.0  ## จอกระตุกครั้งถัดไป (ตอนเพิ่งเปิดเมนู)
@export var glitch_max_wait := 18.0
@export var idle_start := 20.0  ## ไม่ได้แตะอะไรกี่วินาทีจึงเริ่มน่ากลัวขึ้น
@export var idle_ramp := 100.0  ## ใช้เวลากี่วินาทีจนน่ากลัวสุด

const HOVER_INDENT := "   "
const GLITCH_CHARS := "#%&@?!/|<>*=~$"
const BG_BASE := Vector4(-32, -24, 32, 24)  # left, top, right, bottom (เผื่อขอบไว้ให้ขยับ)
const PORTRAIT_BASE := Vector4(-470, 0, -20, 60)  # ใหญ่ขึ้นและล้นขอบล่างนิด ๆ ให้ตัวละครเป็นจุดเด่น
const SEA_SIZE := Vector2(1280, 696)  # ขนาดภาพทะเลทั้งผืน จอกว้างกว่านี้จะขยายให้เต็ม
const SEA_FPS := 4.5
const TINT_CALM := Color(1.0, 0.98, 0.96, 1)  # เกือบขาว ให้สีน้ำเงินของทะเลไม่เพี้ยน
const TINT_SCARED := Color(1.0, 0.74, 0.78, 1)

var _busy := false
var _base_bg := Color(1, 1, 1, 1)
var _idle := 0.0
var _time := 0.0
var _glitch := 0.0         # จอกระตุกจาก glitch loop (ใช้ tween)
var _glitch_spike := 0.0   # จอกระตุกตอนหน้า jumpscare
var _scare_jitter := Vector2.ZERO
var _mouse := Vector2.ZERO  # -1..1 จากกลางจอ
var _title_text := ""
var _hl_button: Button = null
var _hl_width := 1.0  # 0..1 ความยาวแถบไฮไลต์ (เด้งตอนเปลี่ยนปุ่ม)

@onready var background: Control = $Background
@onready var sea_world: Node2D = $Background/World
@onready var sea: Sprite2D = $Background/World/Sea
@onready var title: Label = $Left/Title
@onready var buttons: VBoxContainer = $Left/Buttons
@onready var btn_new: Button = $Left/Buttons/NewGame
@onready var btn_continue: Button = $Left/Buttons/Continue
@onready var btn_sound: Button = $Left/Buttons/Sound
@onready var btn_quit: Button = $Left/Buttons/Quit
var btn_endings: Button
@onready var save_info: Label = $Left/SaveInfo
@onready var sound_panel: PanelContainer = $SoundPanel
@onready var rabbit: AnimatedSprite2D = $Rabbit
@onready var fade: ColorRect = $Fade
@onready var alice_portrait: TextureRect = $AlicePortrait
@onready var highlight: Control = $Highlight
@onready var crt: ColorRect = $Crt

## เมนูยังไม่รับปุ่มตกลงช่วงจอเพิ่งเปิด กันการกดข้าม opening รัว ๆ ไปโดนปุ่มเริ่มเกมใหม่
const GUARD_TIME := 1.4
const GUARD_AGAIN := 0.35
var _guard := GUARD_TIME

func _ready() -> void:
	add_to_group("no_hud")
	get_tree().paused = false
	_title_text = title.text
	# เปิดจอแบบทีวีเก่า (จุด -> เส้น -> เต็มจอ) พร้อมจางจากดำ
	fade.color.a = 1.0
	_crt_set(1.0, "shutdown")
	create_tween().tween_property(fade, "color:a", 0.0, 0.5)
	create_tween().tween_method(_crt_set.bind("shutdown"), 1.0, 0.0, 0.7).set_ease(Tween.EASE_OUT)

	btn_endings = _endings_button()
	for b in [btn_new, btn_continue, btn_sound, btn_endings, btn_quit]:
		b.set_meta("label", b.text)
		b.focus_entered.connect(_on_focus.bind(b, true))
		b.focus_exited.connect(_on_focus.bind(b, false))
		b.pressed.connect(func(): if not _busy: AudioManager.play_sfx("ui_confirm"))
		b.mouse_entered.connect(func(): if not b.disabled and not _busy and not SavePanel.visible and not sound_panel.visible: b.grab_focus())
	btn_new.pressed.connect(_on_new_game)
	btn_continue.pressed.connect(_on_continue)
	btn_sound.pressed.connect(_open_sound)
	btn_endings.pressed.connect(_open_endings)
	btn_quit.pressed.connect(func(): if not _busy: get_tree().quit())
	SavePanel.closed.connect(_on_save_panel_closed)

	_refresh_save_info()
	_setup_sound_panel()
	sound_panel.hide()
	(btn_continue if not btn_continue.disabled else btn_new).grab_focus()

	_title_glow()
	_moon_shimmer()
	rabbit.hide()
	_rabbit_loop()
	_scare_loop()
	_glitch_loop()

## ปุ่มดูฉากจบ โผล่เมื่อเคยเห็นฉากจบแล้วอย่างน้อยหนึ่งแบบ
func _endings_button() -> Button:
	var button := btn_sound.duplicate() as Button
	button.name = "Endings"
	button.text = "ฉากจบ"
	buttons.add_child(button)
	buttons.move_child(button, btn_quit.get_index())
	button.disabled = ENDINGS.seen().is_empty()
	button.visible = not button.disabled
	return button

func _open_endings() -> void:
	if _busy:
		return
	await _fade_out()
	GameState.set_value(ENDINGS.NOW, "")
	get_tree().change_scene_to_file(ENDINGS.CARD_SCENE)

func _refresh_save_info() -> void:
	btn_continue.disabled = not SaveManager.has_any_save()
	var t := SaveManager.latest_save_time()
	save_info.text = ("บันทึกล่าสุด " + t.replace("T", "  ")) if t != "" else ""

# ---------------------------------------------------------------- ปุ่ม

func _label_for(b: Button) -> String:
	return (HOVER_INDENT if b.has_focus() else "") + str(b.get_meta("label"))

func _on_focus(b: Button, on: bool) -> void:
	if on:
		AudioManager.play_sfx("ui_move")
		_slide_highlight_to(b)
	b.text = (HOVER_INDENT if on else "") + str(b.get_meta("label"))

func _slide_highlight_to(b: Button) -> void:
	# แถบยืดออกจากซ้ายแล้วเด้งนิด ๆ ส่วนตำแหน่งแนวตั้งค่อย ๆ ไหลไปใน _process
	_hl_button = b
	var tw := create_tween()
	tw.tween_property(self, "_hl_width", 1.0, 0.28).from(0.45) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _input(event: InputEvent) -> void:
	if _guard > 0.0 and _is_confirm(event):
		_guard = maxf(_guard, GUARD_AGAIN)
		get_viewport().set_input_as_handled()
		return
	# อะไรก็ตามที่ผู้เล่นแตะ = ไม่ได้ปล่อยทิ้งไว้ ความน่ากลัวกลับไปเริ่มใหม่
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton:
		_idle = 0.0
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 2.0:
		_idle = 0.0

func _is_confirm(event: InputEvent) -> bool:
	return event.is_action("interact") or event.is_action("ui_accept") or event is InputEventMouseButton

func _unhandled_input(event: InputEvent) -> void:
	if _busy or SavePanel.visible:
		return
	if sound_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_sound()
			get_viewport().set_input_as_handled()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("move_up"):
		_move_focus(-1)
	elif event.is_action_pressed("move_down"):
		_move_focus(1)
	elif event.is_action_pressed("interact") and focused is Button:
		(focused as Button).pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()

func _move_focus(step: int) -> void:
	var list: Array = []
	for b in buttons.get_children():
		if b is Button and not b.disabled:
			list.append(b)
	if list.is_empty():
		return
	var i := list.find(get_viewport().gui_get_focus_owner())
	i = 0 if i == -1 else (i + step + list.size()) % list.size()
	list[i].grab_focus()

func _on_new_game() -> void:
	if _busy:
		return
	await _fade_out()
	var note := ContentNote.new()
	add_child(note)
	var go: bool = await note.open()
	if not is_inside_tree():
		return
	if go:
		SaveManager.new_game(start_scene)
	else:
		get_tree().reload_current_scene()

func _on_continue() -> void:
	if _busy or btn_continue.disabled:   # _busy = กำลังเริ่มเกมใหม่ จอกำลังดับ
		return
	# เปิดหน้าต่างเลือกช่องเซฟ (โหลดอย่างเดียว ไม่มีแท็บบันทึก ไม่มีปุ่มกลับหน้าหลัก)
	SavePanel.open("load", null, false, false)

func _on_save_panel_closed() -> void:
	if is_inside_tree():
		_refresh_save_info()
		if btn_continue.disabled:
			btn_new.grab_focus()
		else:
			btn_continue.grab_focus()

func _fade_out() -> void:
	# จอดับแบบทีวีเก่า: บีบเป็นเส้นสว่าง -> จุด -> ดำ
	_busy = true
	get_viewport().gui_release_focus()
	_glitch = 0.0
	var tw := create_tween()
	tw.tween_method(_crt_set.bind("shutdown"), 0.0, 1.0, 0.75).set_ease(Tween.EASE_IN)
	tw.tween_property(fade, "color:a", 1.0, 0.1)
	await tw.finished

# ---------------------------------------------------------------- ตั้งค่าเสียง

func _setup_sound_panel() -> void:
	var sound_vbox: VBoxContainer = $SoundPanel/Margin/VBox
	var voice_row := ($SoundPanel/Margin/VBox/SfxRow as HBoxContainer).duplicate() as HBoxContainer
	voice_row.name = "VoiceRow"
	voice_row.get_node("Label").text = "เสียงพากย์"
	sound_vbox.add_child(voice_row)
	sound_vbox.move_child(voice_row, $SoundPanel/Margin/VBox/Back.get_index())
	var panel_height := maxf(sound_panel.size.y, sound_panel.get_combined_minimum_size().y)
	if panel_height > sound_panel.size.y:
		sound_panel.offset_top = -panel_height * 0.5
		sound_panel.offset_bottom = panel_height * 0.5
	var rows := {
		"Master": $SoundPanel/Margin/VBox/MasterRow/Slider,
		"Music": $SoundPanel/Margin/VBox/MusicRow/Slider,
		"SFX": $SoundPanel/Margin/VBox/SfxRow/Slider,
		"Voice": $SoundPanel/Margin/VBox/VoiceRow/Slider,
	}
	for bus_name in rows:
		var s: HSlider = rows[bus_name]
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.value = SaveManager.get_volume(bus_name)
		s.value_changed.connect(func(v): SaveManager.set_volume(bus_name, v))
	$SoundPanel/Margin/VBox/Back.pressed.connect(_close_sound)

func _open_sound() -> void:
	if _busy:
		return
	sound_panel.show()
	$SoundPanel/Margin/VBox/MasterRow/Slider.grab_focus()

func _close_sound() -> void:
	AudioManager.play_sfx("ui_back")
	SaveManager.save_settings()
	sound_panel.hide()
	btn_sound.grab_focus()

# ---------------------------------------------------------------- ขยับทุกเฟรม

func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)
	_time += delta
	if not _busy:
		_idle += delta
	var fear := idle_fear()

	# เมาส์ -1..1 จากกลางจอ (ค่อย ๆ ตาม ไม่กระชาก)
	var vp := get_viewport_rect().size
	var m := Vector2.ZERO
	if vp.x > 0.0 and vp.y > 0.0:
		m = ((get_viewport().get_mouse_position() / vp) - Vector2(0.5, 0.5)) * 2.0
	m = m.clamp(Vector2(-1, -1), Vector2(1, 1))
	_mouse = _mouse.lerp(m, 1.0 - exp(-3.0 * delta))

	# พื้นหลัง: ลอยช้า ๆ + เลื่อนสวนเมาส์นิดหน่อย
	var drift := Vector2(sin(_time * 0.21) * 6.0, cos(_time * 0.17) * 4.0)
	var bg_off := drift - _mouse * Vector2(8, 6)
	background.offset_left = BG_BASE.x + bg_off.x
	background.offset_right = BG_BASE.z + bg_off.x
	background.offset_top = BG_BASE.y + bg_off.y
	background.offset_bottom = BG_BASE.w + bg_off.y
	var cover := background.size / SEA_SIZE
	sea_world.scale = Vector2.ONE * maxf(1.0, maxf(cover.x, cover.y))
	sea.frame = int(_time * SEA_FPS) % sea.vframes

	# อลิซ: เอนตามเมาส์ + หายใจ + สั่นตอน jumpscare
	var lean := _mouse * Vector2(6, 3) + _scare_jitter
	alice_portrait.offset_left = PORTRAIT_BASE.x + lean.x
	alice_portrait.offset_right = PORTRAIT_BASE.z + lean.x
	alice_portrait.offset_top = PORTRAIT_BASE.y + lean.y
	alice_portrait.offset_bottom = PORTRAIT_BASE.w + lean.y
	alice_portrait.pivot_offset = Vector2(alice_portrait.size.x * 0.5, alice_portrait.size.y)
	alice_portrait.scale = Vector2(1.0, 1.0 + sin(_time * 1.6) * 0.008)
	alice_portrait.rotation = _mouse.x * 0.006

	# แถบไฮไลต์: ตามปุ่มที่โฟกัสอยู่ ซ่อนเมื่อโฟกัสไปที่อื่น (หน้าต่างเสียง/เซฟ)
	var f := get_viewport().gui_get_focus_owner()
	var on_main := f is Button and f.get_parent() == buttons and not _busy
	if on_main and _hl_button == f:
		var r := (f as Button).get_global_rect()
		if highlight.modulate.a < 0.05:
			highlight.global_position = r.position  # เพิ่งโผล่: วางที่ปุ่มเลย ไม่ต้องไหลมา
		else:
			highlight.global_position = highlight.global_position.lerp(r.position, 1.0 - exp(-20.0 * delta))
		highlight.size = Vector2(r.size.x * _hl_width, r.size.y)
	highlight.modulate.a = move_toward(highlight.modulate.a, 1.0 if on_main else 0.0, delta * 8.0)

	# ฟิลเตอร์จอ
	_crt_set(lerpf(0.9, 1.25, fear), "vignette")
	_crt_set(lerpf(0.05, 0.09, fear), "grain")
	_crt_set(maxf(_glitch, _glitch_spike), "glitch")
	if crt and crt.material:
		crt.material.set_shader_parameter("tint", TINT_CALM.lerp(TINT_SCARED, fear))

## 0 = เพิ่งแตะ, 1 = ปล่อยทิ้งไว้นานจนน่ากลัวสุด
func idle_fear() -> float:
	return clampf((_idle - idle_start) / maxf(idle_ramp, 0.01), 0.0, 1.0)

func _crt_set(value: float, param: String) -> void:
	if crt and crt.material:
		crt.material.set_shader_parameter(param, value)

# ---------------------------------------------------------------- เอฟเฟกต์

func _title_glow() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(title, "modulate", Color(1.12, 1.07, 0.96, 1), 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(title, "modulate", Color(0.9, 0.87, 0.8, 1), 1.6).set_trans(Tween.TRANS_SINE)

func _moon_shimmer() -> void:
	while is_inside_tree():
		var k := randf_range(0.93, 1.06)
		var tw := create_tween()
		tw.tween_property(background, "modulate", Color(_base_bg.r * k, _base_bg.g * k, _base_bg.b * k, 1), randf_range(1.2, 2.4)).set_trans(Tween.TRANS_SINE)
		await tw.finished

func _rabbit_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(rabbit_min_wait, rabbit_max_wait)).timeout
		if not is_inside_tree():
			return
		await _rabbit_run()

func _rabbit_run() -> void:
	# กระต่ายขาวเดินจากซ้ายไปขวา (ภาพ assets/menu/rabbit/ ท่าเดิน 6 เฟรม)
	var w := get_viewport_rect().size.x
	var ground := get_viewport_rect().size.y - 30.0
	var start_x := -80.0
	var end_x := w + 80.0
	rabbit.position = Vector2(start_x, ground)
	rabbit.play("walk")
	rabbit.show()
	var t := 0.0
	while t < rabbit_walk_time and is_inside_tree():
		t += get_process_delta_time()
		rabbit.position.x = lerpf(start_x, end_x, t / rabbit_walk_time)
		await get_tree().process_frame
	rabbit.stop()
	rabbit.hide()

func _glitch_loop() -> void:
	while is_inside_tree():
		var fear := idle_fear()
		var wait := randf_range(lerpf(glitch_min_wait, 4.0, fear), lerpf(glitch_max_wait, 8.0, fear))
		await get_tree().create_timer(wait).timeout
		if not is_inside_tree():
			return
		if _busy or SavePanel.visible:
			continue
		await glitch_burst(randf() < 0.55)

## จอกระตุกหนึ่งที (สีแยก + เส้นฉีก) ถ้า corrupt_text ตัวหนังสือเมนูจะเพี้ยนแว้บหนึ่ง
func glitch_burst(corrupt_text: bool) -> void:
	var peak := randf_range(0.45, 0.7) + idle_fear() * 0.25
	var tw := create_tween()
	tw.tween_property(self, "_glitch", peak, 0.06)
	tw.tween_property(self, "_glitch", 0.0, 0.2)
	if corrupt_text:
		_corrupt_text()
		await get_tree().create_timer(randf_range(0.12, 0.2)).timeout
		_restore_text()
	if tw.is_running():
		await tw.finished

func _corrupt_text() -> void:
	for b in [btn_new, btn_continue, btn_sound, btn_endings, btn_quit]:
		if randf() < 0.5:
			b.text = _scramble(_label_for(b))
	if randf() < 0.4:
		title.text = _scramble(_title_text)

func _restore_text() -> void:
	if not is_inside_tree():
		return
	for b in [btn_new, btn_continue, btn_sound, btn_endings, btn_quit]:
		b.text = _label_for(b)
	title.text = _title_text

func _scramble(s: String) -> String:
	# เปลี่ยนเฉพาะตัวอักษรหลัก: พยัญชนะไทยสลับเป็นพยัญชนะไทยตัวอื่น (สระ/วรรณยุกต์ยังเกาะได้
	# ไม่กลายเป็นกล่องสี่เหลี่ยม) ตัวอังกฤษสลับเป็นสัญลักษณ์
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if c >= 0x0E01 and c <= 0x0E2E and randf() < 0.35:
			out += String.chr(randi_range(0x0E01, 0x0E2E))
		elif ((c >= 0x41 and c <= 0x5A) or (c >= 0x61 and c <= 0x7A)) and randf() < 0.35:
			out += GLITCH_CHARS[randi() % GLITCH_CHARS.length()]
		else:
			out += ch
	return out

func _scare_loop() -> void:
	if scare_image == "" or not ResourceLoader.exists(scare_image):
		return
	var scare: Texture2D = load(scare_image)
	var normal := alice_portrait.texture
	while is_inside_tree():
		var fear := idle_fear()
		await get_tree().create_timer(randf_range(scare_min_wait, scare_max_wait) * lerpf(1.0, 0.5, fear)).timeout
		if not is_inside_tree():
			return
		if _busy or SavePanel.visible:
			continue
		await scare_once(scare, normal)

## หน้า jumpscare กระตุก 2 ที: jumpscare -> ปกติ -> jumpscare (นานขึ้นนิด) -> ปกติ
func scare_once(scare: Texture2D, normal: Texture2D) -> void:
	AudioManager.play_sfx("jumpscare")
	await _scare_flash(scare, normal, 0.07)
	await get_tree().create_timer(0.06).timeout
	await _scare_flash(scare, normal, 0.13)

func _scare_flash(scare: Texture2D, normal: Texture2D, seconds: float) -> void:
	alice_portrait.texture = scare
	alice_portrait.modulate = Color(1.35, 0.7, 0.7, 1)
	_glitch_spike = 0.55
	var t := 0.0
	while t < seconds and is_inside_tree():
		_scare_jitter = Vector2(randf_range(-7, 7), randf_range(-5, 5))
		await get_tree().process_frame
		t += get_process_delta_time()
	_scare_jitter = Vector2.ZERO
	_glitch_spike = 0.0
	alice_portrait.texture = normal
	alice_portrait.modulate = Color.WHITE
