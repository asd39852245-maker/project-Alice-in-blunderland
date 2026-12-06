extends Control
## Pause menu with save, quest, and inventory entries.

var _busy := false
var _thumb: Image = null

@onready var buttons: VBoxContainer = $Panel/Margin/VBox/Buttons
@onready var btn_resume: Button = $Panel/Margin/VBox/Buttons/Resume
@onready var btn_quests: Button = $Panel/Margin/VBox/Buttons/Quests
@onready var btn_inventory: Button = $Panel/Margin/VBox/Buttons/Inventory
@onready var btn_save: Button = $Panel/Margin/VBox/Buttons/SaveLoad
@onready var btn_menu: Button = $Panel/Margin/VBox/Buttons/MainMenu

func _ready() -> void:
	hide()
	btn_resume.pressed.connect(close)
	btn_quests.pressed.connect(_open_quests)
	btn_inventory.pressed.connect(_open_inventory)
	btn_save.pressed.connect(_on_save_load)
	btn_menu.pressed.connect(_on_main_menu)
	for button in [btn_quests, btn_inventory, btn_save, btn_menu]:
		button.pressed.connect(func(): AudioManager.play_sfx("ui_confirm"))
	for button in [btn_resume, btn_quests, btn_inventory, btn_save, btn_menu]:
		button.mouse_entered.connect(func(): if not _busy: button.grab_focus())
		button.focus_entered.connect(func(): button.text = "▶  " + str(button.get_meta("label")))
		button.focus_entered.connect(AudioManager.play_sfx.bind("ui_move"))
		button.focus_exited.connect(func(): button.text = str(button.get_meta("label")))
		button.set_meta("label", button.text)
	SavePanel.closed.connect(_on_save_panel_closed)
	get_tree().scene_changed.connect(func(): _busy = false)

func open() -> void:
	_busy = false
	get_tree().paused = true
	_thumb = await SaveManager.capture_thumbnail()
	show()
	btn_resume.grab_focus()

func close() -> void:
	AudioManager.play_sfx("ui_back")
	hide()
	get_tree().paused = false

func _open_quests() -> void:
	if _busy:
		return
	var panel := get_node_or_null("/root/Hud/QuestPanel")
	if panel == null:
		return
	_busy = true
	hide()
	if not panel.closed.is_connected(_on_quest_panel_closed):
		panel.closed.connect(_on_quest_panel_closed)
	panel.open(true)

func _open_inventory() -> void:
	if _busy:
		return
	var panel := get_node_or_null("/root/Hud/InventoryPanel")
	if panel == null:
		return
	_busy = true
	hide()
	if not panel.closed.is_connected(_on_inventory_panel_closed):
		panel.closed.connect(_on_inventory_panel_closed)
	panel.open(true)

func _on_quest_panel_closed() -> void:
	_restore_pause_menu(btn_quests)

func _on_inventory_panel_closed() -> void:
	_restore_pause_menu(btn_inventory)

func _restore_pause_menu(focus_button: Button) -> void:
	if not _busy:
		return
	_busy = false
	if get_tree().current_scene == null or get_tree().current_scene.is_in_group("no_hud"):
		return
	get_tree().paused = true
	show()
	focus_button.grab_focus()

func _on_save_load() -> void:
	_busy = true
	hide()
	SavePanel.open("save", _thumb, true, true)

func _on_save_panel_closed() -> void:
	if not _busy:
		return
	_busy = false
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
		var next := focused.find_next_valid_focus()
		if next:
			next.grab_focus()
	elif event.is_action_pressed("interact") and focused is Button:
		(focused as Button).pressed.emit()
	else:
		return
	get_viewport().set_input_as_handled()