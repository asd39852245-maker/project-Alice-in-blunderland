extends Control
## เมนูหยุดเกม (กด Esc ระหว่างเล่น)
## ปุ่ม: เล่นต่อ / บันทึก・โหลด / กลับหน้าหลัก
## ควบคุม: W/S หรือลูกศร เลือก  E หรือ Enter ยืนยัน  Esc ปิด  คลิกเมาส์ได้

var _busy := false
var _thumb: Image = null

@onready var buttons: VBoxContainer = $Panel/Margin/VBox/Buttons
@onready var btn_resume: Button = $Panel/Margin/VBox/Buttons/Resume
@onready var btn_save: Button = $Panel/Margin/VBox/Buttons/SaveLoad
@onready var btn_menu: Button = $Panel/Margin/VBox/Buttons/MainMenu

func _ready() -> void:
	hide()
	btn_resume.pressed.connect(close)
	btn_save.pressed.connect(_on_save_load)
	btn_menu.pressed.connect(_on_main_menu)
	for b in [btn_resume, btn_save, btn_menu]:
		b.mouse_entered.connect(func(): if not _busy: b.grab_focus())
		b.focus_entered.connect(func(): b.text = "▶  " + str(b.get_meta("label")))
		b.focus_exited.connect(func(): b.text = str(b.get_meta("label")))
		b.set_meta("label", b.text)
	SavePanel.closed.connect(_on_save_panel_closed)

func open() -> void:
	# ถ่ายภาพหน้าจอเกมไว้ก่อนเมนูขึ้น ใช้เป็นภาพย่อของช่องเซฟ
	get_tree().paused = true
	_thumb = await SaveManager.capture_thumbnail()
	show()
	btn_resume.grab_focus()

func close() -> void:
	hide()
	get_tree().paused = false

func _on_save_load() -> void:
	_busy = true
	hide()
	SavePanel.open("save", _thumb, true, true)

func _on_save_panel_closed() -> void:
	if not _busy:
		return
	_busy = false
	# กลับมาที่เมนูหยุดเกม (เกมยังหยุดอยู่)
	show()
	get_tree().paused = true
	btn_save.grab_focus()

func _on_main_menu() -> void:
	_busy = true
	get_viewport().gui_release_focus()
	var choice: int = await DialogueBox.ask("", "กลับหน้าหลักไหม? ความคืบหน้าที่ยังไม่บันทึกจะหายไป", ["กลับหน้าหลัก", "ยกเลิก"])
	_busy = false
	if choice != 0:
		btn_menu.grab_focus()
		return
	hide()
	SaveManager.go_to_main_menu()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or _busy:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("move_up") and focused:
		var prev := focused.find_prev_valid_focus()
		if prev:
			prev.grab_focus()
	elif event.is_action_pressed("move_down") and focused:
		var nxt := focused.find_next_valid_focus()
		if nxt:
			nxt.grab_focus()
	elif event.is_action_pressed("interact") and focused is Button:
		(focused as Button).pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()
