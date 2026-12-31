extends Control
## การ์ดฉากจบ: บอกว่าได้ฉากไหน เห็นแล้วกี่ฉาก และกลับไปก่อนเลือกได้
## เปิดจากหน้าหลัก (ending_now ว่าง) = รายการฉากจบที่พบแล้ว

const Endings := preload("res://scripts/endings.gd")
const Shine := preload("res://scripts/ui_gold_shine.gd")
const BACKDROP := preload("res://shaders/ending_backdrop.gdshader")
const ART := "res://assets/ui/endings/"
const GOLD := Color(1.0, 0.86, 0.45)
const DIM := Color(0.62, 0.6, 0.7)
const CARD := Vector2(148, 188)  # ภาพไพ่ 74x94 ขยาย 2 เท่า
const CARD_GAP := 190.0
const CAPTION := 320.0  # คำใต้ไพ่กว้างกว่าไพ่ เพราะมีแค่สองใบ
const CARDS_TOP := 172.0
## สีของแสงหลังไพ่ ตามฉากจบที่ได้
const TINTS := {
	"wiltshire": Color(0.36, 0.34, 0.62), "liddell": Color(0.9, 0.56, 0.36),
	"open_door": Color(0.66, 0.24, 0.2), "applause": Color(0.62, 0.14, 0.24),
}
const BEDROOM := "res://scenes/rooms/bedroom.tscn"
const THEATRE := "res://scenes/rooms/theatre.tscn"
const MENU := "res://scenes/ui/main_menu.tscn"

var ending := ""
var side := {}  # ตอนจบกลางทาง ไม่นับเป็นฉากจบของเรื่อง
var _busy := true  # ยังไม่รับปุ่มจนกว่าการ์ดจะขึ้นเต็ม กันคนกด E รัวแล้วข้ามการ์ดไป
var _buttons: HBoxContainer

func _ready() -> void:
	add_to_group("no_hud")
	get_tree().paused = false
	ending = str(GameState.get_value(Endings.NOW, ""))
	GameState.set_value(Endings.NOW, "")
	var at := Endings.index_of(ending)
	side = Endings.side(ending)
	var first_time := ending not in Endings.found()
	Endings.unlock(ending)
	if ending == "applause":  # เสียงปรบมือดังวนอยู่อย่างนั้น (รอให้เพลงประจำฉากเปลี่ยนก่อน)
		AudioManager.play_music.call_deferred("applause", 0.4)
	var seen := Endings.seen()
	_backdrop(TINTS.get(ending, Color(0.4, 0.3, 0.62)))
	var found := "พบแล้ว %d จาก %d" % [seen.size(), Endings.LIST.size()]
	if not side.is_empty():
		_text("ยังไม่ใช่ตอนจบของเรื่องนี้", 20, 16, GOLD)
		_text(side["title"], 42, 46, Color.WHITE)
		_text(str(side["line"]).replace("\n", " "), 110, 19, Color(0.9, 0.86, 0.95))
	elif at >= 0:
		_text("%s  ·  %s" % [Endings.LIST[at]["name"], found], 20, 16, GOLD)
		_text(Endings.LIST[at]["title"], 42, 46, Color.WHITE)
		_text(str(Endings.LIST[at]["line"]).replace("\n", " "), 110, 19, Color(0.9, 0.86, 0.95))
	else:
		_text("ฉากจบ", 34, 42, Color.WHITE)
		_text(found, 106, 18, GOLD)
	_divider(152.0)
	_slots(seen, at, first_time)
	if ending == "wiltshire":  # คนที่กดข้ามฉากก็ต้องเห็น
		_text("ถ้าในใจหนักเหมือนเธอ สายด่วนสุขภาพจิต 1323 โทรฟรี ตลอด 24 ชั่วโมง", 440, 15, Color(0.86, 0.83, 0.92))
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.position = Vector2(160, 474)
	_buttons.size = Vector2(640, 44)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 28)
	add_child(_buttons)
	if at >= 0 or not side.is_empty():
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
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.05, 0.85))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 6)
	add_child(label)

## พื้นหลัง: แสงหลังไพ่ ลายหมากรุกจาง ๆ กับฝุ่นลอยขึ้นช้า ๆ
func _backdrop(tint: Color) -> void:
	var back := get_node("Back") as ColorRect
	var paint := ShaderMaterial.new()
	paint.shader = BACKDROP
	paint.set_shader_parameter("tint", tint)
	back.material = paint
	var dust := CPUParticles2D.new()
	dust.name = "Dust"
	dust.position = Vector2(480, 560)
	dust.amount = 36
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(500, 10)
	dust.direction = Vector2.UP
	dust.spread = 14.0
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 18.0
	dust.initial_velocity_max = 44.0
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(tint.lightened(0.5), 0.0))
	fade.set_color(1, Color(tint.lightened(0.5), 0.0))
	fade.add_point(0.3, Color(tint.lightened(0.5), 0.5))
	dust.color_ramp = fade
	add_child(dust)

