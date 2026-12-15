extends CanvasLayer
signal closed

const ITEMS_PATH := "res://data/items.json"
const BATTLE_PATH := "res://data/battle.json"
var _items_db: Dictionary = {}
var _max_hp := 1
var _max_mp := 1
var _selected_id := ""
var _filter := "all"
var _was_paused := false
var _grid: GridContainer
var _details: VBoxContainer
var _hp_bar: ProgressBar
var _mp_bar: ProgressBar
var _hp_label: Label
var _mp_label: Label
var _use_button: Button
var _detail_icon: Control
var _detail_name: Label
var _detail_category: Label
var _detail_desc: Label
var _detail_usage: Label
var _slot_buttons: Dictionary = {}
## เฟรมกระเป๋า: 1 ปิด → 4 เปิดสุด (หัวข้อหน้ากระเป๋าเล่นท่าเปิดตอนเปิดหน้านี้)
const BAG_FRAME_PATHS := [
	"res://assets/ui/backpack/backpack_1.png",
	"res://assets/ui/backpack/backpack_2.png",
	"res://assets/ui/backpack/backpack_3.png",
	"res://assets/ui/backpack/backpack_4.png",
]
const BAG_FRAME_TIME := 0.06
var _bag_frames: Array[Texture2D] = []
var _heading_icon: TextureRect
var _heading_tween: Tween
var _panel: PanelContainer
var _panel_tween: Tween
var _tab_buttons: Dictionary = {}
var _item_count_label: Label
var _focus_box: StyleBoxFlat  # กรอบช่องที่เลือก ใช้ร่วมกันทุกช่อง เพื่อให้แสงเรืองเต้นพร้อมกัน
const GOLD_SHINE := preload("res://scripts/ui_gold_shine.gd")

## โทนสีหน้ากระเป๋า: พื้นม่วงเข้ม ขอบทอง
const C_GOLD := Color(0.96, 0.78, 0.38)
const C_GOLD_DIM := Color(0.62, 0.48, 0.24)
const C_INK := Color(0.07, 0.05, 0.11)
const C_CARD := Color(0.12, 0.095, 0.18)
const C_LINE := Color(0.34, 0.28, 0.43)
const C_TEXT := Color(0.93, 0.9, 0.85)
const C_SUB := Color(0.72, 0.67, 0.78)
const SLOT_SIZE := Vector2(96, 92)
const GRID_GAP := 6
const EMPTY_CELLS := 9

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 95
	_load_data()
	_build_ui()
	hide()
	GameState.value_changed.connect(func(_key: String, _value: Variant): if visible: _refresh())
	GameState.item_added.connect(func(_id: String): if visible: _refresh())
	GameState.item_removed.connect(func(_id: String): if visible: _refresh())
	GameState.state_loaded.connect(func(): if visible: _refresh())

func _load_data() -> void:
	if FileAccess.file_exists(ITEMS_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
		if parsed is Dictionary:
			_items_db = parsed
	if FileAccess.file_exists(BATTLE_PATH):
		var battle = JSON.parse_string(FileAccess.get_file_as_string(BATTLE_PATH))
		if battle is Dictionary:
			var player: Dictionary = battle.get("player", {})
			_max_hp = maxi(1, int(player.get("max_hp", 1)))
			_max_mp = maxi(1, int(player.get("max_mp", 1)))

func open(_from_pause: bool = false) -> void:
	_was_paused = get_tree().paused
	_filter = "all"
	if _selected_id == "" or not _items_db.has(_selected_id):
		_selected_id = "key" if GameState.has_item("key") else "chocolate"
	_refresh()
	show()
	get_tree().paused = true
	_focus_slot(true)
	call_deferred("_focus_slot", true)
	_play_heading_open()
	_play_panel_open()

## หน้าต่างค่อย ๆ โผล่ ขยายจาก 96% เป็นเต็ม (สั้น ๆ ไม่ให้รู้สึกช้า)
func _play_panel_open() -> void:
	if _panel == null:
		return
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.96, 0.96)
	_panel_tween = create_tween().set_parallel(true)
	_panel_tween.tween_property(_panel, "modulate:a", 1.0, 0.14)
	_panel_tween.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _play_heading_open() -> void:
	if _heading_icon == null or _bag_frames.is_empty():
		return
	if _heading_tween != null and _heading_tween.is_valid():
		_heading_tween.kill()
	_heading_icon.texture = _bag_frames[0]
	_heading_tween = create_tween()
	for i in range(1, _bag_frames.size()):
		_heading_tween.tween_interval(BAG_FRAME_TIME)
		_heading_tween.tween_callback(func(): _heading_icon.texture = _bag_frames[i])

