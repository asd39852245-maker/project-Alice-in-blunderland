extends CanvasLayer
signal closed

var _was_paused := false
var _show_completed := false
var _selected_id := ""
var _list: VBoxContainer
var _detail: VBoxContainer
var _tabs: HBoxContainer
var _desc: Label
var _buttons: Dictionary = {}
var _focus_box: StyleBoxFlat  # กรอบเควสที่เลือก ใช้ร่วมกันทุกปุ่ม แสงเรืองเต้นเป็นจังหวะ
const GOLD_SHINE := preload("res://scripts/ui_gold_shine.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	_build_ui()
	hide()
	QuestManager.quest_updated.connect(func(_id: String, _kind: String): if visible: _refresh())

func open(_from_pause: bool = false) -> void:
	_was_paused = get_tree().paused
	_show_completed = false
	_selected_id = ""
	_refresh()
	show()
	get_tree().paused = true
	_focus_selected(true)
	call_deferred("_focus_selected", true)

func _move_focus(step: int) -> void:
	var buttons: Array = []
	for child in _list.get_children():
		if child is Button and child.is_visible_in_tree():
			buttons.append(child)
	if buttons.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var index := buttons.find(focused)
	if index == -1:
		index = 0
	index = posmod(index + step, buttons.size())
	(buttons[index] as Button).grab_focus()

func _focus_selected(force: bool = false) -> void:
	if not visible:
		return
	var owner := get_viewport().gui_get_focus_owner()
	if not force and owner != null and is_ancestor_of(owner):
		return
	var button: Button = _buttons.get(_selected_id, null)
	if button != null and is_instance_valid(button) and button.is_visible_in_tree():
		button.grab_focus()
		return
	for child in _list.get_children():
		if child is Button and child.is_visible_in_tree():
			(child as Button).grab_focus()
			return

func close() -> void:
	if not visible:
		return
	hide()
	get_tree().paused = _was_paused
	AudioManager.play_sfx("ui_back")
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("quest_log"):
		get_viewport().set_input_as_handled()
		close()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("move_up") and focused:
		_move_focus(-1)
	elif event.is_action_pressed("move_down") and focused:
		_move_focus(1)
	elif event.is_action_pressed("interact") and focused is Button:
		(focused as Button).pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.0, 0.03, 0.72)
	overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -390
	panel.offset_top = -228
	panel.offset_right = 390
	panel.offset_bottom = 228
	panel.add_theme_stylebox_override("panel", _panel_style())
	overlay.add_child(panel)
	GOLD_SHINE.new().setup(panel, 0.0, 3.0, 12.0, 1.7)  # แสงวาบวิ่งผ่านขอบทอง (เหลื่อมจังหวะกับกระเป๋า)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var heading := Label.new()
	heading.text = "✦ บันทึกภารกิจ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	heading.add_theme_font_size_override("font_size", 23)
	root.add_child(heading)
	_tabs = HBoxContainer.new()
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.add_theme_constant_override("separation", 12)
	root.add_child(_tabs)
	var active_btn := _button("กำลังทำ")
	active_btn.pressed.connect(func(): _show_completed = false; _refresh())
	_tabs.add_child(active_btn)
	var done_btn := _button("สำเร็จแล้ว")
	done_btn.pressed.connect(func(): _show_completed = true; _refresh())
	_tabs.add_child(done_btn)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	root.add_child(columns)
	var left := PanelContainer.new()
	left.custom_minimum_size.x = 330
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", _card_style())
	columns.add_child(left)
	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(left_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	left_scroll.add_child(_list)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _card_style())
	columns.add_child(right)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(detail_scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 10)
	detail_scroll.add_child(_detail)
	_desc = Label.new()
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_color_override("font_color", Color(0.9, 0.86, 0.79))
	_desc.add_theme_font_size_override("font_size", 15)
	_detail.add_child(_desc)
	var footer := Label.new()
	footer.text = "Esc ปิด  ·  W/S หรือปุ่มลูกศรเลือก  ·  (Caps) ปิด"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_color_override("font_color", Color(0.65, 0.6, 0.7))
	root.add_child(footer)

