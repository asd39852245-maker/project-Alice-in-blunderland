extends CanvasLayer
## หน้าต่างบันทึก/โหลด 10 หน้า หน้าละ 4 ช่อง (ช่อง 1-40) พร้อมภาพย่อหน้าจอ
## หน้าโหลดมีหน้า "ออโต้เซฟ" เพิ่มอยู่หน้าแรก (หน้า 0) บันทึกทับออโต้เซฟเองไม่ได้
## open(mode, thumbnail, allow_tabs, show_menu_button)
##   mode            "save" หรือ "load"
##   thumbnail       ภาพย่อที่ถ่ายไว้ก่อนเปิดหน้าต่าง (ใช้ตอนบันทึก)
##   allow_tabs      แสดงแท็บสลับ บันทึก/โหลด หรือไม่
##   show_menu_button แสดงปุ่ม "กลับหน้าหลัก" หรือไม่
## ควบคุม: ลูกศร หรือ W/A/S/D เลือก  E หรือ Enter ยืนยัน  PageUp / PageDown หรือปุ่ม ◀ ▶ เปลี่ยนหน้า
##         Esc ปิด  คลิกเมาส์หรือหมุนล้อเมาส์ (บนช่องเซฟ) ได้
## ส่งสัญญาณ closed เมื่อปิดหน้าต่าง

signal closed

const GOLD := Color(1, 0.86, 0.45, 1)
const DIM := Color(0.6, 0.58, 0.66, 1)
const AUTO_TITLE := "ออโต้เซฟ"

var mode := "save"
var page := 1   # 0 = ออโต้เซฟ (เฉพาะหน้าโหลด), 1-10 = ช่องปกติ
var _thumb: Image = null
var _was_paused := false
var _busy := false
var _show_menu := true
var _toast_tween: Tween
var _prev_page: Button
var _next_page: Button
var _page_label: Label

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
		slot.pressed.connect(func(): _on_slot_pressed(_slot_no(i)))
		slot.pressed.connect(func(): AudioManager.play_sfx("ui_confirm"))
		_mouse_focus(slot)
	_build_pager()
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

## ปุ่มเปลี่ยนหน้า ◀ หน้า N/10 ▶ วางต่อจากหัวข้อ
func _build_pager() -> void:
	var top := header.get_parent()
	_prev_page = Button.new()
	_prev_page.name = "PrevPage"
	_prev_page.text = "◀"
	_prev_page.custom_minimum_size = Vector2(44, 36)
	_prev_page.tooltip_text = "หน้าก่อน (PageUp)"
	_page_label = Label.new()
	_page_label.name = "PageLabel"
	_page_label.custom_minimum_size = Vector2(112, 0)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_page_label.add_theme_color_override("font_color", GOLD)
	_page_label.add_theme_font_size_override("font_size", 16)
	_next_page = Button.new()
	_next_page.name = "NextPage"
	_next_page.text = "▶"
	_next_page.custom_minimum_size = Vector2(44, 36)
	_next_page.tooltip_text = "หน้าถัดไป (PageDown)"
	var at := header.get_index() + 1
	for n: Control in [_prev_page, _page_label, _next_page]:
		top.add_child(n)
		top.move_child(n, at)
		at += 1
	_prev_page.pressed.connect(func(): _turn_page(-1))
	_next_page.pressed.connect(func(): _turn_page(1))
	for b: Button in [_prev_page, _next_page]:
		_mouse_focus(b)
	# ล้อเมาส์บนช่องเซฟ = เปลี่ยนหน้า
	grid.gui_input.connect(_on_grid_wheel)
	for slot in grid.get_children():
		(slot as Control).gui_input.connect(_on_grid_wheel)

