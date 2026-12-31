extends CanvasLayer
## ข้อความเตือนเนื้อหาก่อนเริ่มเกมใหม่ คืน true = เล่นต่อ, false = กลับหน้าหลัก

signal answered(go: bool)

const LINES := [
	["ก่อนเริ่มเล่น", 112.0, 30, Color(1.0, 0.86, 0.45)],
	["เกมนี้มีเรื่องความรุนแรงในครอบครัว การสูญเสีย\nความรู้สึกไม่อยากมีชีวิตอยู่ และฉากที่ทำให้ตกใจ", 184.0, 21, Color(0.94, 0.92, 0.98)],
	["หยุดพักได้ทุกเมื่อที่รู้สึกว่ามันหนักเกินไป", 276.0, 19, Color(0.82, 0.79, 0.9)],
	["ถ้าอยากคุยกับใครสักคน สายด่วนสุขภาพจิต 1323 โทรฟรี ตลอด 24 ชั่วโมง", 312.0, 19, Color(0.82, 0.79, 0.9)],
	["E  เริ่มเล่น          Esc  กลับหน้าหลัก", 420.0, 17, Color(0.66, 0.63, 0.75)],
]

var _ready_to_answer := false

func open() -> bool:
	layer = 97
	process_mode = Node.PROCESS_MODE_ALWAYS
	var page := ColorRect.new()
	page.color = Color.BLACK
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(page)
	for line: Array in LINES:
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		label.offset_top = line[1]
		label.add_theme_font_size_override("font_size", line[2])
		label.add_theme_color_override("font_color", line[3])
		page.add_child(label)
	page.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(page, "modulate:a", 1.0, 0.6)
	tween.tween_callback(func() -> void: _ready_to_answer = true)
	var go: bool = await answered
	_ready_to_answer = false
	var out := create_tween()
	out.tween_property(page, "modulate:a", 0.0, 0.4)
	await out.finished
	return go

func _input(event: InputEvent) -> void:
	var yes: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") \
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	var no: bool = event.is_action_pressed("ui_cancel")
	if yes or no or event is InputEventKey:
		get_viewport().set_input_as_handled()
	if _ready_to_answer and (yes or no) and not event.is_echo():
		AudioManager.play_sfx("ui_confirm" if yes else "ui_back")
		answered.emit(yes)
