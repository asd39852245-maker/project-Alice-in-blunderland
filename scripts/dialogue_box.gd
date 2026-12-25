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
## - await DialogueBox.play_blocks(blocks) เล่นบทพูดหลายช่วงต่อกัน ผู้พูดสลับกันได้
##   แต่ละช่วง: {"speaker": "...", "portrait": "alice", "lines": [...]}
##   หรือเอฟเฟกต์: {"effect": "jumpscare", "image": "res://...png"}  ภาพเด้งเต็มจอ + จอสั่น
##                {"effect": "wait", "seconds": 0.5}
##   เอฟเฟกต์ชื่ออื่นจะส่งต่อให้ on_effect (Callable) ที่ส่งมา เช่น ให้ฉากทำอะไรต่อ

signal finished
signal choice_made(index: int)

const DB_PATH := "res://data/dialogues.json"
const PORTRAITS_PATH := "res://data/portraits.json"
const CHARS_PER_SECOND := 40.0
const MOUTH_INTERVAL := 0.14

var active := false
## true ตลอดบทหลายช่วง (play_blocks) รวมช่วงเอฟเฟกต์ที่ไม่มีกล่องข้อความ
var playing_blocks := false

var _db: Dictionary = {}
var _portraits: Dictionary = {}
var _portrait_id := ""
var _speaker_id := ""
var _face := ""
var _mouth_open := false
var _mouth_timer := 0.0
var _blip_timer := 0.0
var _last_blip_character := 0
var _lines: Array = []
var _index := 0
var _start_frame := -1
var _tween: Tween
var _choosing := false
var _options: Array = []
var _choice := 0
var _effect_running := false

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
	_speaker_id = portrait_id if portrait_id != "" else speaker
	_choosing = false
	options_label.hide()
	active = true
	_start_frame = Engine.get_process_frames()
	name_label.text = speaker
	name_label.visible = speaker != ""
	panel.show()
	# บทสนทนาใหม่เริ่มหน้าปกติ ไม่ใช้สีหน้าค้างจากบทก่อน (บรรทัดถัดไปในบทเดียวกันยังใช้หน้าเดิมต่อได้)
	_face = ""
	_show_line()

## first = ข้อที่เลือกไว้ให้ก่อน  -1 = ยังไม่เลือกให้ ต้องกดซ้ายหรือขวาก่อน (กัน E รัว ๆ แล้วตอบแทนผู้เล่น)
func ask(speaker: String, question: String, options: Array, first := 0) -> int:
	_choosing = true
	_options = options
	_choice = first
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
	if active and not _choosing and text_label.visible_ratio < 1.0:
		_blip_timer += delta
		var visible_count := roundi(text_label.visible_ratio * text_label.get_total_character_count())
		if visible_count > _last_blip_character and _blip_timer >= 0.09:
			_last_blip_character = visible_count
			_blip_timer = 0.0
			var plain_text := text_label.get_parsed_text()
			var typed_character := plain_text.substr(visible_count - 1, 1)
			if _is_blip_character(typed_character):
				AudioManager.play_voice_blip(_speaker_id)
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

func _is_blip_character(character: String) -> bool:
	if character.strip_edges().is_empty():
		return false
	return not ".,!?…:;—-()[]{}\"'ๆฯ\n\r".contains(character)

# ---------------------------------------------------------------- ข้อความ

func _show_line() -> void:
	var line = _lines[_index]
	var text := ""
	var face := ""
	var line_sfx := ""
	if line is Dictionary:
		text = str(line.get("text", ""))
		face = str(line.get("face", ""))
		line_sfx = str(line.get("sfx", ""))
	else:
		text = str(line)
		if _portrait_id != "":
			face = _face if _face != "" else "talk"
	_set_face(face)
	_blip_timer = 0.0
	_last_blip_character = 0
	if line_sfx != "":
		AudioManager.play_sfx(line_sfx)
	text_label.text = text
	text_label.visible_ratio = 0.0
	hint_label.text = "▼ [E]"
	if _tween:
		_tween.kill()
	var duration := maxf(0.2, text_label.get_total_character_count() / CHARS_PER_SECOND)
	_tween = create_tween()
	_tween.tween_property(text_label, "visible_ratio", 1.0, duration)