## เส้นคั่นทอง มีข้าวหลามตัดตรงกลาง
func _divider(y: float) -> void:
	for side: float in [-1.0, 1.0]:
		var line := Line2D.new()
		line.points = PackedVector2Array([Vector2(480 + side * 16, y), Vector2(480 + side * 230, y)])
		line.width = 1.5
		var fade := Gradient.new()
		fade.set_color(0, Color(GOLD, 0.9))
		fade.set_color(1, Color(GOLD, 0.0))
		line.gradient = fade
		add_child(line)
	var gem := Polygon2D.new()
	gem.polygon = PackedVector2Array([Vector2(480, y - 6), Vector2(486, y), Vector2(480, y + 6), Vector2(474, y)])
	gem.color = GOLD
	add_child(gem)

func _slots(seen: Array, now: int, first_time: bool) -> void:
	var row := Control.new()
	row.name = "Slots"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var list: Array = Endings.LIST if side.is_empty() else [side]
	if not side.is_empty():
		now = 0
	var count := list.size()
	var left := (960.0 - count * CARD.x - (count - 1) * CARD_GAP) / 2.0
	for i in count:
		var info: Dictionary = list[i]
		var known: bool = i == now or info["id"] in seen
		var slot := Control.new()
		slot.name = str(info["id"])
		slot.position = Vector2(left + i * (CARD.x + CARD_GAP), CARDS_TOP)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(slot)
		var card := Control.new()
		card.name = "Card"
		card.size = CARD
		card.pivot_offset = CARD / 2.0
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(card)
		_face(card, str(info["id"]) if known else "back", "gold" if i == now else "known" if known else "locked")
		var title := _caption(slot, info["title"] if known else "? ? ?", 198.0, 20, GOLD if i == now else Color.WHITE if known else DIM)
		if side.is_empty():
			_caption(slot, str(info["line"] if known else info["hint"]).replace("\n", " "), 228.0, 15, Color(0.84, 0.81, 0.9) if known else DIM)
		if i == now:
			Shine.new().setup(card, 6.0, 4.0)
			card.position.y = -4.0
			if first_time:
				_flip(card, str(info["id"]), title)
		elif now >= 0:
			card.modulate = Color(0.72, 0.7, 0.78)

## หน้าไพ่ = ภาพ + กรอบ
func _face(card: Control, art: String, frame: String) -> void:
	for old in card.get_children():
		old.free()
	for part: Array in [["card_" + art, Vector2(10, 10)], ["frame_" + frame, Vector2.ZERO]]:
		var picture := TextureRect.new()
		picture.texture = load(ART + part[0] + ".png")
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = part[1]
		picture.scale = Vector2(2, 2)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(picture)

## ได้ฉากจบนี้ครั้งแรก: ไพ่คว่ำอยู่แล้วพลิกขึ้น
func _flip(card: Control, id: String, title: Label) -> void:
	_face(card, "back", "gold")
	title.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_callback(func() -> void: AudioManager.play_sfx("ui_confirm"))
	tween.tween_property(card, "scale:x", 0.02, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_face.bind(card, id, "gold"))
	tween.tween_property(card, "scale:x", 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(title, "modulate:a", 1.0, 0.24)

func _caption(slot: Control, text: String, top: float, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = Vector2((CARD.x - CAPTION) / 2.0, top)
	label.size = Vector2(CAPTION, 24)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.05, 0.9))
	label.add_theme_constant_override("shadow_outline_size", 4)
	slot.add_child(label)
	return label

func _button_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.14, 0.28, 0.96) if focused else Color(0.08, 0.06, 0.13, 0.9)
	style.border_color = GOLD if focused else Color(0.45, 0.38, 0.58)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style

func _button(button_name: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.custom_minimum_size = Vector2(230, 44)
	button.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "disabled"]:
		button.add_theme_stylebox_override(state, _button_style(false))
	for state in ["hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, _button_style(true))
	button.add_theme_color_override("font_color", Color(0.82, 0.79, 0.88))
	for state in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color(1.0, 0.95, 0.82))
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
	if ending == "applause":
		_go(THEATRE)
		return
	GameState.set_value("ep5_sea_at", "choice")
	_go(Endings.SEA_SCENE)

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
