extends CanvasLayer
## หน้าต่างบันทึก/โหลด 4 ช่อง พร้อมภาพย่อหน้าจอ
## open(mode, thumbnail, allow_tabs, show_menu_button)
##   mode            "save" หรือ "load"
##   thumbnail       ภาพย่อที่ถ่ายไว้ก่อนเปิดหน้าต่าง (ใช้ตอนบันทึก)
##   allow_tabs      แสดงแท็บสลับ บันทึก/โหลด หรือไม่
##   show_menu_button แสดงปุ่ม "กลับหน้าหลัก" หรือไม่
## ควบคุม: ลูกศร หรือ W/A/S/D เลือก  E หรือ Enter ยืนยัน  Esc ปิด  คลิกเมาส์ได้
## ส่งสัญญาณ closed เมื่อปิดหน้าต่าง

signal closed

const GOLD := Color(1, 0.86, 0.45, 1)
const DIM := Color(0.6, 0.58, 0.66, 1)

var mode := "save"
var _thumb: Image = null
var _was_paused := false
var _busy := false
var _show_menu := true
var _toast_tween: Tween

@onready var header: Label = $Root/Panel/Margin/VBox/Top/Header
@onready var save_tab: Button = $Root/Panel/Margin/VBox/Top/SaveTab
@onready var load_tab: Button = $Root/Panel/Margin/VBox/Top/LoadTab
@onready var grid: GridContainer = $Root/Panel/Margin/VBox/Grid
@onready var toast: Label = $Root/Panel/Margin/VBox/Bottom/Toast
@onready var menu_button: Button = $Root/Panel/Margin/VBox/Bottom/MenuButton
@onready var close_button: Button = $Root/Panel/Margin/VBox/Bottom/CloseButton

func _ready() -> void:
	hide()
	for i in grid.get_child_count():
		var slot := grid.get_child(i) as Button
		slot.pressed.connect(_on_slot_pressed.bind(i + 1))
		slot.pressed.connect(func(): AudioManager.play_sfx("ui_confirm"))
		_mouse_focus(slot)
	save_tab.pressed.connect(func(): _set_mode("save"))
	load_tab.pressed.connect(func(): _set_mode("load"))
	menu_button.pressed.connect(_on_main_menu)
	close_button.pressed.connect(close)
	for b in [save_tab, load_tab, menu_button]:
		b.pressed.connect(func(): AudioManager.play_sfx("ui_confirm"))
	for b in [save_tab, load_tab, menu_button, close_button]:
		_mouse_focus(b)

func _mouse_focus(b: Button) -> void:
	b.mouse_entered.connect(func(): if not b.disabled and not _busy: b.grab_focus())
	b.focus_entered.connect(func(): AudioManager.play_sfx("ui_move"))

func open(p_mode: String, thumbnail: Image = null, allow_tabs: bool = true, show_menu_button: bool = true) -> void:
	_thumb = thumbnail
	_show_menu = show_menu_button
	save_tab.visible = allow_tabs
	load_tab.visible = allow_tabs
	menu_button.visible = show_menu_button
	toast.text = ""
	_was_paused = get_tree().paused
	get_tree().paused = true
	show()
	_set_mode(p_mode)

func close() -> void:
	AudioManager.play_sfx("ui_back")
	hide()
	get_tree().paused = _was_paused
	closed.emit()

func _set_mode(p_mode: String) -> void:
	mode = p_mode
	header.text = "บันทึกเกม" if mode == "save" else "โหลดเกม"
	save_tab.modulate = Color.WHITE if mode == "save" else DIM
	load_tab.modulate = Color.WHITE if mode == "load" else DIM
	_refresh()
	_focus_first()

func _refresh() -> void:
	for i in grid.get_child_count():
		var slot_no := i + 1
		var slot := grid.get_child(i) as Button
		var info := SaveManager.get_slot_info(slot_no)
		# ภาพหน้าจอเต็มช่อง + แถบล่างบอก "ช่อง N" และวันเวลา
		var thumb := slot.get_node("Thumb") as TextureRect
		var empty_label := slot.get_node("Empty") as Label
		(slot.get_node("Bar/HBox/Title") as Label).text = "ช่อง %d" % slot_no
		var time_label := slot.get_node("Bar/HBox/Time") as Label
		if info.is_empty():
			time_label.text = ""
			thumb.texture = null
			empty_label.text = "— ว่าง —"
			empty_label.show()
			slot.disabled = mode == "load"
		else:
			time_label.text = str(info.get("time", "")).replace("T", "  ")
			thumb.texture = SaveManager.get_slot_thumbnail(slot_no)
			# เซฟที่ไม่มีภาพ (เช่น เซฟเก่า) แสดงชื่อห้องแทน
			empty_label.text = str(info.get("room", SaveManager.room_name(str(info.get("scene", "")))))
			empty_label.visible = thumb.texture == null
			slot.disabled = false

func _focus_first() -> void:
	for slot in grid.get_children():
		if not slot.disabled:
			slot.grab_focus()
			return
	close_button.grab_focus()

# ---------------------------------------------------------------- การกด

func _ask(question: String, options: Array) -> int:
	_busy = true
	var last := get_viewport().gui_get_focus_owner()
	get_viewport().gui_release_focus()
	var choice: int = await DialogueBox.ask("", question, options)
	_busy = false
	if last and is_instance_valid(last) and visible:
		last.grab_focus()
	return choice

func _on_slot_pressed(slot_no: int) -> void:
	if _busy:
		return
	if mode == "save":
		if SaveManager.has_save(slot_no):
			if await _ask("บันทึกทับช่อง %d ไหม? ข้อมูลเดิมจะหายไป" % slot_no, ["บันทึกทับ", "ยกเลิก"]) != 0:
				return
		if SaveManager.save_game(slot_no, _thumb):
			_refresh()
			_show_toast("บันทึกช่อง %d แล้ว ✦" % slot_no)
		else:
			_show_toast("ตอนนี้บันทึกไม่ได้")
	else:
		if not SaveManager.has_save(slot_no):
			return
		if _show_menu:
			if await _ask("โหลดข้อมูลย้อนหลังจากช่อง %d ไหม?\nถ้าโหลดข้อมูลย้อนหลัง ความคืบหน้าตั้งแต่บันทึกนั้นจะหายไป" % slot_no, ["โหลด", "ยกเลิก"]) != 0:
				return
		hide()
		if not SaveManager.load_game(slot_no):
			show()
			_show_toast("โหลดไม่สำเร็จ")

func _on_main_menu() -> void:
	if _busy:
		return
	if await _ask("กลับหน้าหลักไหม? ความคืบหน้าที่ยังไม่บันทึกจะหายไป", ["กลับหน้าหลัก", "ยกเลิก"]) != 0:
		return
	hide()
	SaveManager.go_to_main_menu()

func _show_toast(text: String) -> void:
	toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.4)
	_toast_tween.tween_property(toast, "modulate:a", 0.0, 0.6)

func _unhandled_input(event: InputEvent) -> void:
	if not visible or _busy:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("move_up") or event.is_action_pressed("move_left"):
		if focused:
			var prev := focused.find_prev_valid_focus()
			if prev:
				prev.grab_focus()
	elif event.is_action_pressed("move_down") or event.is_action_pressed("move_right"):
		if focused:
			var nxt := focused.find_next_valid_focus()
			if nxt:
				nxt.grab_focus()
	elif event.is_action_pressed("interact") and focused is Button and not (focused as Button).disabled:
		(focused as Button).pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()
