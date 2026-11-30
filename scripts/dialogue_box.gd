extends CanvasLayer
## กล่องข้อความกลาง (Autoload ชื่อ DialogueBox)
## - DialogueBox.start("ชื่อผู้พูด", ["ประโยค 1", "ประโยค 2"], "alice") เปิดกล่องข้อความ
##   พารามิเตอร์ตัวที่ 3 (ไม่ใส่ก็ได้) คือชื่อตัวละครที่จะโชว์รูปทางซ้าย ตามไฟล์ data/portraits.json
##   แต่ละประโยคเป็นข้อความธรรมดา หรือ {"text": "...", "face": "smile"} เพื่อเปลี่ยนท่าของรูป
##   ท่า "talk": ระหว่างพิมพ์ข้อความ จะสลับกับ "talk1" (ปากขยับ) ถ้ามีรูป talk1
## - var i = await DialogueBox.ask("ชื่อ", "คำถาม", ["ใช่", "ไม่"]) ให้ผู้เล่นเลือก
##   เลือกด้วยปุ่มซ้าย/ขวา (A/D) ยืนยันด้วย E หรือ Enter คืนค่าลำดับที่เลือก (เริ่มที่ 0)
## - กด E หรือ Enter: ถ้าข้อความยังพิมพ์ไม่จบ จะแสดงเต็มทันที ถ้าจบแล้วไปประโยคถัดไป
## - ส่งสัญญาณ finished เมื่อจบทุกประโยค
## - ข้อมูลบทพูดอยู่ที่ res://data/dialogues.json

signal finished
signal choice_made(index: int)

const DB_PATH := "res://data/dialogues.json"
const PORTRAITS_PATH := "res://data/portraits.json"
const CHARS_PER_SECOND := 40.0
const MOUTH_INTERVAL := 0.14

var active := false

var _db: Dictionary = {}
var _portraits: Dictionary = {}
var _portrait_id := ""
var _face := ""
var _mouth_open := false
var _mouth_timer := 0.0
var _lines: Array = []
var _index := 0
var _start_frame := -1
var _tween: Tween
var _choosing := false
var _options: Array = []
var _choice := 0

@onready var portrait: TextureRect = $Portrait
@onready var panel: PanelContainer = $Panel
@onready var name_label: Label = $Panel/Margin/VBox/Name
@onready var text_label: RichTextLabel = $Panel/Margin/VBox/Text
@onready var options_label: Label = $Panel/Margin/VBox/Options
@onready var hint_label: Label = $Panel/Margin/VBox/Hint

func _ready() -> void:
	panel.hide()
	portrait.hide()
	options_label.hide()
	_db = _load_json(DB_PATH)
	_portraits = _load_json(PORTRAITS_PATH)

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("ไม่พบไฟล์: " + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("รูปแบบไฟล์ไม่ถูกต้อง: " + path)
	return {}

func get_entry(id: String) -> Dictionary:
	return _db.get(id, {})

func start(speaker: String, lines: Array, portrait_id: String = "") -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	_portrait_id = portrait_id
	_choosing = false
	options_label.hide()
	active = true
	_start_frame = Engine.get_process_frames()
	name_label.text = speaker
	name_label.visible = speaker != ""
	panel.show()
	_show_line()

func ask(speaker: String, question: String, options: Array) -> int:
	_choosing = true
	_options = options
	_choice = 0
	active = true
	_start_frame = Engine.get_process_frames()
	name_label.text = speaker
	name_label.visible = speaker != ""
	if _tween:
		_tween.kill()
	portrait.hide()
	text_label.text = question
	text_label.visible_ratio = 1.0
	hint_label.text = "◀ ▶ เลือก   [E] ยืนยัน"
	_refresh_options()
	options_label.show()
	panel.show()
	var result: int = await choice_made
	_choosing = false
	options_label.hide()
	active = false
	panel.hide()
	return result

func _refresh_options() -> void:
	var parts: Array[String] = []
	for i in _options.size():
		parts.append(("▶ " if i == _choice else "   ") + str(_options[i]))
	options_label.text = "      ".join(parts)

# ---------------------------------------------------------------- รูปตัวละคร

func _set_face(face: String) -> void:
	_face = face
	_mouth_open = false
	_mouth_timer = 0.0
	_apply_face(face)

func _apply_face(face: String) -> void:
	if _portrait_id == "" or face == "":
		portrait.hide()
		return
	var path := str(_portraits.get(_portrait_id, {}).get(face, ""))
	if path == "" or not ResourceLoader.exists(path):
		portrait.hide()
		return
	portrait.texture = load(path)
	portrait.show()

func _process(delta: float) -> void:
	# ปากขยับ: สลับ talk / talk1 ระหว่างข้อความกำลังพิมพ์
	if not active or _choosing or _face != "talk" or text_label.visible_ratio >= 1.0:
		if active and _face == "talk" and _mouth_open:
			_mouth_open = false
			_apply_face("talk")
		return
	_mouth_timer += delta
	if _mouth_timer >= MOUTH_INTERVAL:
		_mouth_timer = 0.0
		_mouth_open = not _mouth_open
		_apply_face("talk1" if _mouth_open else "talk")

# ---------------------------------------------------------------- ข้อความ

func _show_line() -> void:
	var line = _lines[_index]
	var text := ""
	var face := ""
	if line is Dictionary:
		text = str(line.get("text", ""))
		face = str(line.get("face", ""))
	else:
		text = str(line)
		if _portrait_id != "":
			face = _face if _face != "" else "talk"
	_set_face(face)
	text_label.text = text
	text_label.visible_ratio = 0.0
	hint_label.text = "▼ [E]"
	if _tween:
		_tween.kill()
	var duration := maxf(0.2, text_label.get_total_character_count() / CHARS_PER_SECOND)
	_tween = create_tween()
	_tween.tween_property(text_label, "visible_ratio", 1.0, duration)

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	# ข้ามการกดที่เป็นครั้งเดียวกับที่เปิดกล่องข้อความ
	if Engine.get_process_frames() == _start_frame:
		return
	if _choosing:
		if event.is_action_pressed("move_left"):
			_choice = (_choice - 1 + _options.size()) % _options.size()
			_refresh_options()
		elif event.is_action_pressed("move_right"):
			_choice = (_choice + 1) % _options.size()
			_refresh_options()
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			choice_made.emit(_choice)
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if text_label.visible_ratio < 1.0:
			if _tween:
				_tween.kill()
			text_label.visible_ratio = 1.0
		else:
			_next()

func _next() -> void:
	_index += 1
	if _index >= _lines.size():
		_close()
	else:
		_show_line()

func _close() -> void:
	active = false
	panel.hide()
	portrait.hide()
	finished.emit()
