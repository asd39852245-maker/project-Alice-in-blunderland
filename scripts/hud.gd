extends CanvasLayer

const QUEST_PANEL_SCENE := preload("res://scenes/ui/quest_panel.tscn")
const INVENTORY_PANEL_SCENE := preload("res://scenes/ui/inventory_panel.tscn")
var _quest_panel: CanvasLayer
var _inventory_panel: CanvasLayer
var _tracker: Button
var _toast_layer: CanvasLayer
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween
var _toast_queue: Array[Dictionary] = []
var _draining_toasts := false

@onready var row: HBoxContainer = $Margin/Row
@onready var save_area: Control = $SaveArea
@onready var save_button: Button = $SaveArea/SaveButton
@onready var pause_menu: Control = $PauseLayer/PauseMenu

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.item_added.connect(func(_id): _refresh())
	GameState.item_removed.connect(func(_id): _refresh())
	GameState.state_loaded.connect(_refresh)
	GameState.value_changed.connect(func(_key: String, _value: Variant): _refresh())
	save_button.focus_mode = Control.FOCUS_NONE
	save_button.pressed.connect(_open_save_panel)
	_quest_panel = QUEST_PANEL_SCENE.instantiate()
	_quest_panel.name = "QuestPanel"
	add_child(_quest_panel)
	_inventory_panel = INVENTORY_PANEL_SCENE.instantiate()
	_inventory_panel.name = "InventoryPanel"
	add_child(_inventory_panel)
	_build_backpack_button()
	_build_tracker()
	_build_toast()
	call_deferred("_connect_quest_manager")
	get_tree().scene_changed.connect(_update_visibility)
	_refresh()
	_update_visibility()

func _connect_quest_manager() -> void:
	if not QuestManager.quest_updated.is_connected(_on_quest_updated):
		QuestManager.quest_updated.connect(_on_quest_updated)
	if not QuestManager.quests_changed.is_connected(_refresh):
		QuestManager.quests_changed.connect(_refresh)

func _on_quest_updated(quest_id: String, kind: String) -> void:
	_refresh()
	_show_quest_toast(quest_id, kind)

func _build_tracker() -> void:
	_tracker = Button.new()
	_tracker.position = Vector2(12, 84)
	_tracker.custom_minimum_size = Vector2(270, 62)
	_tracker.size = _tracker.custom_minimum_size
	_tracker.focus_mode = Control.FOCUS_NONE
	_tracker.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tracker.add_theme_font_size_override("font_size", 12)
	_tracker.add_theme_color_override("font_color", Color(0.96, 0.89, 0.76))
	_tracker.add_theme_color_override("font_focus_color", Color(1, 0.88, 0.5))
	_tracker.add_theme_stylebox_override("normal", _tracker_style())
	_tracker.add_theme_stylebox_override("hover", _tracker_style(true))
	_tracker.add_theme_stylebox_override("focus", _tracker_style(true))
	_tracker.pressed.connect(_open_quest_panel)
	add_child(_tracker)

func _build_backpack_button() -> void:
	for child in row.get_children():
		child.queue_free()
	var bag := Button.new()
	bag.name = "InventoryButton"
	bag.custom_minimum_size = Vector2(64, 64)
	bag.size = Vector2(64, 64)
	bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bag.focus_mode = Control.FOCUS_NONE
	bag.tooltip_text = "กระเป๋า (I)"
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		bag.add_theme_stylebox_override(state, empty)
	bag.pressed.connect(_open_inventory_panel)
	var icon := TextureRect.new()
	icon.texture = load("res://assets/ui/backpack.png")
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bag.add_child(icon)
	var hint := Label.new()
	hint.text = "(I)"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color", Color(0.96, 0.89, 0.76))
	hint.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.09, 1))
	hint.add_theme_constant_override("outline_size", 3)
	hint.add_theme_font_size_override("font_size", 11)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hint.offset_right = -2
	hint.offset_bottom = -1
	bag.add_child(hint)
	row.add_child(bag)