func _move_focus(step: int) -> void:
	var buttons: Array = []
	for child in _grid.get_children():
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

func _focused_slot_id() -> String:
	var focused := get_viewport().gui_get_focus_owner()
	for id in _slot_buttons:
		if _slot_buttons[id] == focused:
			return str(id)
	return ""

func _focus_slot(force: bool = false) -> void:
	if not visible:
		return
	var owner := get_viewport().gui_get_focus_owner()
	if not force and owner != null and is_ancestor_of(owner):
		return
	var button: Button = _slot_buttons.get(_selected_id, null)
	if button != null and is_instance_valid(button) and button.is_visible_in_tree():
		button.grab_focus()
		return
	for child in _grid.get_children():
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

## ปุ่มกระเป๋า (Tab) ต้องรับก่อนที่ UI จะเอา Tab ไปเลื่อนโฟกัสระหว่างช่องไอเท็ม
func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		close()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("move_up") and focused:
		_move_focus(-1)
	elif event.is_action_pressed("move_down") and focused:
		_move_focus(1)
	elif event.is_action_pressed("interact") and focused is Button:
		var slot_id := _focused_slot_id()
		if slot_id != "":
			_selected_id = slot_id
			_show_detail()
			_use_selected()
		else:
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
	dim.color = Color(0.015, 0.008, 0.03, 0.74)
	overlay.add_child(dim)
	# กรอบนอก (ขอบทอง มุมมน เงาใหญ่) + กรอบในเส้นบาง = กรอบสองชั้น
	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -390
	panel.offset_top = -228
	panel.offset_right = 390
	panel.offset_bottom = 228
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", _panel_style())
	overlay.add_child(panel)
	GOLD_SHINE.new().setup(panel, 14.0, 2.0)  # แสงวาบวิ่งผ่านขอบทองเป็นระยะ
	var inner := PanelContainer.new()
	inner.add_theme_stylebox_override("panel", _inner_frame_style())
	panel.add_child(inner)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	inner.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	margin.add_child(root)
	# หัวข้อ: รูปกระเป๋า + ชื่อ + จำนวนของ
	var heading_row := HBoxContainer.new()
	heading_row.alignment = BoxContainer.ALIGNMENT_CENTER
	heading_row.add_theme_constant_override("separation", 10)
	root.add_child(heading_row)
	var heading_icon := TextureRect.new()
	_bag_frames.clear()
	for path in BAG_FRAME_PATHS:
		_bag_frames.append(load(path) as Texture2D)
	_heading_icon = heading_icon
	heading_icon.texture = _bag_frames[_bag_frames.size() - 1]
	heading_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	heading_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heading_icon.stretch_mode = TextureRect.STRETCH_SCALE
	heading_icon.custom_minimum_size = Vector2(36, 36)
	heading_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading_row.add_child(heading_icon)
	var heading := Label.new()
	heading.text = "กระเป๋า"
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", C_GOLD)
	heading.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	heading.add_theme_constant_override("outline_size", 6)
	heading.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	heading.add_theme_constant_override("shadow_offset_y", 2)
	heading.add_theme_font_size_override("font_size", 24)
	heading_row.add_child(heading)
	_item_count_label = Label.new()
	_item_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_count_label.add_theme_color_override("font_color", C_GOLD_DIM)
	_item_count_label.add_theme_font_size_override("font_size", 13)
	heading_row.add_child(_item_count_label)
	# แท็บกรอง: แท็บที่เลือกอยู่เป็นสีทอง
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	_tab_buttons.clear()
	_add_filter_button(tabs, "ทั้งหมด", "all")
	_add_filter_button(tabs, "ของสำคัญ", "key")
	_add_filter_button(tabs, "ของใช้", "consumable")
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	root.add_child(columns)
	# ซ้าย: ช่องเก็บของ มีช่องว่างจาง ๆ อยู่ข้างหลังให้ดูเป็นตารางกระเป๋า
	var left := PanelContainer.new()
	left.custom_minimum_size.x = 340
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", _well_style())
	columns.add_child(left)
	var underlay := GridContainer.new()
	underlay.columns = 3
	underlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underlay.add_theme_constant_override("h_separation", GRID_GAP)
	underlay.add_theme_constant_override("v_separation", GRID_GAP)
	underlay.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	underlay.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for i in EMPTY_CELLS:
		var cell := Panel.new()
		cell.custom_minimum_size = SLOT_SIZE
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override("panel", _empty_cell_style())
		underlay.add_child(cell)
	left.add_child(underlay)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", GRID_GAP)
	_grid.add_theme_constant_override("v_separation", GRID_GAP)
	scroll.add_child(_grid)
	# ขวา: สติ / แรงใจ + รายละเอียดไอเท็ม
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _well_style())
	columns.add_child(right)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 2)
	right.add_child(_details)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 14)
	_details.add_child(bars)
	var hp_box := VBoxContainer.new()
	hp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_box.add_theme_constant_override("separation", 2)
	bars.add_child(hp_box)
	_hp_label = Label.new()
	_hp_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.7))
	_hp_label.add_theme_font_size_override("font_size", 14)
	hp_box.add_child(_hp_label)
	_hp_bar = _new_bar(Color(0.88, 0.28, 0.35), Color(1.0, 0.5, 0.52))
	hp_box.add_child(_hp_bar)
	var mp_box := VBoxContainer.new()
	mp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_box.add_theme_constant_override("separation", 2)
	bars.add_child(mp_box)
	_mp_label = Label.new()
	_mp_label.add_theme_color_override("font_color", Color(0.66, 0.76, 1.0))
	_mp_label.add_theme_font_size_override("font_size", 14)
	mp_box.add_child(_mp_label)
	_mp_bar = _new_bar(Color(0.36, 0.5, 0.98), Color(0.58, 0.72, 1.0))
	mp_box.add_child(_mp_bar)
	var separator := HSeparator.new()
	var sep_line := StyleBoxLine.new()
	sep_line.color = Color(C_GOLD_DIM, 0.45)
	sep_line.thickness = 1
	separator.add_theme_stylebox_override("separator", sep_line)
	separator.add_theme_constant_override("separation", 2)
	_details.add_child(separator)
	# รูปไอเท็มอยู่ในกรอบกลมขอบทอง
	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(70, 70)
	icon_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_frame.add_theme_stylebox_override("panel", _icon_frame_style())
	_detail_icon = icon_frame
	_details.add_child(_detail_icon)
	_detail_name = Label.new()
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_name.add_theme_color_override("font_color", C_GOLD)
	_detail_name.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	_detail_name.add_theme_constant_override("outline_size", 4)
	_detail_name.add_theme_font_size_override("font_size", 21)
	_details.add_child(_detail_name)
	_detail_category = Label.new()
	_detail_category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_category.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_detail_category.add_theme_color_override("font_color", Color(0.98, 0.88, 0.62))
	_detail_category.add_theme_font_size_override("font_size", 13)
	_detail_category.add_theme_stylebox_override("normal", _pill_style())
	_details.add_child(_detail_category)
	# คำอธิบายยาวเลื่อนอ่านในกรอบได้ หน้าต่างไม่ยืดตามข้อความ
	var desc_scroll := ScrollContainer.new()
	desc_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desc_scroll.focus_mode = Control.FOCUS_NONE
	_details.add_child(desc_scroll)
	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_desc.add_theme_color_override("font_color", C_TEXT)
	_detail_desc.add_theme_font_size_override("font_size", 14)
	# ฟอนต์ไทยของเกมสูงกว่าเดิม บีบบรรทัดให้คำอธิบายยาวสุด 3 บรรทัดอยู่ครบในกรอบ ไม่มีบรรทัดโดนตัดครึ่ง
	_detail_desc.add_theme_constant_override("line_spacing", -3)
	desc_scroll.add_child(_detail_desc)
	_detail_usage = Label.new()
	_detail_usage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_usage.add_theme_color_override("font_color", C_SUB)
	_detail_usage.add_theme_font_size_override("font_size", 12)
	_detail_usage.add_theme_stylebox_override("normal", _note_style())
	_details.add_child(_detail_usage)
	_use_button = Button.new()
	_use_button.text = "ใช้ไอเท็ม"
	_use_button.custom_minimum_size.y = 32
	_use_button.pressed.connect(_use_selected)
	_style_use_button(_use_button)
	_details.add_child(_use_button)
	var footer := Label.new()
	footer.text = "[W/S] เลือก     [E] ใช้     [Esc / Tab] ปิด"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_color_override("font_color", Color(0.66, 0.6, 0.66))
	footer.add_theme_font_size_override("font_size", 13)
	root.add_child(footer)