func _unhandled_input(event: InputEvent) -> void:
	if not active or _effect_running:
		return
	# ข้ามการกดที่เป็นครั้งเดียวกับที่เปิดกล่องข้อความ
	if Engine.get_process_frames() == _start_frame:
		return
	if _choosing:
		if event.is_action_pressed("move_left"):
			_choice = 0 if _choice < 0 else (_choice - 1 + _options.size()) % _options.size()
			_refresh_options()
			AudioManager.play_sfx("ui_move")
		elif event.is_action_pressed("move_right"):
			_choice = _options.size() - 1 if _choice < 0 else (_choice + 1) % _options.size()
			_refresh_options()
			AudioManager.play_sfx("ui_move")
		elif event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			if _choice < 0:
				return
			AudioManager.play_sfx("ui_confirm")
			choice_made.emit(_choice)
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		AudioManager.play_sfx("ui_confirm")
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

var _cancels := 0  # play_blocks ที่เริ่มก่อนการยกเลิกต้องไม่เปิดบทถัดไป

## ปิดกล่องข้อความกลางบท (ใช้ตอนข้ามคัตซีน) โดยไม่ทิ้ง await ค้าง
func cancel() -> void:
	_cancels += 1
	playing_blocks = false
	if not active and not _effect_running:
		return
	if _tween:
		_tween.kill()
	_effect_running = false
	var was_choosing := _choosing
	_choosing = false
	_options = []
	active = false
	panel.hide()
	portrait.hide()
	options_label.hide()
	if was_choosing:
		choice_made.emit(-1)
	finished.emit()

# ---------------------------------------------------------------- บทพูดหลายช่วง + เอฟเฟกต์

func play_blocks(blocks: Array, on_effect: Callable = Callable()) -> void:
	playing_blocks = true
	var cancels := _cancels
	for block in blocks:
		if cancels != _cancels:
			return
		if not block is Dictionary:
			continue
		if block.has("effect"):
			var effect := str(block["effect"])
			match effect:
				"jumpscare":
					await jumpscare(str(block.get("image", "")))
				"wait":
					await get_tree().create_timer(float(block.get("seconds", 0.5)), true).timeout
				_:
					if on_effect.is_valid():
						await on_effect.call(effect, block)
			continue
		var block_sfx := str(block.get("sfx", ""))
		if block_sfx != "":
			AudioManager.play_sfx(block_sfx)
		start(str(block.get("speaker", "")), block.get("lines", []), str(block.get("portrait", "")))
		await finished
	if cancels == _cancels:
		playing_blocks = false

## ภาพเด้งเต็มจอ แฟลชแดง + จอสั่น แล้วค่อย ๆ จางหาย (ระหว่างนี้กดข้ามไม่ได้ และตัวละครเดินไม่ได้)
func jumpscare(path: String) -> void:
	if path == "" or not ResourceLoader.exists(path):
		push_warning("jumpscare: ไม่พบภาพ " + path)
		return
	AudioManager.play_sfx("jumpscare")
	_effect_running = true
	active = true
	var view := get_viewport().get_visible_rect().size
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 110
	add_child(fx_layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 1)
	black.size = view
	fx_layer.add_child(black)
	var img := TextureRect.new()
	img.texture = load(path)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_SCALE
	# ซูมเข้าที่ใบหน้า (ภาพสัดส่วน 3:4 หน้าอยู่ราว 47% ตามแนวนอน 33% ตามแนวตั้ง)
	var w := view.x * 1.35
	var h := w * img.texture.get_height() / img.texture.get_width()
	img.size = Vector2(w, h)
	var base := Vector2(view.x * 0.5 - w * 0.47, view.y * 0.5 - h * 0.33)
	img.position = base
	img.pivot_offset = Vector2(w * 0.47, h * 0.33)
	img.scale = Vector2(1.3, 1.3)
	fx_layer.add_child(img)
	var flash := ColorRect.new()
	flash.color = Color(0.85, 0.05, 0.05, 1)
	flash.size = view
	fx_layer.add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(img, "scale", Vector2(1.0, 1.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 12:
		tw.tween_property(img, "position", base + Vector2(randf_range(-16, 16), randf_range(-16, 16)), 0.035)
	tw.tween_property(img, "position", base, 0.03)
	tw.tween_interval(0.45)
	tw.tween_property(img, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(black, "modulate:a", 0.0, 0.6)
	await tw.finished
	fx_layer.queue_free()
	active = false
	_effect_running = false