func _build_toast() -> void:
	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "QuestToastLayer"
	_toast_layer.layer = 92
	_toast_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_toast_layer)
	_toast = PanelContainer.new()
	_toast.position = Vector2(300, 14)
	_toast.custom_minimum_size = Vector2(360, 40)
	_toast.modulate.a = 0.0
	_toast.add_theme_stylebox_override("panel", _tracker_style())
	_toast_layer.add_child(_toast)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	_toast_label.add_theme_font_size_override("font_size", 15)
	_toast.add_child(_toast_label)

func _tracker_style(hovered: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.045, 0.11, 0.94) if not hovered else Color(0.15, 0.11, 0.22, 0.98)
	style.set_border_width_all(2)
	style.border_color = Color(0.72, 0.55, 0.27, 0.95)
	return style

func _in_gameplay() -> bool:
	var scene := get_tree().current_scene
	return scene != null and not scene.is_in_group("no_hud")

func _can_open_menus() -> bool:
	return _in_gameplay() and SaveManager.can_save() and not get_tree().paused \
		and not DialogueBox.active and not SavePanel.visible and not pause_menu.visible \
		and not _quest_panel.visible and not _inventory_panel.visible and not _battle_is_active()

func _battle_is_active() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("Battle") != null

func _process(_delta: float) -> void:
	_update_visibility()

func _update_visibility() -> void:
	var playing := _in_gameplay()
	var available := playing and not get_tree().paused and not _battle_is_active()
	$Margin.visible = available
	save_area.visible = available
	_tracker.visible = available
	if playing:
		save_button.disabled = not _can_open_menus()
	if not available:
		_toast.hide()

func _open_save_panel() -> void:
	if not _can_open_menus():
		return
	var thumb: Image = await SaveManager.capture_thumbnail()
	SavePanel.open("save", thumb, true, true)

func _open_quest_panel() -> void:
	if not _can_open_menus():
		return
	get_viewport().set_input_as_handled()
	AudioManager.play_sfx("ui_confirm")
	_quest_panel.open(false)

func _open_inventory_panel() -> void:
	if not _can_open_menus():
		return
	get_viewport().set_input_as_handled()
	AudioManager.play_sfx("ui_confirm")
	_inventory_panel.open(false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _can_open_menus():
		get_viewport().set_input_as_handled()
		pause_menu.open()
	elif event.is_action_pressed("quest_log") and _can_open_menus():
		_open_quest_panel()
	elif event.is_action_pressed("inventory") and _can_open_menus():
		_open_inventory_panel()

func _refresh() -> void:
	var tracked := QuestManager.get_tracked_objective()
	if tracked.is_empty():
		_tracker.text = "✦ เป้าหมาย\n▸ ยังไม่มีภารกิจหลัก\n(J) ภารกิจ · (I) กระเป๋า"
	else:
		_tracker.text = "✦ เป้าหมาย\n▸ %s\n(J) ภารกิจ · (I) กระเป๋า" % str(tracked.get("text", ""))

func _show_quest_toast(quest_id: String, kind: String) -> void:
	_toast_queue.append({"quest_id": quest_id, "kind": kind})
	if not _draining_toasts:
		_drain_toasts()

func _drain_toasts() -> void:
	_draining_toasts = true
	while not _toast_queue.is_empty():
		while get_tree().paused:
			await get_tree().process_frame
		if not _in_gameplay():
			_toast_queue.clear()
			break
		var event: Dictionary = _toast_queue.pop_front()
		var quest := QuestManager.get_quest(str(event["quest_id"]))
		var kind := str(event["kind"])
		var title := str(quest.get("title", event["quest_id"]))
		_toast_label.text = "✦ ภารกิจสำเร็จ: %s" % title if kind == "completed" else "✦ อัปเดตภารกิจ: %s" % title
		AudioManager.play_sfx("item_get" if kind == "completed" else "note_read")
		_toast.show()
		_toast.modulate.a = 0.0
		_toast.position.y = 4
		_toast_tween = create_tween()
		_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.18)
		_toast_tween.parallel().tween_property(_toast, "position:y", 14.0, 0.18)
		_toast_tween.tween_interval(2.0)
		_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.22)
		_toast_tween.tween_callback(_toast.hide)
		await get_tree().create_timer(2.4, true, false, true).timeout
	_draining_toasts = false