func _add_filter_button(parent: HBoxContainer, text_value: String, filter_id: String) -> void:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(104, 30)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", C_SUB)
	button.add_theme_color_override("font_hover_color", C_TEXT)
	button.add_theme_color_override("font_focus_color", C_TEXT)
	button.add_theme_color_override("font_pressed_color", C_GOLD)
	button.add_theme_stylebox_override("normal", _tab_style(false, false))
	button.add_theme_stylebox_override("hover", _tab_style(false, true))
	button.add_theme_stylebox_override("pressed", _tab_style(true, false))
	button.add_theme_stylebox_override("focus", _tab_focus_style())
	button.pressed.connect(func(): _filter = filter_id; _refresh())
	_tab_buttons[filter_id] = button
	parent.add_child(button)

## แท็บที่เลือกอยู่: ตัวหนังสือทอง พื้นทองจาง ขีดเส้นทองด้านล่าง
func _update_tabs() -> void:
	for filter_id in _tab_buttons:
		var button: Button = _tab_buttons[filter_id]
		var on: bool = filter_id == _filter
		button.add_theme_stylebox_override("normal", _tab_style(on, false))
		button.add_theme_stylebox_override("hover", _tab_style(on, true))
		button.add_theme_color_override("font_color", C_GOLD if on else C_SUB)
		button.add_theme_color_override("font_hover_color", C_GOLD if on else C_TEXT)
		button.add_theme_color_override("font_focus_color", C_GOLD if on else C_TEXT)

