extends CanvasLayer
## คำเปิดบนจอดำ ขึ้นทีละประโยค กดปุ่มคุยเพื่อไปประโยคถัดไปได้

signal pressed

func _init() -> void:
	layer = 97
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

func _line(text: String, size: int, color: Color, top: float) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.offset_top = top
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 12)
	label.modulate.a = 0.0
	add_child(label)
	return label

## lines = ประโยค (ขึ้นบรรทัดใหม่ด้วย \n) บรรทัดสุดท้ายของรายการคือที่มา ขึ้นคู่กับประโยคก่อนหน้า
func play(lines: Array) -> void:
	for i in lines.size() - 1:
		var shown := [_line(lines[i], 21, Color(0.9, 0.87, 0.93), 0.0)]
		if i == lines.size() - 2:
			shown.append(_line(lines[-1], 14, Color(0.56, 0.5, 0.64), 190.0))
		for label: Label in shown:
			create_tween().tween_property(label, "modulate:a", 1.0, 1.1)
		await _hold(1.1 + str(lines[i]).length() * 0.045)
		if not is_inside_tree(): return
		var out := create_tween().set_parallel(true)
		for label: Label in shown:
			out.tween_property(label, "modulate:a", 0.0, 0.7)
		await out.finished
		if not is_inside_tree(): return
		for label: Label in shown:
			label.queue_free()

func _hold(seconds: float) -> void:
	get_tree().create_timer(0.5, false).timeout.connect(func() -> void: _ready_for_key = true)
	var timer := get_tree().create_timer(seconds, false)
	timer.timeout.connect(func() -> void: pressed.emit())
	await pressed
	for link: Dictionary in timer.timeout.get_connections():
		timer.timeout.disconnect(link.callable)
	_ready_for_key = false

var _ready_for_key := false

func _unhandled_input(event: InputEvent) -> void:
	if _ready_for_key and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")) and not event.is_echo():
		get_viewport().set_input_as_handled()
		pressed.emit()