func _refresh() -> void:
	if _list == null:
		return
	_buttons.clear()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var quests := QuestManager.get_completed_quests() if _show_completed else QuestManager.get_active_quests()
	for quest in quests:
		var id := str(quest.get("id", ""))
		var prefix := "[หลัก] " if str(quest.get("category", "")) == "main" else "[ย่อย] "
		var button := _button(prefix + str(quest.get("title", id)))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var local_id := id
		button.pressed.connect(func(): _show_quest(local_id))
		# เลื่อน W/S แล้วรายละเอียดเปลี่ยนตามทันที ไฮไลต์กับรายละเอียดจึงตรงกันเสมอ
		button.focus_entered.connect(func(): _show_quest(local_id))
		_list.add_child(button)
		_buttons[id] = button
	if quests.is_empty():
		var empty := Label.new()
		empty.text = "ยังไม่มีภารกิจในหมวดนี้"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)
	if _selected_id == "" or not _has_quest(quests, _selected_id):
		_selected_id = str(quests[0].get("id", "")) if not quests.is_empty() else ""
	_show_quest(_selected_id)
	call_deferred("_focus_selected")

func _has_quest(quests: Array, id: String) -> bool:
	for quest in quests:
		if str(quest.get("id", "")) == id:
			return true
	return false

func _show_quest(id: String) -> void:
	_selected_id = id
	for child in _detail.get_children():
		if child != _desc:
			_detail.remove_child(child)
			child.queue_free()
	var quest := QuestManager.get_quest(id)
	if quest.is_empty():
		_desc.text = "เลือกภารกิจจากรายการ"
		return
	var title := Label.new()
	title.text = str(quest.get("title", ""))
	title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	title.add_theme_font_size_override("font_size", 20)
	_detail.add_child(title)
	_detail.move_child(title, 0)
	_desc.text = str(quest.get("description", ""))
	for i in range(quest.get("objectives", []).size()):
		var objective: Dictionary = quest["objectives"][i]
		var done := QuestManager.objective_done(id, i)
		var mark := "✓" if done else "○"
		var optional := " (ทางเลือก)" if bool(objective.get("optional", false)) else ""
		var line := Label.new()
		line.text = "%s %s%s" % [mark, str(objective.get("text", "")), optional]
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_color_override("font_color", Color(0.96, 0.78, 0.34) if done else Color(0.92, 0.88, 0.8))
		_detail.add_child(line)

func _button(text_value: String) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 34
	button.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.88, 0.5))
	button.add_theme_stylebox_override("normal", _card_style())
	button.add_theme_stylebox_override("hover", _shared_focus_style())
	button.add_theme_stylebox_override("focus", _shared_focus_style())
	return button

## กรอบเควสที่เลือกตัวเดียวใช้ทุกปุ่ม แสงเรืองรอบขอบทองค่อย ๆ ขยาย-หด เป็นจังหวะ
func _shared_focus_style() -> StyleBoxFlat:
	if _focus_box == null:
		_focus_box = _focus_style()
		_focus_box.shadow_color = Color(1.0, 0.8, 0.35, 0.25)
		_focus_box.shadow_size = 4
		var tw := create_tween().set_loops()
		tw.tween_property(_focus_box, "shadow_size", 10, 0.75).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_focus_box, "shadow_color:a", 0.55, 0.75).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_focus_box, "shadow_size", 4, 0.75).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_focus_box, "shadow_color:a", 0.2, 0.75).set_trans(Tween.TRANS_SINE)
	return _focus_box

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.045, 0.11, 0.97)
	style.set_border_width_all(3)
	style.border_color = Color(0.85, 0.68, 0.3, 1)
	return style

func _card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.16, 0.92)
	style.set_border_width_all(1)
	style.border_color = Color(0.45, 0.38, 0.52, 1)
	# เว้นขอบในให้ตัวหนังสือไม่ชิดเส้นกรอบ
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _focus_style() -> StyleBoxFlat:
	var style := _card_style()
	style.bg_color = Color(0.2, 0.15, 0.3, 0.96)
	style.set_border_width_all(2)
	style.border_color = Color(1.0, 0.88, 0.5, 1)
	return style
