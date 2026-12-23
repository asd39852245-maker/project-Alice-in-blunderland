extends Control
## การ์ดฉากจบ: บอกว่าได้ฉากไหน เห็นแล้วกี่ฉาก และกลับไปก่อนเลือกได้
## เปิดจากหน้าหลัก (ending_now ว่าง) = รายการฉากจบที่พบแล้ว

const Endings := preload("res://scripts/endings.gd")
const GOLD := Color(1.0, 0.86, 0.45)
const DIM := Color(0.62, 0.6, 0.7)
const ALLEY := "res://scenes/rooms/alley.tscn"
const BEDROOM := "res://scenes/rooms/bedroom.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

var ending := ""
var _busy := true  # ยังไม่รับปุ่มจนกว่าการ์ดจะขึ้นเต็ม กันคนกด E รัวแล้วข้ามการ์ดไป
var _buttons: HBoxContainer

func _ready() -> void:
	add_to_group("no_hud")
	get_tree().paused = false
	ending = str(GameState.get_value(Endings.NOW, ""))
	GameState.set_value(Endings.NOW, "")
	var at := Endings.index_of(ending)
	if at >= 0:
		Endings.unlock(ending)
	var seen := Endings.seen()
	if at >= 0:
		_text("ฉากจบ %d จาก %d" % [at + 1, Endings.LIST.size()], 52, 18, GOLD)
		_text(Endings.LIST[at]["title"], 82, 46, Color.WHITE)
		_text(Endings.LIST[at]["line"], 158, 20, Color(0.86, 0.82, 0.92))
	else:
		_text("ฉากจบที่พบแล้ว", 72, 36, Color.WHITE)
		_text("%d จาก %d" % [seen.size(), Endings.LIST.size()], 132, 20, GOLD)
	_slots(seen, at)
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.position = Vector2(160, 440)
	_buttons.size = Vector2(640, 46)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 28)
	add_child(_buttons)
	if at >= 0:
		_button("Back", "ย้อนกลับไปก่อนเลือก", _go_back)
	_button("Menu", "กลับหน้าหลัก", _go.bind(MENU))
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 1.2)
	tween.tween_callback(func() -> void: _busy = false)
	(_buttons.get_child(0) as Button).grab_focus()

func _text(text: String, top: float, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(60, top)
	label.size = Vector2(840, font_size * 1.6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)

func _slots(seen: Array, now: int) -> void:
	var row := HBoxContainer.new()
	row.name = "Slots"
	row.position = Vector2(40, 230)
	row.size = Vector2(880, 160)
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	for i in Endings.LIST.size():
		var info: Dictionary = Endings.LIST[i]
		var known: bool = info["id"] in seen
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.13, 0.1, 0.19) if known else Color(0.06, 0.05, 0.09)
		style.border_color = GOLD if i == now else Color(0.36, 0.31, 0.46) if known else Color(0.2, 0.18, 0.26)
		style.set_border_width_all(2)
		style.set_content_margin_all(10)
		panel.add_theme_stylebox_override("panel", style)
		row.add_child(panel)
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 6)
		panel.add_child(box)
		for part: Array in [
			[str(i + 1), 15, GOLD if known else DIM],
			[info["title"] if known else "? ? ?", 19, Color.WHITE if known else DIM],
			[info["line"] if known else info["hint"], 14, Color(0.8, 0.77, 0.86) if known else DIM],
		]:
			var label := Label.new()
			label.text = part[0]
			label.custom_minimum_size = Vector2(130, 0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", part[1])
			label.add_theme_color_override("font_color", part[2])
			box.add_child(label)

func _button(button_name: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.custom_minimum_size = Vector2(230, 44)
	button.add_theme_font_size_override("font_size", 18)
	button.focus_entered.connect(func() -> void: AudioManager.play_sfx("ui_move"))
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(action)
	_buttons.add_child(button)

func _unhandled_input(event: InputEvent) -> void:
	if _busy or event.is_echo():
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		var step := -1 if event.is_action_pressed("move_left") else 1
		var focused := get_viewport().gui_get_focus_owner()
		var i := focused.get_index() if focused != null else 0
		(_buttons.get_child(posmod(i + step, _buttons.get_child_count())) as Button).grab_focus()
	elif event.is_action_pressed("interact"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused != null:
			focused.pressed.emit()
	elif event.is_action_pressed("ui_cancel"):
		_go(MENU)
	else:
		return
	get_viewport().set_input_as_handled()

func _go_back() -> void:
	if _busy:
		return
	if ending == "open_door":
		GameState.set_value("spawn", "Spawn_Bed")
		_go(BEDROOM)
		return
	GameState.set_value("spawn", "Spawn_Default")
	GameState.set_value("alley_stage", "choice")
	_go(ALLEY)

func _go(scene: String) -> void:
	if _busy:
		return
	_busy = true
	AudioManager.play_sfx("ui_confirm")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	await tween.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(scene)
