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
		_selected_id = "key" if GameState.has_item("key") else "potion"
	_refresh()
	show()
	get_tree().paused = true
	_focus_slot(true)
	call_deferred("_focus_slot", true)
	_play_heading_open()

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
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 7)
	margin.add_child(root)
	var heading_row := HBoxContainer.new()
	heading_row.alignment = BoxContainer.ALIGNMENT_CENTER
	heading_row.add_theme_constant_override("separation", 8)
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
	heading_icon.custom_minimum_size = Vector2(32, 32)
	heading_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading_row.add_child(heading_icon)
	var heading := Label.new()
	heading.text = "✦ กระเป๋า"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	heading.add_theme_font_size_override("font_size", 23)
	heading_row.add_child(heading)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)
	_add_filter_button(tabs, "ทั้งหมด", "all")
	_add_filter_button(tabs, "ของสำคัญ", "key")
	_add_filter_button(tabs, "ของใช้", "consumable")
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	root.add_child(columns)
	var left := PanelContainer.new()
	left.custom_minimum_size.x = 340
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", _card_style())
	columns.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)
	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _card_style())
	columns.add_child(right)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 5)
	right.add_child(_details)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 12)
	_details.add_child(bars)
	var hp_box := VBoxContainer.new()
	hp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_child(hp_box)
	_hp_label = Label.new()
	hp_box.add_child(_hp_label)
	_hp_bar = _new_bar(Color(0.86, 0.27, 0.33))
	hp_box.add_child(_hp_bar)
	var mp_box := VBoxContainer.new()
	mp_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars.add_child(mp_box)
	_mp_label = Label.new()
	mp_box.add_child(_mp_label)
	_mp_bar = _new_bar(Color(0.38, 0.5, 0.98))
	mp_box.add_child(_mp_bar)
	var separator := HSeparator.new()
	_details.add_child(separator)
	_detail_icon = CenterContainer.new()
	_detail_icon.custom_minimum_size = Vector2(58, 58)
	_detail_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_details.add_child(_detail_icon)
	_detail_name = Label.new()
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_name.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	_detail_name.add_theme_font_size_override("font_size", 20)
	_details.add_child(_detail_name)
	_detail_category = Label.new()
	_detail_category.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_category.add_theme_color_override("font_color", Color(0.74, 0.67, 0.82))
	_details.add_child(_detail_category)
	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_child(_detail_desc)
	_detail_usage = Label.new()
	_detail_usage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_usage.add_theme_color_override("font_color", Color(0.72, 0.68, 0.77))
	_details.add_child(_detail_usage)
	_use_button = Button.new()
	_use_button.text = "ใช้ไอเท็ม"
	_use_button.custom_minimum_size.y = 36
	_use_button.pressed.connect(_use_selected)
	_details.add_child(_use_button)
	var footer := Label.new()
	footer.text = "Esc ปิด  ·  (Tab) ปิด  ·  W/S เลือก  ·  E ใช้"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_color_override("font_color", Color(0.65, 0.6, 0.7))
	root.add_child(footer)

func _add_filter_button(parent: HBoxContainer, text_value: String, filter_id: String) -> void:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 30
	button.pressed.connect(func(): _filter = filter_id; _refresh())
	parent.add_child(button)

func _refresh() -> void:
	if _grid == null:
		return
	_hp_label.text = "HP %d/%d" % [int(GameState.get_value("hp", _max_hp)), _max_hp]
	_mp_label.text = "MP %d/%d" % [int(GameState.get_value("mp", _max_mp)), _max_mp]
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
	button.custom_minimum_size = Vector2(96, 92)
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
	var icon := _make_icon(str(info.get("icon", "")), id, Vector2(34, 34))
	column.add_child(icon)
	var name_label := Label.new()
	name_label.text = str(info.get("name", id))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", 12)
	column.add_child(name_label)
	var count_label := Label.new()
	count_label.text = "×%d" % count
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	count_label.add_theme_font_size_override("font_size", 11)
	column.add_child(count_label)
	button.pressed.connect(func(): _selected_id = id; _show_detail())
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.88, 0.5))
	button.add_theme_stylebox_override("normal", _card_style())
	button.add_theme_stylebox_override("focus", _focus_style())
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
	_detail_icon.add_child(_make_icon(str(info.get("icon", "")), _selected_id, Vector2(58, 58)))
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

func _is_full(info: Dictionary) -> bool:
	return (int(info.get("heal_hp", 0)) > 0 and int(GameState.get_value("hp", _max_hp)) >= _max_hp) or (int(info.get("heal_mp", 0)) > 0 and int(GameState.get_value("mp", _max_mp)) >= _max_mp)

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
		_detail_usage.text = "พลังชีวิตเต็มอยู่แล้ว" if int(info.get("heal_hp", 0)) > 0 else "มานาเต็มอยู่แล้ว"
		return
	if info.has("heal_hp"):
		GameState.set_value("hp", mini(_max_hp, int(GameState.get_value("hp", _max_hp)) + int(info["heal_hp"])))
	if info.has("heal_mp"):
		GameState.set_value("mp", mini(_max_mp, int(GameState.get_value("mp", _max_mp)) + int(info["heal_mp"])))
	var value_key := str(info.get("value_key", "item_" + _selected_id))
	GameState.set_value(value_key, count - 1)
	AudioManager.play_sfx("item_get")
	_refresh()

func _new_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 12
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	return bar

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
	return style

func _focus_style() -> StyleBoxFlat:
	var style := _card_style()
	style.bg_color = Color(0.2, 0.15, 0.3, 0.96)
	style.set_border_width_all(2)
	style.border_color = Color(1.0, 0.88, 0.5, 1)
	return style