func _refresh() -> void:
	if _grid == null:
		return
	_hp_label.text = "สติ %d/%d" % [int(GameState.get_value("hp", _max_hp)), _max_hp]
	_mp_label.text = "แรงใจ %d/%d" % [int(GameState.get_value("mp", _max_mp)), _max_mp]
	_hp_bar.max_value = _max_hp
	_hp_bar.value = clampi(int(GameState.get_value("hp", _max_hp)), 0, _max_hp)
	_mp_bar.max_value = _max_mp
	_mp_bar.value = clampi(int(GameState.get_value("mp", _max_mp)), 0, _max_mp)
	var wanted: Array[String] = []
	var ids: Array = _items_db.keys()
	ids.sort()
	for id_variant in ids:
		var id := str(id_variant)
		var info: Dictionary = _items_db[id]
		if _filter == "key" and not _is_key_like(info):
			continue
		if _filter == "consumable" and str(info.get("category", "")) != "consumable":
			continue
		var count := _count(id, info)
		if count <= 0:
			continue
		wanted.append(id)
		var slot: Button = _slot_buttons.get(id, null)
		if slot == null or not is_instance_valid(slot):
			slot = _make_slot(id, info, count)
			_slot_buttons[id] = slot
			_grid.add_child(slot)
		else:
			var column := slot.get_child(0)
			if column != null and column.get_child_count() > 2:
				(column.get_child(2) as Label).text = "×%d" % count
		_grid.move_child(slot, _grid.get_child_count() - 1)
	for id_variant in _slot_buttons.keys():
		var stale_id := str(id_variant)
		if wanted.has(stale_id):
			continue
		var stale: Button = _slot_buttons[stale_id]
		_slot_buttons.erase(stale_id)
		if is_instance_valid(stale):
			_grid.remove_child(stale)
			stale.queue_free()
	if _selected_id == "" or not _items_db.has(_selected_id) or _count(_selected_id, _items_db[_selected_id]) <= 0:
		_selected_id = _first_visible_item()
	_update_tabs()
	if _item_count_label != null:
		_item_count_label.text = "· %d ชิ้น" % wanted.size() if wanted.size() > 0 else "· ว่าง"
	_show_detail()
	call_deferred("_focus_slot")