func _on_grid_wheel(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or _busy:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		_turn_page(-1)
		get_viewport().set_input_as_handled()
	elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_turn_page(1)
		get_viewport().set_input_as_handled()

func _first_page() -> int:
	return 0 if mode == "load" else 1

## เลขช่องของปุ่มที่ index (0-3) ในหน้าปัจจุบัน หน้าออโต้เซฟ: ปุ่มแรก = ออโต้เซฟ ที่เหลือไม่ใช้ (-1)
func _slot_no(index: int) -> int:
	if page == 0:
		return SaveManager.AUTO_SLOT if index == 0 else -1
	return (page - 1) * SaveManager.SLOTS_PER_PAGE + index + 1

func _slot_title(slot_no: int) -> String:
	return AUTO_TITLE if slot_no == SaveManager.AUTO_SLOT else "ช่อง %d" % slot_no

func _turn_page(step: int) -> void:
	var to := clampi(page + step, _first_page(), SaveManager.PAGE_COUNT)
	if to == page:
		return
	AudioManager.play_sfx("ui_move")
	set_page(to)

## ไปหน้าที่กำหนด (0 = ออโต้เซฟ ใช้ได้เฉพาะหน้าโหลด) โฟกัสอยู่ที่ปุ่มเดิมถ้าเป็นปุ่มเปลี่ยนหน้า
func set_page(p: int) -> void:
	page = clampi(p, _first_page(), SaveManager.PAGE_COUNT)
	var focused := get_viewport().gui_get_focus_owner()
	_refresh()
	if focused != _prev_page and focused != _next_page:
		_focus_first()
	elif (focused as Button).disabled:
		_focus_first()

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
	# เปิดที่หน้าที่มีเซฟล่าสุด (หน้าบันทึกไม่นับออโต้เซฟ)
	var latest := SaveManager.latest_slot(mode == "save")
	page = SaveManager.page_of(latest) if latest >= 0 else 1
	page = clampi(page, _first_page(), SaveManager.PAGE_COUNT)
	_refresh()
	_focus_first()

func _refresh() -> void:
	if page == 0:
		_page_label.text = AUTO_TITLE
	else:
		_page_label.text = "หน้า %d/%d" % [page, SaveManager.PAGE_COUNT]
	_prev_page.disabled = page <= _first_page()
	_next_page.disabled = page >= SaveManager.PAGE_COUNT
	for i in grid.get_child_count():
		var slot_no := _slot_no(i)
		var slot := grid.get_child(i) as Button
		# หน้าออโต้เซฟใช้แค่ปุ่มแรก ปุ่มที่เหลือซ่อนไว้ (ยังกินที่ ตารางจะได้ไม่ยืด)
		var unused := slot_no < 0
		slot.modulate.a = 0.0 if unused else 1.0
		slot.focus_mode = Control.FOCUS_NONE if unused else Control.FOCUS_ALL
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE if unused else Control.MOUSE_FILTER_STOP
		if unused:
			slot.disabled = true
			continue
		var info := SaveManager.get_slot_info(slot_no)
		# ภาพหน้าจอเต็มช่อง + แถบล่างบอก "ช่อง N" และวันเวลา
		var thumb := slot.get_node("Thumb") as TextureRect
		var empty_label := slot.get_node("Empty") as Label
		(slot.get_node("Bar/HBox/Title") as Label).text = _slot_title(slot_no)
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
	if _busy or slot_no < 0:
		return
	if mode == "save":
		if slot_no == SaveManager.AUTO_SLOT:
			return   # ออโต้เซฟบันทึกเองอัตโนมัติ ผู้เล่นบันทึกทับไม่ได้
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
			var which := "ออโต้เซฟ" if slot_no == SaveManager.AUTO_SLOT else "ช่อง %d" % slot_no
			if await _ask("โหลดข้อมูลย้อนหลังจาก%sไหม?\nถ้าโหลดข้อมูลย้อนหลัง ความคืบหน้าตั้งแต่บันทึกนั้นจะหายไป" % which, ["โหลด", "ยกเลิก"]) != 0:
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
	elif event.is_action_pressed("ui_page_up"):
		_turn_page(-1)
	elif event.is_action_pressed("ui_page_down"):
		_turn_page(1)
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
