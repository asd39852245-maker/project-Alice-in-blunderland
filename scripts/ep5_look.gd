extends CanvasLayer
## ภาพของที่กำลังสำรวจ ลอยกลางจอเหนือกล่องข้อความ

signal pressed

const CENTRE_Y := 196.0

var _dim := ColorRect.new()
var _card := TextureRect.new()
var _listening := false

func _init() -> void:
	layer = 97
	_dim.color = Color(0.03, 0.025, 0.05, 0.84)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.modulate.a = 0.0
	add_child(_dim)
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card.stretch_mode = TextureRect.STRETCH_SCALE
	_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_dim.add_child(_card)

## times = ขยายกี่เท่า   words = ตัวหนังสือบนภาพ (กระดาษโน้ต)
func show_card(picture: Texture2D, times: int, words := "") -> void:
	var size := picture.get_size() * times
	_card.texture = picture
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.offset_left = -size.x / 2.0
	_card.offset_right = size.x / 2.0
	_card.offset_top = roundf(CENTRE_Y - size.y / 2.0)
	_card.offset_bottom = _card.offset_top + size.y
	for old in _card.get_children():
		old.queue_free()
	if words != "":
		var label := Label.new()
		label.text = words
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 40)
		label.add_theme_color_override("font_color", Color(0.2, 0.17, 0.25))
		_card.add_child(label)
	_card.modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_dim, "modulate:a", 1.0, 0.35)
	tween.tween_property(_card, "modulate:a", 1.0, 0.45)
	await tween.finished

func wait_key() -> void:
	_listening = true
	await pressed
	_listening = false

func close() -> void:
	var tween := create_tween()
	tween.tween_property(_dim, "modulate:a", 0.0, 0.3)
	await tween.finished
	queue_free()

func _input(event: InputEvent) -> void:
	if not _listening or event.is_echo():
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		pressed.emit()