func _first_visible_item() -> String:
	for id_variant in _items_db.keys():
		var id := str(id_variant)
		var info: Dictionary = _items_db[id]
		var in_filter := _filter == "all" or str(info.get("category", "")) == _filter or (_filter == "key" and _is_key_like(info))
		if in_filter and _count(id, info) > 0:
			return id
	return ""

## Keys and weapons are single owned items (GameState.items) and share the "important" tab.
func _is_key_like(info: Dictionary) -> bool:
	return str(info.get("category", "")) in ["key", "weapon"]

func _count(id: String, info: Dictionary) -> int:
	if _is_key_like(info):
		return 1 if GameState.has_item(id) else 0
	var value_key := str(info.get("value_key", "item_" + id))
	var current = GameState.get_value(value_key, null)
	return int(info.get("default_count", 0)) if current == null else maxi(0, int(current))

func _make_slot(id: String, info: Dictionary, count: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT_SIZE
	button.tooltip_text = str(info.get("name", id))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 3
	column.offset_top = 3
	column.offset_right = -3
	column.offset_bottom = -3
	column.add_theme_constant_override("separation", 1)
	var icon := _make_icon(str(info.get("icon", "")), id, Vector2(40, 40))
	column.add_child(icon)
	var name_label := Label.new()
	name_label.text = str(info.get("name", id))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_color_override("font_color", C_TEXT)
	name_label.add_theme_font_size_override("font_size", 12)
	column.add_child(name_label)
	var count_label := Label.new()
	count_label.text = "×%d" % count
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.add_theme_color_override("font_color", C_GOLD)
	count_label.add_theme_font_size_override("font_size", 11)
	column.add_child(count_label)
	button.pressed.connect(func(): _selected_id = id; _show_detail())
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.88, 0.5))
	button.add_theme_stylebox_override("normal", _slot_style(false))
	button.add_theme_stylebox_override("hover", _slot_style(true))
	button.add_theme_stylebox_override("pressed", _slot_style(true))
	button.add_theme_stylebox_override("focus", _shared_focus_style())
	# รายละเอียดเปลี่ยนตามช่องที่โฟกัสอยู่ ก่อนกด E ใช้
	button.focus_entered.connect(func(): _selected_id = id; _show_detail())
	return button

func _show_detail() -> void:
	if _detail_name == null:
		return
	for child in _detail_icon.get_children():
		child.queue_free()
	if _selected_id == "" or not _items_db.has(_selected_id):
		_detail_name.text = "ยังไม่มีไอเท็ม"
		_detail_category.text = ""
		_detail_desc.text = ""
		_detail_usage.text = ""
		_use_button.disabled = true
		return
	var info: Dictionary = _items_db[_selected_id]
	_detail_icon.add_child(_make_icon(str(info.get("icon", "")), _selected_id, Vector2(64, 64)))
	_detail_name.text = str(info.get("name", _selected_id))
	var category := str(info.get("category", ""))
	if category == "weapon":
		_detail_category.text = "อาวุธ · พลังโจมตี +%d" % int(info.get("attack_bonus", 0))
	else:
		_detail_category.text = "ของสำคัญ" if category == "key" else "ของใช้ · ×%d" % _count(_selected_id, info)
	_detail_desc.text = str(info.get("description", ""))
	var usable := bool(info.get("usable_outside_battle", false))
	if category == "weapon":
		_detail_usage.text = "ติดตัวอัตโนมัติ ใช้ตอนต่อสู้เอง ไม่ต้องกดใช้"
	else:
		_detail_usage.text = "ใช้ได้ที่ประตูในห้องหมากรุก" if not usable else "ใช้ได้ทั้งในการต่อสู้และนอกฉากต่อสู้"
	_use_button.disabled = not usable or _count(_selected_id, info) <= 0 or _is_full(info)

