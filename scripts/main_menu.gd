extends Control
## เมนูเริ่มเกม
## ปุ่ม: เริ่มเกม / เล่นต่อ (เลือกโหลดจาก 4 ช่อง) / ตั้งค่าเสียง / ออกเกม
## ควบคุม: W/S หรือลูกศร เลือก  E หรือ Enter ยืนยัน  คลิกเมาส์ได้  Esc ปิดหน้าต่าง
## เอฟเฟกต์: แสงเทียนกะพริบ กระต่ายขาววิ่งผ่านจอเป็นระยะ
##           และภาพอลิซกระตุกเป็นหน้า jumpscare แว้บ ๆ นาน ๆ ครั้ง (แบบ FNAF)
## เปลี่ยนฉากเริ่มเกมได้ที่ช่อง Start Scene ใน Inspector

@export_file("*.tscn") var start_scene := "res://scenes/cutscenes/prologue_walk_home.tscn"
@export var rabbit_min_wait := 6.0
@export var rabbit_max_wait := 12.0
@export var rabbit_walk_time := 6.0  ## วินาทีที่กระต่ายใช้เดินผ่านจอ
@export_file("*.png") var scare_image := "res://player/manner/alice_jumpscare.png"
@export var scare_min_wait := 10.0  ## วินาทีน้อยสุดก่อนกระตุกครั้งถัดไป
@export var scare_max_wait := 20.0

var _busy := false
var _base_bg := Color(0.42, 0.4, 0.5, 1)

@onready var background: TextureRect = $Background
@onready var title: Label = $Left/Title
@onready var buttons: VBoxContainer = $Left/Buttons
@onready var btn_new: Button = $Left/Buttons/NewGame
@onready var btn_continue: Button = $Left/Buttons/Continue
@onready var btn_sound: Button = $Left/Buttons/Sound
@onready var btn_quit: Button = $Left/Buttons/Quit
@onready var save_info: Label = $Left/SaveInfo
@onready var sound_panel: PanelContainer = $SoundPanel
@onready var rabbit: AnimatedSprite2D = $Rabbit
@onready var fade: ColorRect = $Fade
@onready var alice_portrait: TextureRect = $AlicePortrait

func _ready() -> void:
	add_to_group("no_hud")
	get_tree().paused = false
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.8)

	for b in [btn_new, btn_continue, btn_sound, btn_quit]:
		b.focus_entered.connect(_on_focus.bind(b, true))
		b.focus_exited.connect(_on_focus.bind(b, false))
		b.pressed.connect(AudioManager.play_sfx.bind("ui_confirm"))
		b.mouse_entered.connect(func(): if not b.disabled and not _busy and not SavePanel.visible: b.grab_focus())
		b.set_meta("label", b.text)
	btn_new.pressed.connect(_on_new_game)
	btn_continue.pressed.connect(_on_continue)
	btn_sound.pressed.connect(_open_sound)
	btn_quit.pressed.connect(func(): get_tree().quit())
	SavePanel.closed.connect(_on_save_panel_closed)

	_refresh_save_info()
	_setup_sound_panel()
	sound_panel.hide()
	(btn_continue if not btn_continue.disabled else btn_new).grab_focus()

	_title_glow()
	_candle_flicker()
	rabbit.hide()
	_rabbit_loop()
	_scare_loop()

func _refresh_save_info() -> void:
	btn_continue.disabled = not SaveManager.has_any_save()
	var t := SaveManager.latest_save_time()
	save_info.text = ("บันทึกล่าสุด " + t.replace("T", "  ")) if t != "" else ""

# ---------------------------------------------------------------- ปุ่ม

func _on_focus(b: Button, on: bool) -> void:
	if on:
		AudioManager.play_sfx("ui_move")
	b.text = ("▶  " if on else "") + str(b.get_meta("label"))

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
	await _fade_out()
	SaveManager.new_game(start_scene)

func _on_continue() -> void:
	if btn_continue.disabled:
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
	_busy = true
	get_viewport().gui_release_focus()
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.7)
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
	sound_panel.show()
	$SoundPanel/Margin/VBox/MasterRow/Slider.grab_focus()

func _close_sound() -> void:
	AudioManager.play_sfx("ui_back")
	SaveManager.save_settings()
	sound_panel.hide()
	btn_sound.grab_focus()

# ---------------------------------------------------------------- เอฟเฟกต์

func _title_glow() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(title, "modulate", Color(1.15, 1.1, 0.95, 1), 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(title, "modulate", Color(0.9, 0.85, 0.8, 1), 1.6).set_trans(Tween.TRANS_SINE)

func _candle_flicker() -> void:
	while is_inside_tree():
		var k := randf_range(0.85, 1.12)
		var tw := create_tween()
		tw.tween_property(background, "modulate", Color(_base_bg.r * k * 1.05, _base_bg.g * k, _base_bg.b * k * 0.9, 1), randf_range(0.08, 0.25))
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

func _scare_loop() -> void:
	if scare_image == "" or not ResourceLoader.exists(scare_image):
		return
	var scare: Texture2D = load(scare_image)
	var normal := alice_portrait.texture
	while is_inside_tree():
		await get_tree().create_timer(randf_range(scare_min_wait, scare_max_wait)).timeout
		if not is_inside_tree():
			return
		if _busy or SavePanel.visible:
			continue
		# กระตุก 2 ที: หน้า jumpscare -> ปกติ -> หน้า jumpscare (นานขึ้นนิด) -> ปกติ
		AudioManager.play_sfx("jumpscare")
		await _scare_flash(scare, normal, 0.07)
		await get_tree().create_timer(0.06).timeout
		await _scare_flash(scare, normal, 0.13)

func _scare_flash(scare: Texture2D, normal: Texture2D, seconds: float) -> void:
	var base_pos := alice_portrait.position
	alice_portrait.texture = scare
	alice_portrait.modulate = Color(1.35, 0.7, 0.7, 1)
	var t := 0.0
	while t < seconds and is_inside_tree():
		alice_portrait.position = base_pos + Vector2(randf_range(-7, 7), randf_range(-5, 5))
		await get_tree().process_frame
		t += get_process_delta_time()
	alice_portrait.position = base_pos
	alice_portrait.texture = normal
	alice_portrait.modulate = Color.WHITE