func _make_icon(path: String, id: String, size: Vector2) -> Control:
	if path != "" and ResourceLoader.exists(path):
		var texture := load(path) as Texture2D
		if texture:
			var image := TextureRect.new()
			image.texture = texture
			image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.custom_minimum_size = size
			image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			return image
	var fallback := PanelContainer.new()
	fallback.custom_minimum_size = size
	fallback.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fallback.add_theme_stylebox_override("panel", _card_style())
	var label := Label.new()
	label.text = str(info_initial(id))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	fallback.add_child(label)
	return fallback

func info_initial(id: String) -> String:
	return id.substr(0, 1).to_upper()

func _battle_is_active() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.find_child("Battle", false, false) != null

## ของที่ฟื้นได้ทั้งสติและแรงใจ ใช้ได้ถ้ายังมีค่าใดค่าหนึ่งไม่เต็ม (เต็มเมื่อทุกค่าที่ของชิ้นนั้นฟื้นเต็มหมดแล้ว)
func _is_full(info: Dictionary) -> bool:
	var heals_hp := int(info.get("heal_hp", 0)) > 0
	var heals_mp := int(info.get("heal_mp", 0)) > 0
	if not heals_hp and not heals_mp:
		return false
	var hp_full := int(GameState.get_value("hp", _max_hp)) >= _max_hp
	var mp_full := int(GameState.get_value("mp", _max_mp)) >= _max_mp
	return (not heals_hp or hp_full) and (not heals_mp or mp_full)

func _full_text(info: Dictionary) -> String:
	var heals_hp := int(info.get("heal_hp", 0)) > 0
	var heals_mp := int(info.get("heal_mp", 0)) > 0
	if heals_hp and heals_mp:
		return "สติและแรงใจเต็มอยู่แล้ว"
	return "สติเต็มอยู่แล้ว" if heals_hp else "แรงใจเต็มอยู่แล้ว"

func _use_selected() -> void:
	if not visible or not _items_db.has(_selected_id):
		return
	var scene := get_tree().current_scene
	if scene == null or scene.is_in_group("no_hud") or _battle_is_active():
		return
	var info: Dictionary = _items_db[_selected_id]
	if not bool(info.get("usable_outside_battle", false)):
		return
	var count := _count(_selected_id, info)
	if count <= 0:
		return
	if _is_full(info):
		AudioManager.play_sfx("ui_error")
		_detail_usage.text = _full_text(info)
		return
	if info.has("heal_hp"):
		GameState.set_value("hp", mini(_max_hp, int(GameState.get_value("hp", _max_hp)) + int(info["heal_hp"])))
	if info.has("heal_mp"):
		GameState.set_value("mp", mini(_max_mp, int(GameState.get_value("mp", _max_mp)) + int(info["heal_mp"])))
	var value_key := str(info.get("value_key", "item_" + _selected_id))
	GameState.set_value(value_key, count - 1)
	AudioManager.play_sfx("item_get")
	_refresh()

func _new_bar(color: Color, shine: Color = Color.WHITE) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 10
	bar.show_percentage = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.03, 0.02, 0.05, 0.9)
	back.set_corner_radius_all(5)
	back.set_border_width_all(1)
	back.border_color = Color(C_LINE, 0.8)
	bar.add_theme_stylebox_override("background", back)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(5)
	fill.border_width_top = 2
	fill.border_color = Color(shine, 0.55)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _style_use_button(button: Button) -> void:
	var normal := _button_box(Color(0.42, 0.3, 0.1, 0.95), C_GOLD_DIM)
	var hover := _button_box(Color(0.6, 0.43, 0.14, 1.0), C_GOLD)
	var disabled := _button_box(Color(0.1, 0.085, 0.13, 0.9), Color(C_LINE, 0.7))
	var focus := _button_box(Color(0, 0, 0, 0), C_GOLD)
	focus.draw_center = false
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color(1.0, 0.95, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.9))
	button.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.5))
	button.add_theme_font_size_override("font_size", 16)

func _button_box(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(8)
	style.set_border_width_all(1)
	style.border_color = border
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

## กรอบนอก: ขอบทอง มุมมน เงาดำรอบ ๆ
func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(C_INK, 0.98)
	style.set_corner_radius_all(14)
	style.set_border_width_all(2)
	style.border_color = Color(0.86, 0.68, 0.32, 1)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 22
	style.set_content_margin_all(6)
	return style

## กรอบในเส้นบาง ห่างจากขอบนอกนิดหน่อย
func _inner_frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color(C_GOLD_DIM, 0.55)
	style.set_content_margin_all(4)
	return style

## พื้นที่ฝั่งซ้าย/ขวา: พื้นเข้มกว่าหน้าต่าง ดูเป็นช่องลึกลงไป
func _well_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.032, 0.075, 0.95)
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color(C_LINE, 0.75)
	style.set_content_margin_all(10)
	return style

func _empty_cell_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.025)
	style.set_corner_radius_all(8)
	style.set_border_width_all(1)
	style.border_color = Color(C_LINE, 0.35)
	return style

func _slot_style(hover: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.125, 0.23, 0.96) if hover else Color(C_CARD, 0.95)
	style.set_corner_radius_all(8)
	style.set_border_width_all(1)
	style.border_color = Color(0.6, 0.5, 0.66) if hover else C_LINE
	style.border_width_top = 2
	return style

## ช่องที่เลือก: ขอบทองและแสงเรือง (วาดทับช่องปกติ)
func _focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.78, 0.38, 0.1)
	style.set_corner_radius_all(8)
	style.set_border_width_all(2)
	style.border_color = C_GOLD
	style.shadow_color = Color(0.96, 0.72, 0.25, 0.35)
	style.shadow_size = 7
	return style

## กรอบช่องที่เลือกตัวเดียวใช้ทุกช่อง แสงเรืองรอบขอบทองค่อย ๆ ขยาย-หด เป็นจังหวะ
func _shared_focus_style() -> StyleBoxFlat:
	if _focus_box == null:
		_focus_box = _focus_style()
		var tw := create_tween().set_loops()
		tw.tween_property(_focus_box, "shadow_size", 12, 0.75).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_focus_box, "shadow_color:a", 0.6, 0.75).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_focus_box, "shadow_size", 5, 0.75).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_focus_box, "shadow_color:a", 0.25, 0.75).set_trans(Tween.TRANS_SINE)
	return _focus_box

func _card_style() -> StyleBoxFlat:
	return _slot_style(false)

func _tab_style(active: bool, hover: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if active:
		style.bg_color = Color(0.96, 0.78, 0.38, 0.16)
	elif hover:
		style.bg_color = Color(1, 1, 1, 0.06)
	else:
		style.bg_color = Color(1, 1, 1, 0.02)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.border_width_bottom = 2
	style.border_color = C_GOLD if active else Color(C_LINE, 0.6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	return style

func _tab_focus_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.set_border_width_all(1)
	style.border_color = Color(C_GOLD, 0.7)
	return style

func _icon_frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.075, 0.15, 1)
	style.set_corner_radius_all(37)
	style.set_border_width_all(2)
	style.border_color = C_GOLD_DIM
	style.shadow_color = Color(0.96, 0.72, 0.25, 0.18)
	style.shadow_size = 8
	# รูป 64px + ขอบใน 5 = กรอบ 74 เท่าเดิม คำอธิบายจะได้ไม่ถูกดันจนต้องเลื่อน
	style.set_content_margin_all(5)
	return style

func _pill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.96, 0.78, 0.38, 0.13)
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color(C_GOLD_DIM, 0.6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	return style

## บรรทัดบอกวิธีใช้: มีเส้นทองจาง ๆ ด้านซ้าย
func _note_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.03)
	style.border_width_left = 2
	style.border_color = Color(C_GOLD_DIM, 0.7)
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_right = 4
	style.content_margin_left = 8
	style.content_margin_right = 6
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style
